-- Les messages du serveur portent leurs accents.
--
-- CES PHRASES S'AFFICHENT CHEZ LE CLIENT. `user_message.dart` laisse
-- passer tel quel tout message ecrit par le projet : lui seul dit a
-- l'exploitant ce qu'il peut faire. « abonnement echu : la saisie est
-- suspendue » etait donc lu mot pour mot, sans un accent.
--
-- AUCUNE MIGRATION ANTERIEURE N EST MODIFIEE. Chaque fonction est
-- recreee par `create or replace`, dans son etat du jour, message
-- corrige. Le corps ne change pas d une virgule : seules les chaines
-- levees par `raise` sont touchees.
--
-- Produit par `tools/french/messages-serveur.mjs`, qui lit
-- `pg_get_functiondef` plutot que les migrations : une signature a pu
-- etre remplacee ou supprimee en chemin, et seule la base le sait.

-- app.assert_period_open
CREATE OR REPLACE FUNCTION app.assert_period_open(p_farm_id uuid, p_day date)
 RETURNS void
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if p_farm_id is null or p_day is null then
    return;
  end if;

  -- LA SUPPRESSION DEFINITIVE PASSE OUTRE, ET ELLE SEULE.
  -- `app.purge_farm_contents` relabellise les transferts entrants de la
  -- ferme qui disparait, y compris dans un mois clos de la ferme qui
  -- reste. Sans cette sortie, supprimer une ferme echouerait des qu'une
  -- autre a clos un mois.
  --
  -- Ce n'est pas une breche : l'ADR-004 refuse a la plateforme tout acces
  -- RLS aux donnees d'exploitation, et aucune policy ne lui ouvre ces six
  -- tables. Elle n'atteint ces lignes que par les fonctions de
  -- suppression, deja reservees.
  if app.is_platform_admin() then
    return;
  end if;

  if app.period_is_closed(p_farm_id, p_day) then
    raise exception
      'période close : % est clôturé pour cette ferme, plus aucune saisie '
      'ni correction n''y entre',
      to_char(p_day, 'MM/YYYY')
      using errcode = '22023';
  end if;
end;
$function$
;

-- app.assign_movement_voucher_number
CREATE OR REPLACE FUNCTION app.assign_movement_voucher_number()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if new.voucher_number is not null then
    raise exception 'le numéro de bon est attribué par le serveur'
      using errcode = '22023';
  end if;

  new.voucher_number := app.next_document_number(
    new.organization_id,
    case
      when new.movement_type in ('purchase', 'adjustment_in', 'transfer_in')
        then 'entry_voucher'::public.document_kind
      else 'exit_voucher'::public.document_kind
    end,
    extract(year from new.occurred_on)::integer);

  return new;
end;
$function$
;

-- app.assign_payment_receipt_number
CREATE OR REPLACE FUNCTION app.assign_payment_receipt_number()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if tg_op = 'INSERT' and new.receipt_number is not null then
    raise exception 'le numéro de reçu est attribué par le serveur'
      using errcode = '22023';
  end if;

  if tg_op = 'UPDATE'
     and new.receipt_number is distinct from old.receipt_number then
    raise exception 'le numéro d’une pièce émise ne se modifie pas'
      using errcode = '22023';
  end if;

  if new.status = 'confirmed' and new.receipt_number is null then
    new.receipt_number := app.next_document_number(
      new.organization_id,
      'receipt',
      extract(year from new.paid_on)::integer);
  end if;

  return new;
end;
$function$
;

-- app.assign_sale_document_number
CREATE OR REPLACE FUNCTION app.assign_sale_document_number()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if tg_op = 'INSERT' and new.document_number is not null then
    raise exception 'le numéro de facture est attribué par le serveur'
      using errcode = '22023';
  end if;

  if tg_op = 'UPDATE'
     and new.document_number is distinct from old.document_number then
    raise exception 'le numéro d’une pièce émise ne se modifie pas'
      using errcode = '22023';
  end if;

  if new.status = 'confirmed' and new.document_number is null then
    new.document_number := app.next_document_number(
      new.organization_id,
      'invoice',
      extract(year from new.occurred_on)::integer);
  end if;

  return new;
end;
$function$
;

-- app.enforce_not_in_future
CREATE OR REPLACE FUNCTION app.enforce_not_in_future()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_day date := (to_jsonb(new) ->> tg_argv[0])::date;
begin
  -- UNE CORRECTION QUI NE TOUCHE PAS LA DATE RESTE POSSIBLE. Elle l'etait
  -- deja sous la fenetre, et pour la meme raison : sans cela, une ligne
  -- deja fautive deviendrait immodifiable.
  if tg_op = 'UPDATE'
     and v_day is not distinct from (to_jsonb(old) ->> tg_argv[0])::date then
    return new;
  end if;

  if v_day > current_date then
    raise exception
      'date future : le % n’a pas encore eu lieu',
      to_char(v_day, 'DD/MM/YYYY')
      using errcode = '22023';
  end if;

  return new;
end;
$function$
;

-- app.guard_invitation_not_platform_admin
CREATE OR REPLACE FUNCTION app.guard_invitation_not_platform_admin()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if exists (
    select 1
    from app.platform_admins pa
    join auth.users u on u.id = pa.user_id
    where lower(btrim(u.email)) = new.email
  ) then
    -- MESSAGE VOLONTAIREMENT NEUTRE. Dire « c'est un administrateur
    -- plateforme » donnerait un oracle : il suffirait d'inviter une
    -- adresse pour savoir si elle en est un.
    raise exception 'cette adresse ne peut pas être invitée'
      using errcode = '42501';
  end if;

  return new;
end;
$function$
;

-- app.guard_invitation_scope
CREATE OR REPLACE FUNCTION app.guard_invitation_scope()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
begin
  if new.role = 'farm_operator' and new.farm_id is null then
    raise exception
      'un gestionnaire doit être rattaché à une ferme'
      using errcode = 'check_violation',
            hint = 'Choisissez la ferme de rattachement avant d''inviter.';
  end if;

  if new.role = 'farm_manager' and new.farm_id is not null then
    raise exception
      'un responsable couvre toute l’organisation, pas une ferme'
      using errcode = 'check_violation',
            hint = 'Laissez la ferme vide pour un responsable.';
  end if;

  return new;
end;
$function$
;

-- app.guard_member_self_demotion
CREATE OR REPLACE FUNCTION app.guard_member_self_demotion()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_actor uuid := (select auth.uid());
begin
  -- Aucun acteur identifie : migration, tache de maintenance ou outil
  -- serveur. Ces chemins sont deja traçables par ailleurs.
  if v_actor is null or new.user_id <> v_actor then
    return new;
  end if;

  if new.role is distinct from old.role then
    raise exception
      'vous ne pouvez pas modifier votre propre rôle'
      using errcode = '42501',
            hint = 'un autre responsable de l''organisation doit le faire';
  end if;

  if old.status = 'active' and new.status <> 'active' then
    raise exception
      'vous ne pouvez pas retirer votre propre accès'
      using errcode = '42501',
            hint = 'un autre responsable de l''organisation doit le faire';
  end if;

  return new;
end;
$function$
;

-- app.guard_membership_not_platform_admin
CREATE OR REPLACE FUNCTION app.guard_membership_not_platform_admin()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if exists (select 1 from app.platform_admins pa where pa.user_id = new.user_id) then
    raise exception
      'un compte de l’équipe Wousson n’appartient à aucune organisation'
      using errcode = '42501';
  end if;

  return new;
end;
$function$
;

-- app.guard_payment_within_sale_total
CREATE OR REPLACE FUNCTION app.guard_payment_within_sale_total()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_total numeric(16, 2);
  v_autres numeric(16, 2);
begin
  -- UN PAIEMENT QUI NE COMPTE PAS NE PEUT PAS DEPASSER. Brouillon,
  -- annule, contre-passe : `sale_balances` les ignore, cette regle aussi.
  -- Le passage de `draft` a `confirmed` repasse ici, et c'est la que le
  -- controle mord.
  if new.status <> 'confirmed' then
    return new;
  end if;

  select s.total_amount
    into v_total
  from public.sales s
  where s.id = new.sale_id
  for no key update;

  -- Vente absente : la cle etrangere `payments_sale_fkey` tranchera, et
  -- son message est plus clair que le notre.
  if v_total is null then
    return new;
  end if;

  -- `p.id <> new.id` : sur une modification, la ligne en cours de
  -- reecriture ne doit pas se compter deux fois. Sur une insertion, la
  -- ligne n'existe pas encore et l'exclusion ne retire rien.
  select coalesce(sum(p.amount), 0)
    into v_autres
  from public.payments p
  where p.sale_id = new.sale_id
    and p.status = 'confirmed'
    and p.id <> new.id;

  if v_autres + new.amount > v_total then
    raise exception
      'ce règlement porterait le total encaissé à % pour une vente de %',
      v_autres + new.amount, v_total
      using errcode = '23514',
            hint = 'saisir au plus le solde restant, ou contre-passer un '
                   'reglement precedent';
  end if;

  return new;
end;
$function$
;

-- app.guard_retired_role
CREATE OR REPLACE FUNCTION app.guard_retired_role()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
begin
  if new.role = 'field_agent' then
    raise exception
      'le rôle agent terrain n’existe plus'
      using errcode = '22023',
            hint = 'Le gestionnaire de ferme a repris ses attributions.';
  end if;

  return new;
end;
$function$
;

-- app.guard_sale_covers_payments
CREATE OR REPLACE FUNCTION app.guard_sale_covers_payments()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_regle numeric(16, 2);
begin
  select coalesce(sum(p.amount), 0)
    into v_regle
  from public.payments p
  where p.sale_id = new.id
    and p.status = 'confirmed';

  if v_regle = 0 then
    return null;
  end if;

  if new.status <> 'confirmed' then
    raise exception
      'cette vente porte % déjà encaissé : contre-passer les règlements '
      'avant de la sortir des comptes',
      v_regle
      using errcode = '23514';
  end if;

  if new.total_amount < v_regle then
    raise exception
      'cette vente tomberait à % alors que % a déjà été encaissé',
      new.total_amount, v_regle
      using errcode = '23514',
            hint = 'contre-passer un reglement avant de baisser le montant';
  end if;

  return null;
end;
$function$
;

-- app.new_payment_reference
CREATE OR REPLACE FUNCTION app.new_payment_reference()
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_alphabet constant text := '23456789ABCDEFGHJKLMNPQRSTUVWXYZ';
  v_candidat text;
begin
  for _ in 1..20 loop
    v_candidat := 'WSN-';
    for _ in 1..6 loop
      v_candidat := v_candidat ||
        substr(v_alphabet, 1 + floor(random() * length(v_alphabet))::int, 1);
    end loop;

    if not exists (
      select 1 from public.subscription_payments where reference = v_candidat
    ) then
      return v_candidat;
    end if;
  end loop;

  -- Vingt echecs d'affilee signifient que l'espace est sature, pas qu'on a
  -- eu de la malchance. Echouer bruyamment vaut mieux que boucler.
  raise exception 'impossible de tirer une référence de paiement libre'
    using errcode = '53400';
end;
$function$
;

-- app.require_active_subscription
CREATE OR REPLACE FUNCTION app.require_active_subscription()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_org uuid := coalesce(new.organization_id, old.organization_id);
begin
  -- PAS DE CONTOURNEMENT POUR LA PLATEFORME (ADR-004).
  if app.organization_write_locked(v_org) then
    raise exception
      'abonnement échu : la saisie est suspendue, vos données restent consultables. Le responsable de l’organisation peut le renouveler'
      using errcode = '42501';
  end if;

  return new;
end;
$function$
;

-- public.accept_invitation
CREATE OR REPLACE FUNCTION public.accept_invitation(p_token text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_user_id uuid := (select auth.uid());
  v_email text;
  v_confirmed timestamptz;
  v_invitation record;
  v_organization_name text;
  v_other_org uuid;
begin
  if v_user_id is null then
    raise exception 'authentification requise' using errcode = '42501';
  end if;

  select u.email, u.email_confirmed_at
  into v_email, v_confirmed
  from auth.users u
  where u.id = v_user_id;

  -- Meme code que « ce n'est pas votre invitation » : les deux refus
  -- doivent se ressembler vus de l'exterieur.
  if v_confirmed is null then
    raise exception 'l’adresse de ce compte n’est pas confirmée'
      using errcode = '42501';
  end if;

  select * into v_invitation
  from public.invitations i
  where i.token_hash = encode(extensions.digest(p_token, 'sha256'), 'hex')
  for update;

  if v_invitation.id is null then
    raise exception 'invitation introuvable' using errcode = '42501';
  end if;

  -- Le jeton designe une adresse. Il ne vaut pas pour une autre.
  --
  -- VERIFIE AVANT L'ETAT, et l'ordre compte : dire « deja acceptee » a
  -- qui n'est pas le destinataire lui apprendrait qu'un jeton en main est
  -- un vrai jeton.
  if lower(btrim(v_email)) <> v_invitation.email then
    raise exception 'cette invitation ne concerne pas ce compte'
      using errcode = '42501';
  end if;

  -- L'ECRITURE QUI ETAIT ICI NE SURVIVAIT PAS. La fonction marquait
  -- l'invitation `expired`, puis levait -- et la levee annulait le
  -- `update` qui la precedait, PostgreSQL n'ayant pas de transaction
  -- autonome. Le statut restait donc `pending` a jamais : la liste du
  -- responsable montrait « En attente » pour une invitation morte, et la
  -- purge, qui ne cherche que `revoked` et `expired`, ne l'emportait
  -- jamais. C'est `purge_closed_invitations` qui traite le cas, plus bas.
  if v_invitation.status = 'expired'
     or (v_invitation.status = 'pending' and v_invitation.expires_at <= now())
  then
    raise exception 'invitation expirée' using errcode = '22023';
  end if;

  -- Acceptee ou revoquee : l'invitation a deja servi, ou on la lui a
  -- retiree. `55000` -- l'objet n'est pas dans l'etat requis -- separe ce
  -- cas de l'expiration, qui appelle une autre conduite.
  if v_invitation.status <> 'pending' then
    raise exception 'invitation déjà %', v_invitation.status
      using errcode = '55000';
  end if;

  -- Une organisation par compte : accepter ailleurs ne se verrait pas.
  select om.organization_id into v_other_org
  from public.organization_members om
  where om.user_id = v_user_id
    and om.status = 'active'
    and om.organization_id <> v_invitation.organization_id
  limit 1;

  if v_other_org is not null then
    raise exception 'ce compte appartient déjà à une autre organisation'
      using errcode = '23505',
            hint = 'Faites-vous retirer de votre organisation actuelle, '
                   'ou utilisez une autre adresse.';
  end if;

  insert into public.organization_members (
    organization_id, user_id, role, status, joined_at, created_by
  ) values (
    v_invitation.organization_id, v_user_id, v_invitation.role,
    'active', now(), v_invitation.created_by
  )
  on conflict (organization_id, user_id) do update
    set status = 'active', joined_at = now();

  if v_invitation.farm_id is not null then
    insert into public.farm_members (
      organization_id, farm_id, user_id, created_by
    ) values (
      v_invitation.organization_id, v_invitation.farm_id, v_user_id,
      v_invitation.created_by
    )
    on conflict (farm_id, user_id) do nothing;
  end if;

  update public.invitations
  set status = 'accepted',
      accepted_at = now(),
      accepted_by = v_user_id,
      updated_at = now()
  where id = v_invitation.id;

  select o.name into v_organization_name
  from public.organizations o
  where o.id = v_invitation.organization_id;

  return jsonb_build_object(
    'organization_id', v_invitation.organization_id,
    'organization_name', v_organization_name,
    'role', v_invitation.role,
    'farm_id', v_invitation.farm_id
  );
end;
$function$
;

-- public.attach_provider_checkout
CREATE OR REPLACE FUNCTION public.attach_provider_checkout(p_reference text, p_provider_payment_id text, p_checkout_url text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_paiement public.subscription_payments%rowtype;
begin
  update public.subscription_payments
  set provider_payment_id = coalesce(p_provider_payment_id, provider_payment_id),
      checkout_url        = coalesce(p_checkout_url, checkout_url),
      updated_at          = now()
  where reference = p_reference
    and status in ('pending', 'processing')
  returning * into v_paiement;

  if not found then
    raise exception 'référence inconnue ou déjà réglée' using errcode = '22023';
  end if;

  return jsonb_build_object(
    'reference',    v_paiement.reference,
    'checkout_url', v_paiement.checkout_url
  );
end;
$function$
;

-- public.cancel_subscription_checkout
CREATE OR REPLACE FUNCTION public.cancel_subscription_checkout(p_reference text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_paiement public.subscription_payments%rowtype;
begin
  select * into v_paiement
  from public.subscription_payments
  where reference = p_reference
  for update;

  if not found then
    raise exception 'référence inconnue' using errcode = '22023';
  end if;

  if not app.has_org_role(
       v_paiement.organization_id,
       array['farm_manager']::public.org_role[]
     ) then
    raise exception 'réservé au responsable de l’organisation'
      using errcode = '42501';
  end if;

  if v_paiement.status <> 'pending' then
    raise exception 'ce règlement n’est plus annulable' using errcode = '22023';
  end if;

  update public.subscription_payments
  set status = 'cancelled', updated_at = now()
  where id = v_paiement.id;

  insert into public.subscription_events
    (organization_id, subscription_id, payment_id, event_type, provider,
     amount, currency, payload)
  values
    (v_paiement.organization_id, v_paiement.subscription_id, v_paiement.id,
     'payment_cancelled', v_paiement.provider, v_paiement.amount,
     v_paiement.currency,
     jsonb_build_object('reference', v_paiement.reference, 'by', 'client'));

  return jsonb_build_object(
    'reference', v_paiement.reference,
    'status',    'cancelled'
  );
end;
$function$
;

-- public.close_period
CREATE OR REPLACE FUNCTION public.close_period(p_farm_id uuid, p_month date, p_note text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_user     uuid := (select auth.uid());
  v_org      uuid;
  v_month    date := date_trunc('month', p_month)::date;
  v_existing public.period_closures%rowtype;
  v_row      public.period_closures%rowtype;
  v_ouvert   date;
begin
  if v_user is null then
    raise exception 'authentification requise'
      using errcode = '42501';
  end if;

  select f.organization_id into v_org
  from public.farms f
  where f.id = p_farm_id;

  -- Meme message qu'un refus de droit : dire « cette ferme n'existe pas »
  -- a qui n'y a pas acces revient a confirmer qu'elle existe ailleurs.
  if v_org is null
     or not app.has_farm_access(p_farm_id)
     or not app.has_org_role(
              v_org, array['farm_manager']::public.org_role[]) then
    raise exception 'réservé au responsable de cette ferme'
      using errcode = '42501';
  end if;

  -- LE MOIS DOIT ETRE REVOLU. Sans cette garde, un responsable qui
  -- cloture le 2 septembre tue son mois en cours -- et comme il n'y a pas
  -- de reouverture, il le tue pour de bon.
  if v_month >= date_trunc('month', current_date)::date then
    raise exception
      'le mois % n’est pas révolu : il se clôture à partir du %',
      to_char(v_month, 'MM/YYYY'),
      to_char((v_month + interval '1 month')::date, 'DD/MM/YYYY')
      using errcode = '22023';
  end if;

  select pc.* into v_existing
  from public.period_closures pc
  where pc.farm_id = p_farm_id
    and pc.period_month = v_month;

  -- IDEMPOTENT. Deux appareils qui cloturent le meme mois obtiennent la
  -- meme reponse, et la seconde n'est pas une erreur.
  if found then
    return jsonb_build_object(
      'period_month', v_existing.period_month,
      'closed_at', v_existing.closed_at,
      'closed_by', v_existing.closed_by,
      'already_closed', true
    );
  end if;

  -- DANS L'ORDRE. Clore septembre en laissant aout ouvert produirait un
  -- verrou en gruyere : le bilan de septembre serait arrete pendant qu'un
  -- mois plus ancien continue de bouger.
  select min(t.mois) into v_ouvert
  from (
    select date_trunc('month', c.collection_date)::date as mois
      from public.egg_collections c where c.farm_id = p_farm_id
    union all
    select date_trunc('month', e.occurred_on)::date
      from public.livestock_events e where e.farm_id = p_farm_id
    union all
    select date_trunc('month', m.occurred_on)::date
      from public.inventory_movements m where m.farm_id = p_farm_id
    union all
    select date_trunc('month', x.incurred_on)::date
      from public.expenses x where x.farm_id = p_farm_id
    union all
    select date_trunc('month', v.occurred_on)::date
      from public.sales v where v.farm_id = p_farm_id
    union all
    select date_trunc('month', pa.paid_on)::date
      from public.payments pa
      join public.sales v2 on v2.id = pa.sale_id
     where v2.farm_id = p_farm_id
  ) t
  where t.mois < v_month
    and not exists (
      select 1
      from public.period_closures pc
      where pc.farm_id = p_farm_id
        and pc.period_month = t.mois
    );

  if v_ouvert is not null then
    raise exception
      'clôturez d’abord % : un mois antérieur porte des données et reste '
      'ouvert',
      to_char(v_ouvert, 'MM/YYYY')
      using errcode = '22023';
  end if;

  insert into public.period_closures
    (organization_id, farm_id, period_month, closed_by, note)
  values
    (v_org, p_farm_id, v_month, v_user, nullif(btrim(p_note), ''))
  returning * into v_row;

  return jsonb_build_object(
    'period_month', v_row.period_month,
    'closed_at', v_row.closed_at,
    'closed_by', v_row.closed_by,
    'already_closed', false
  );

exception
  -- Deux appareils exactement simultanes : le second perd la course a
  -- l'insertion, pas la reponse.
  when unique_violation then
    select pc.* into v_existing
    from public.period_closures pc
    where pc.farm_id = p_farm_id
      and pc.period_month = v_month;

    return jsonb_build_object(
      'period_month', v_existing.period_month,
      'closed_at', v_existing.closed_at,
      'closed_by', v_existing.closed_by,
      'already_closed', true
    );
end;
$function$
;

-- public.create_invitation
CREATE OR REPLACE FUNCTION public.create_invitation(p_email text, p_role org_role, p_farm_id uuid DEFAULT NULL::uuid, p_valid_for interval DEFAULT '7 days'::interval, p_organization_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_user_id uuid := (select auth.uid());
  v_is_platform boolean;
  v_organization_id uuid;
  v_email text := lower(btrim(p_email));
  v_token text;
  v_invitation_id uuid;
begin
  if v_user_id is null then
    raise exception 'authentification requise' using errcode = '42501';
  end if;

  if position('@' in v_email) < 2 then
    raise exception 'adresse invalide' using errcode = '22023';
  end if;

  v_is_platform := app.is_platform_admin();

  if v_is_platform and p_organization_id is not null then
    -- L'equipe plateforme designe l'organisation cible.
    if not exists (
      select 1 from public.organizations o where o.id = p_organization_id
    ) then
      raise exception 'organisation inconnue' using errcode = '23503';
    end if;
    v_organization_id := p_organization_id;
  else
    -- Tout le monde d'autre invite dans SA propre organisation, quel que
    -- soit le parametre transmis.
    select om.organization_id into v_organization_id
    from public.organization_members om
    where om.user_id = v_user_id and om.status = 'active'
    limit 1;

    if v_organization_id is null then
      raise exception 'aucune organisation active' using errcode = '42501';
    end if;

    if not app.has_org_role(
         v_organization_id, array['farm_manager']::public.org_role[]
       ) then
      raise exception 'droit insuffisant pour inviter'
        using errcode = '42501';
    end if;
  end if;

  if p_farm_id is not null
     and not exists (
       select 1 from public.farms f
       where f.id = p_farm_id and f.organization_id = v_organization_id
     ) then
    raise exception 'ferme inconnue dans cette organisation'
      using errcode = '23503';
  end if;

  if exists (
    select 1 from public.organization_members om
    join public.profiles p on p.id = om.user_id
    where om.organization_id = v_organization_id and p.email = v_email
  ) then
    raise exception 'cette adresse est déjà membre de l’organisation'
      using errcode = '23505';
  end if;

  v_token := encode(extensions.gen_random_bytes(32), 'hex');

  update public.invitations
  set status = 'revoked', updated_at = now()
  where organization_id = v_organization_id
    and email = v_email
    and status = 'pending';

  insert into public.invitations (
    organization_id, email, role, farm_id, token_hash, expires_at,
    created_by
  ) values (
    v_organization_id, v_email, p_role, p_farm_id,
    encode(extensions.digest(v_token, 'sha256'), 'hex'),
    now() + p_valid_for,
    v_user_id
  )
  returning id into v_invitation_id;

  return jsonb_build_object(
    'invitation_id', v_invitation_id,
    'organization_id', v_organization_id,
    'email', v_email,
    'role', p_role,
    'expires_at', now() + p_valid_for,
    'token', v_token
  );
end;
$function$
;

-- public.delete_farm
CREATE OR REPLACE FUNCTION public.delete_farm(p_farm_id uuid, p_confirm_name text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_farm public.farms%rowtype;
begin
  if not app.is_platform_admin() then
    raise exception 'réservé à l’équipe plateforme' using errcode = '42501';
  end if;

  select * into v_farm from public.farms where id = p_farm_id;

  if not found then
    raise exception 'ferme introuvable' using errcode = '22023';
  end if;

  if btrim(coalesce(p_confirm_name, '')) is distinct from btrim(v_farm.name) then
    raise exception
      'le nom saisi ne correspond pas à la ferme' using errcode = '22023';
  end if;

  -- LA TRACE D'ABORD. Ecrite tant que la ferme existe encore, et
  -- conservee ensuite : `farm_id` ne porte aucune cle etrangere.
  insert into public.audit_log (
    actor_user_id, is_platform_actor, organization_id, farm_id,
    action, entity_type, entity_id, before_data
  )
  values (
    (select auth.uid()), true, v_farm.organization_id, v_farm.id,
    'delete', 'farm', v_farm.id, to_jsonb(v_farm)
  );

  perform app.purge_farm_contents(p_farm_id);
  delete from public.farms where id = p_farm_id;

  return jsonb_build_object(
    'farm_id', v_farm.id,
    'farm_name', v_farm.name,
    'organization_id', v_farm.organization_id
  );
end;
$function$
;

-- public.delete_organization
CREATE OR REPLACE FUNCTION public.delete_organization(p_organization_id uuid, p_confirm_name text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_org public.organizations%rowtype;
  v_farm record;
  v_farms integer := 0;
  v_members integer := 0;
begin
  if not app.is_platform_admin() then
    raise exception 'réservé à l’équipe plateforme' using errcode = '42501';
  end if;

  select * into v_org from public.organizations where id = p_organization_id;

  if not found then
    raise exception 'organisation introuvable' using errcode = '22023';
  end if;

  if btrim(coalesce(p_confirm_name, '')) is distinct from btrim(v_org.name) then
    raise exception
      'le nom saisi ne correspond pas à l’organisation' using errcode = '22023';
  end if;

  select count(*) into v_farms
    from public.farms where organization_id = p_organization_id;

  select count(*) into v_members
    from public.organization_members where organization_id = p_organization_id;

  insert into public.audit_log (
    actor_user_id, is_platform_actor, organization_id,
    action, entity_type, entity_id, before_data
  )
  values (
    (select auth.uid()), true, v_org.id,
    'delete', 'organization', v_org.id,
    to_jsonb(v_org) || jsonb_build_object('farms', v_farms, 'members', v_members)
  );

  -- Chaque ferme est videe avant que la cascade de l'organisation ne
  -- tente de l'emporter : sans cela, les `restrict` des enfants
  -- bloqueraient la suppression entiere.
  for v_farm in
    select id from public.farms where organization_id = p_organization_id
  loop
    perform app.purge_farm_contents(v_farm.id);
  end loop;

  -- Le reste suit en cascade : farms, attachments, invitations,
  -- mortality_causes, organization_members, subscriptions,
  -- subscription_events.
  delete from public.organizations where id = p_organization_id;

  return jsonb_build_object(
    'organization_id', v_org.id,
    'organization_name', v_org.name,
    'farms_deleted', v_farms,
    'members_removed', v_members
  );
end;
$function$
;

-- public.fail_subscription_payment
CREATE OR REPLACE FUNCTION public.fail_subscription_payment(p_provider text, p_provider_event_id text, p_reference text, p_status payment_status DEFAULT 'failed'::payment_status, p_reason text DEFAULT NULL::text, p_payload jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_paiement public.subscription_payments%rowtype;
begin
  if p_status not in ('failed', 'cancelled', 'expired', 'processing') then
    raise exception 'statut d’échec inattendu : %', p_status
      using errcode = '22023';
  end if;

  if p_provider_event_id is not null and exists (
    select 1 from public.subscription_events
    where provider = p_provider and provider_event_id = p_provider_event_id
  ) then
    return jsonb_build_object('applied', false, 'reason', 'already_applied');
  end if;

  select * into v_paiement
  from public.subscription_payments
  where reference = p_reference
  for update;

  if not found then
    return jsonb_build_object('applied', false, 'reason', 'unknown_reference');
  end if;

  -- UN ECHEC N'EFFACE JAMAIS UN REGLEMENT. Stripe envoie parfois un
  -- `payment_intent.payment_failed` apres une capture reussie sur une
  -- autre tentative de la meme session.
  if v_paiement.status in ('succeeded', 'refunded') then
    return jsonb_build_object('applied', false, 'reason', 'already_settled');
  end if;

  update public.subscription_payments
  set status = p_status,
      failure_reason = coalesce(p_reason, failure_reason),
      updated_at = now()
  where id = v_paiement.id;

  insert into public.subscription_events
    (organization_id, subscription_id, payment_id, event_type, provider,
     provider_event_id, amount, currency, payload)
  values
    (v_paiement.organization_id, v_paiement.subscription_id, v_paiement.id,
     case when p_status = 'cancelled' then 'payment_cancelled'
          else 'payment_failed' end,
     p_provider, p_provider_event_id,
     v_paiement.amount, v_paiement.currency,
     p_payload || jsonb_build_object('reason', p_reason, 'status', p_status));

  return jsonb_build_object('applied', true, 'status', p_status);
end;
$function$
;

-- public.invitation_preview
CREATE OR REPLACE FUNCTION public.invitation_preview(p_token text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_user_id uuid := (select auth.uid());
  v_email text;
  v_confirmed timestamptz;
  v_invitation record;
begin
  if v_user_id is null then
    raise exception 'authentification requise' using errcode = '42501';
  end if;

  select u.email, u.email_confirmed_at
  into v_email, v_confirmed
  from auth.users u
  where u.id = v_user_id;

  if v_confirmed is null then
    raise exception 'l’adresse de ce compte n’est pas confirmée'
      using errcode = '42501';
  end if;

  select * into v_invitation
  from public.invitations i
  where i.token_hash = encode(extensions.digest(p_token, 'sha256'), 'hex');

  if v_invitation.id is null then
    raise exception 'invitation introuvable' using errcode = '42501';
  end if;

  if lower(btrim(v_email)) <> v_invitation.email then
    raise exception 'cette invitation ne concerne pas ce compte'
      using errcode = '42501';
  end if;

  if v_invitation.status = 'expired'
     or (v_invitation.status = 'pending' and v_invitation.expires_at <= now())
  then
    raise exception 'invitation expirée' using errcode = '22023';
  end if;

  if v_invitation.status <> 'pending' then
    raise exception 'invitation déjà %', v_invitation.status
      using errcode = '55000';
  end if;

  return jsonb_build_object(
    'email', v_invitation.email,
    'organization_id', v_invitation.organization_id,
    'organization_name', (
      select o.name from public.organizations o
      where o.id = v_invitation.organization_id
    ),
    'role', v_invitation.role,
    'farm_id', v_invitation.farm_id,
    'farm_name', (
      select f.name from public.farms f where f.id = v_invitation.farm_id
    ),
    'expires_at', v_invitation.expires_at,
    -- Ce que l'ecran doit demander. Un compte cree par invitation n'a
    -- ni nom ni mot de passe ; un compte deja constitue n'a que
    -- l'invitation a confirmer.
    'profile_complete', coalesce(
      (select length(btrim(coalesce(p.full_name, ''))) > 0
       from public.profiles p where p.id = v_user_id),
      false
    )
  );
end;
$function$
;

-- public.platform_organizations
CREATE OR REPLACE FUNCTION public.platform_organizations()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_result jsonb;
begin
  if not app.is_platform_admin() then
    raise exception 'réservé à l’équipe plateforme' using errcode = '42501';
  end if;

  select coalesce(jsonb_agg(entry order by entry ->> 'name'), '[]'::jsonb)
  into v_result
  from (
    select jsonb_build_object(
             'id', o.id,
             'name', o.name,
             'slug', o.slug,
             'created_at', o.created_at,
             'legal_name', o.legal_name,
             'legal_form', o.legal_form,
             'tax_id', o.tax_id,
             'trade_register', o.trade_register,
             'tax_regime', o.tax_regime,
             'address', o.address,
             'phone', o.phone,
             'contact_email', o.contact_email,
             'farms', (
               select coalesce(
                 jsonb_agg(
                   jsonb_build_object(
                     'id', f.id, 'name', f.name, 'is_active', f.is_active
                   ) order by f.name
                 ), '[]'::jsonb)
               from public.farms f
               where f.organization_id = o.id
             ),
             'members', (
               select coalesce(
                 jsonb_agg(
                   jsonb_build_object(
                     'user_id', m.user_id,
                     'email', pr.email,
                     'full_name', pr.full_name,
                     'role', m.role,
                     'status', m.status,
                     'joined_at', m.created_at
                   ) order by m.created_at
                 ), '[]'::jsonb)
               from public.organization_members m
               left join public.profiles pr on pr.id = m.user_id
               where m.organization_id = o.id
             ),
             'pending_invitations', (
               select count(*)
               from public.invitations i
               where i.organization_id = o.id
                 and i.status = 'pending'
                 and i.expires_at > now()
             )
           ) as entry
    from public.organizations o
  ) rows;

  return v_result;
end;
$function$
;

-- public.provision_organization
CREATE OR REPLACE FUNCTION public.provision_organization(p_name text, p_manager_email text, p_farm_name text DEFAULT NULL::text, p_slug text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_user_id uuid := (select auth.uid());
  v_organization_id uuid;
  v_farm_id uuid;
  v_slug text;
  v_invitation jsonb;
begin
  if not app.is_platform_admin() then
    raise exception 'réservé à l’équipe plateforme' using errcode = '42501';
  end if;

  if length(btrim(coalesce(p_name, ''))) = 0 then
    raise exception 'le nom de l’organisation est obligatoire'
      using errcode = '22023';
  end if;

  -- Identifiant lisible derive du nom, si l'appelant n'en fournit pas.
  v_slug := coalesce(
    nullif(btrim(lower(p_slug)), ''),
    regexp_replace(
      regexp_replace(lower(btrim(p_name)), '[^a-z0-9]+', '-', 'g'),
      '(^-+|-+$)', '', 'g'
    )
  );

  if exists (select 1 from public.organizations o where o.slug = v_slug) then
    v_slug := v_slug || '-' || substr(gen_random_uuid()::text, 1, 6);
  end if;

  insert into public.organizations (name, slug, created_by)
  values (btrim(p_name), v_slug, v_user_id)
  returning id into v_organization_id;

  if length(btrim(coalesce(p_farm_name, ''))) > 0 then
    insert into public.farms (organization_id, name, created_by)
    values (v_organization_id, btrim(p_farm_name), v_user_id)
    returning id into v_farm_id;
  end if;

  v_invitation := public.create_invitation(
    p_email => p_manager_email,
    p_role => 'farm_manager',
    p_farm_id => null,
    p_valid_for => interval '14 days',
    p_organization_id => v_organization_id
  );

  return jsonb_build_object(
    'organization_id', v_organization_id,
    'organization_name', btrim(p_name),
    'slug', v_slug,
    'farm_id', v_farm_id,
    'invitation', v_invitation
  );
end;
$function$
;

-- public.purge_closed_invitations
CREATE OR REPLACE FUNCTION public.purge_closed_invitations()
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_org uuid;
  v_deleted integer;
begin
  select organization_id into v_org
  from public.organization_members
  where user_id = (select auth.uid())
    and role = 'farm_manager'
    and status = 'active'
  limit 1;

  if v_org is null then
    raise exception 'réservé au responsable de l’organisation'
      using errcode = '42501';
  end if;

  with removed as (
    delete from public.invitations
    where organization_id = v_org
      and (
        status in ('revoked', 'expired')
        or (status = 'pending' and expires_at <= now())
      )
    returning 1
  )
  select count(*) into v_deleted from removed;

  return v_deleted;
end;
$function$
;

-- public.record_farm_transfer
CREATE OR REPLACE FUNCTION public.record_farm_transfer(p_from_farm uuid, p_to_farm uuid, p_quantity integer, p_occurred_on date, p_operation_id uuid, p_notes text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_user  uuid := (select auth.uid());
  v_org   uuid;
  v_role  public.org_role;
  v_group uuid := gen_random_uuid();
  v_present integer;
  v_existing public.livestock_events%rowtype;
begin
  if v_user is null then
    raise exception 'authentification requise'
      using errcode = '42501';
  end if;

  if p_from_farm = p_to_farm then
    raise exception 'une ferme ne se transfère pas à elle-même'
      using errcode = '22023';
  end if;

  if p_quantity is null or p_quantity <= 0 then
    raise exception 'la quantité transférée doit être positive'
      using errcode = '22023';
  end if;

  select om.organization_id, om.role
    into v_org, v_role
  from public.organization_members om
  where om.user_id = v_user
    and om.status = 'active'
  order by om.created_at
  limit 1;

  if v_org is null
     or not (v_role = any (
       array['farm_manager', 'farm_operator']::public.org_role[])) then
    raise exception 'ce geste n’appartient pas à votre rôle'
      using errcode = '42501';
  end if;

  -- ON N'ENVOIE QUE DEPUIS UNE FERME OU L'ON TRAVAILLE. La ferme qui
  -- recoit, elle, n'a qu'a etre de la meme organisation : c'est le sens
  -- meme d'un transfert, et l'exiger dans le perimetre de l'appelant
  -- rendrait impossible d'envoyer vers une ferme qu'il ne suit pas.
  if not (p_from_farm = any (app.current_user_farm_ids())) then
    raise exception 'ferme d’origine hors de votre périmètre'
      using errcode = '42501';
  end if;

  if not exists (
    select 1 from public.farms f
    where f.id = p_to_farm and f.organization_id = v_org
  ) then
    raise exception 'ferme de destination inconnue dans votre organisation'
      using errcode = '42501';
  end if;

  -- IDEMPOTENCE (question 2 des neuf). Rejouee avec le meme
  -- `operation_id` -- reseau coupe au mauvais moment, bouton touche deux
  -- fois -- la fonction rend le transfert deja enregistre au lieu d'en
  -- creer un second. Sans cela, une poignee de poules serait comptee
  -- deux fois dans les deux fermes.
  select * into v_existing
  from public.livestock_events e
  where e.organization_id = v_org
    and e.operation_id = p_operation_id
  limit 1;

  if found then
    return jsonb_build_object(
      'transfer_group_id', v_existing.transfer_group_id,
      'created', false
    );
  end if;

  -- ON N'ENVOIE PAS PLUS DE POULES QU'IL N'Y EN A. Sans ce controle,
  -- l'effectif de la ferme d'origine passerait sous zero -- ce qui n'a
  -- aucun sens et se propagerait a tous les taux qui en dependent.
  select coalesce(p.current_count, 0)
    into v_present
  from public.farm_populations p
  where p.farm_id = p_from_farm;

  if coalesce(v_present, 0) < p_quantity then
    raise exception 'la ferme d’origine ne compte que % poules',
      coalesce(v_present, 0)
      using errcode = '22023';
  end if;

  -- LES DEUX COTES, DANS LA MEME INSTRUCTION. Une seule reussit ou
  -- aucune : c'est ce qui rend un envoi sans reception impossible.
  insert into public.livestock_events
    (organization_id, farm_id, event_type, quantity, occurred_on,
     transfer_group_id, counterpart_farm_id, notes, operation_id, created_by)
  values
    (v_org, p_from_farm, 'transfer_out', p_quantity, p_occurred_on,
     v_group, p_to_farm, p_notes, p_operation_id, v_user),
    (v_org, p_to_farm, 'transfer_in', p_quantity, p_occurred_on,
     v_group, p_from_farm, p_notes, gen_random_uuid(), v_user);

  return jsonb_build_object('transfer_group_id', v_group, 'created', true);
end;
$function$
;

-- public.remove_member
CREATE OR REPLACE FUNCTION public.remove_member(p_user_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_actor uuid := (select auth.uid());
  v_actor_org uuid;
  v_member public.organization_members%rowtype;
  v_managers integer;
  v_name text;
begin
  if v_actor is null then
    raise exception 'authentification requise' using errcode = '42501';
  end if;

  -- L'ORGANISATION DE L'APPELANT D'ABORD. C'est elle qui borne tout ce
  -- qui suit : sans elle, rien n'est cherche, donc rien n'est revele.
  select om.organization_id
    into v_actor_org
  from public.organization_members om
  where om.user_id = v_actor
    and om.status = 'active'
    and om.role = 'farm_manager'
  order by om.created_at
  limit 1;

  if v_actor_org is null then
    raise exception 'réservé au responsable de l’organisation'
      using errcode = '42501';
  end if;

  -- La recherche est BORNEE a cette organisation. Un identifiant d'un
  -- autre client rend « membre introuvable » exactement comme un
  -- identifiant qui n'existe nulle part : les deux cas sont
  -- indistinguables de l'exterieur.
  select * into v_member
  from public.organization_members
  where user_id = p_user_id
    and organization_id = v_actor_org;

  if not found then
    raise exception 'membre introuvable' using errcode = '22023';
  end if;

  if p_user_id = v_actor then
    raise exception 'vous ne pouvez pas vous retirer vous-même'
      using errcode = '22023';
  end if;

  if v_member.role = 'farm_manager' and v_member.status = 'active' then
    select count(*) into v_managers
    from public.organization_members
    where organization_id = v_member.organization_id
      and role = 'farm_manager'
      and status = 'active';

    if v_managers <= 1 then
      raise exception
        'dernier responsable actif : nommez-en un autre avant de le retirer'
        using errcode = '22023';
    end if;
  end if;

  select full_name into v_name from public.profiles where id = p_user_id;

  -- LA TRACE PRECEDE LA SUPPRESSION. Ecrite apres, elle porterait sur des
  -- lignes qui n'existent plus, et « qui a retire Mamadou » n'aurait plus
  -- de reponse.
  insert into public.audit_log (
    actor_user_id, organization_id, action, entity_type, entity_id,
    before_data
  )
  values (
    v_actor, v_member.organization_id, 'delete', 'organization_member',
    p_user_id,
    to_jsonb(v_member) || jsonb_build_object('full_name', v_name)
  );

  delete from public.farm_members
   where user_id = p_user_id and organization_id = v_member.organization_id;

  delete from public.organization_members
   where user_id = p_user_id and organization_id = v_member.organization_id;

  return jsonb_build_object(
    'user_id', p_user_id,
    'organization_id', v_member.organization_id
  );
end;
$function$
;

-- public.request_subscription_cancellation
CREATE OR REPLACE FUNCTION public.request_subscription_cancellation(p_cancel boolean DEFAULT true, p_organization_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_org uuid;
  v_sub public.subscriptions%rowtype;
begin
  v_org := coalesce(p_organization_id, (
    select om.organization_id
    from public.organization_members om
    where om.user_id = (select auth.uid())
      and om.status = 'active'
      and om.role = 'farm_manager'
    limit 1
  ));

  if v_org is null
     or not app.has_org_role(v_org, array['farm_manager']::public.org_role[])
  then
    raise exception 'réservé au responsable de l’organisation'
      using errcode = '42501';
  end if;

  update public.subscriptions
  set cancel_at_period_end = p_cancel, updated_at = now()
  where organization_id = v_org
  returning * into v_sub;

  if not found then
    raise exception 'aucun abonnement à résilier' using errcode = '22023';
  end if;

  return jsonb_build_object(
    'cancel_at_period_end', v_sub.cancel_at_period_end,
    'current_period_end',   v_sub.current_period_end
  );
end;
$function$
;

-- public.set_notification_preference
CREATE OR REPLACE FUNCTION public.set_notification_preference(p_kind notification_kind, p_channel notification_channel, p_enabled boolean)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_user uuid := (select auth.uid());
  v_org  uuid;
  v_role public.org_role;
begin
  if v_user is null then
    raise exception 'authentification requise'
      using errcode = '42501';
  end if;

  select om.organization_id, om.role
    into v_org, v_role
  from public.organization_members om
  where om.user_id = v_user
    and om.status = 'active'
  order by om.created_at
  limit 1;

  if v_org is null then
    raise exception 'aucune organisation active'
      using errcode = '42501';
  end if;

  -- UN ROLE NE S'ABONNE PAS A CE QUI NE LE REGARDE PAS. Sans ce garde,
  -- un agent pourrait activer les creances par un appel direct et lire,
  -- dans le titre de l'alerte, le nom d'un client et un montant.
  if not (v_role = any (app.notification_audience(p_kind))) then
    raise exception 'cette alerte ne concerne pas votre rôle'
      using errcode = '42501';
  end if;

  insert into public.notification_preferences
    (organization_id, user_id, kind, channel, enabled)
  values (v_org, v_user, p_kind, p_channel, p_enabled)
  on conflict (user_id, organization_id, kind, channel) do update
    set enabled = excluded.enabled,
        updated_at = now();
end;
$function$
;

-- public.set_operational_settings
CREATE OR REPLACE FUNCTION public.set_operational_settings(p_receivable_due_days integer DEFAULT NULL::integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_user uuid := (select auth.uid());
  v_org  uuid;
  v_row  public.organizations%rowtype;
begin
  if v_user is null then
    raise exception 'authentification requise'
      using errcode = '42501';
  end if;

  select om.organization_id
    into v_org
  from public.organization_members om
  where om.user_id = v_user
    and om.status = 'active'
    and om.role = 'farm_manager'
  order by om.created_at
  limit 1;

  if v_org is null then
    raise exception 'réservé au responsable de l’organisation'
      using errcode = '42501';
  end if;

  update public.organizations o
     set receivable_due_days = coalesce(
           p_receivable_due_days, o.receivable_due_days)
   where o.id = v_org
  returning * into v_row;

  return jsonb_build_object(
    'receivable_due_days', v_row.receivable_due_days
  );
end;
$function$
;

-- public.set_subscription
CREATE OR REPLACE FUNCTION public.set_subscription(p_organization_id uuid, p_plan_code text, p_status subscription_status, p_period_end timestamp with time zone, p_provider text DEFAULT 'manual'::text, p_provider_ref text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_plan     public.plans%rowtype;
  v_existant uuid;
  v_after    public.subscriptions%rowtype;
begin
  if not app.is_platform_admin() then
    raise exception 'réservé à l’équipe Wousson'
      using errcode = '42501';
  end if;

  select * into v_plan from public.plans where code = p_plan_code;
  if not found then
    raise exception 'plan inconnu : %', p_plan_code
      using errcode = '22023';
  end if;

  select id into v_existant
  from public.subscriptions
  where organization_id = p_organization_id;

  -- `cancelled_at` EST EXIGE PAR LA CONTRAINTE quand le statut est
  -- « resilie ». Une resiliation sans date ne dit pas depuis quand, et
  -- c'est precisement ce qu'on demande six mois plus tard.
  insert into public.subscriptions
    (organization_id, plan_id, status, current_period_start,
     current_period_end, cancelled_at, provider, provider_subscription_id)
  values
    (p_organization_id, v_plan.id, p_status, now(), p_period_end,
     case when p_status = 'cancelled' then now() end,
     p_provider, p_provider_ref)
  on conflict (organization_id) do update
    set plan_id = excluded.plan_id,
        status = excluded.status,
        -- La periode COURANTE ne se reecrit pas a chaque prolongation :
        -- sans cela, « client depuis » repartirait de zero a chaque
        -- reglement.
        current_period_start = coalesce(
          public.subscriptions.current_period_start,
          excluded.current_period_start),
        current_period_end = excluded.current_period_end,
        cancelled_at = excluded.cancelled_at,
        provider = excluded.provider,
        provider_subscription_id = coalesce(
          excluded.provider_subscription_id,
          public.subscriptions.provider_subscription_id),
        updated_at = now()
  returning * into v_after;

  -- LA TRACE SUIT LE CHANGEMENT, toujours. Un abonnement prolonge sans
  -- rien dans `subscription_events` ne se reconstitue pas six mois plus
  -- tard, quand un client conteste une suspension.
  insert into public.subscription_events
    (organization_id, subscription_id, event_type, provider, amount,
     currency, payload)
  values (
    p_organization_id,
    v_after.id,
    case when v_existant is null then 'created' else 'renewed' end,
    p_provider,
    v_plan.price_amount,
    v_plan.currency,
    jsonb_build_object(
      'plan', p_plan_code,
      'status', p_status,
      'provider_ref', p_provider_ref,
      'period_end', p_period_end
    )
  );

  return jsonb_build_object(
    'subscription_id', v_after.id,
    'status', v_after.status,
    'current_period_end', v_after.current_period_end
  );
end;
$function$
;

-- public.start_subscription_checkout
CREATE OR REPLACE FUNCTION public.start_subscription_checkout(p_plan_code text, p_provider text, p_organization_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_org       uuid;
  v_provider  public.payment_providers%rowtype;
  v_plan      public.plans%rowtype;
  v_prix      public.plan_prices%rowtype;
  v_ouvert    public.subscription_payments%rowtype;
  v_sub       public.subscriptions%rowtype;
  v_type      text;
  v_paiement  public.subscription_payments%rowtype;
begin
  -- --- Qui, et pour quelle organisation -------------------------------
  --
  -- Le responsable, et lui seul (`billing.pay`). Le gestionnaire tient les
  -- comptes de la ferme, pas l'abonnement de l'organisation.
  if p_organization_id is not null then
    v_org := p_organization_id;
  else
    select om.organization_id into v_org
    from public.organization_members om
    where om.user_id = (select auth.uid())
      and om.status = 'active'
      and om.role = 'farm_manager'
    limit 1;
  end if;

  if v_org is null
     or not app.has_org_role(v_org, array['farm_manager']::public.org_role[])
  then
    raise exception 'réservé au responsable de l’organisation'
      using errcode = '42501';
  end if;

  -- --- Le fournisseur --------------------------------------------------
  select * into v_provider
  from public.payment_providers
  where code = p_provider and is_active and is_client_selectable;

  if not found then
    raise exception 'moyen de paiement indisponible : %', p_provider
      using errcode = '22023';
  end if;

  -- --- Le plan et son tarif --------------------------------------------
  select * into v_plan from public.plans where code = p_plan_code and is_active;
  if not found then
    raise exception 'offre inconnue : %', p_plan_code
      using errcode = '22023';
  end if;

  -- LA DEVISE EST DEDUITE, jamais recue : l'intersection entre ce que le
  -- fournisseur debite et ce que le plan publie. L'ordre du tableau du
  -- fournisseur fait la preference.
  select pp.* into v_prix
  from public.plan_prices pp
  where pp.plan_id = v_plan.id
    and pp.is_active
    and pp.billing_interval = v_plan.billing_interval
    and pp.currency = any (v_provider.currencies)
  order by array_position(v_provider.currencies, pp.currency)
  limit 1;

  if not found then
    raise exception
      '% ne règle pas en %. Aucun tarif n’est publié dans une devise qu’il accepte.',
      v_provider.label, v_plan.currency
      using errcode = '22023';
  end if;

  -- --- Une intention valide existe deja : on rend la meme --------------
  select * into v_ouvert
  from public.subscription_payments
  where organization_id = v_org
    and provider = v_provider.code
    and plan_id = v_plan.id
    and status in ('pending', 'processing')
    and expires_at > now()
  order by created_at desc
  limit 1;

  if found then
    return jsonb_build_object(
      'payment_id',      v_ouvert.id,
      'organization_id', v_ouvert.organization_id,
      'reference',       v_ouvert.reference,
      'provider',        v_ouvert.provider,
      'amount',          v_ouvert.amount,
      'currency',        v_ouvert.currency,
      'checkout_url',    v_ouvert.checkout_url,
      'hosted_checkout', v_provider.hosted_checkout,
      'idempotency_key', v_ouvert.idempotency_key,
      'expires_at',      v_ouvert.expires_at,
      'plan_name',       v_plan.name,
      'reused',          true
    );
  end if;

  select * into v_sub
  from public.subscriptions
  where organization_id = v_org;

  v_type := case
    when v_sub.id is null then 'subscription_initial'
    else 'subscription_renewal'
  end;

  -- SEPT JOURS. Le temps d'aller chez un agent Orange Money, ce qui ne se
  -- fait pas toujours le jour meme. Au-dela, le tarif pourrait avoir
  -- change sous la reference.
  insert into public.subscription_payments
    (organization_id, subscription_id, plan_id, provider, reference,
     payment_type, status, amount, currency, billing_interval,
     expires_at, created_by, metadata)
  values
    (v_org, v_sub.id, v_plan.id, v_provider.code, app.new_payment_reference(),
     v_type, 'pending', v_prix.amount, v_prix.currency, v_prix.billing_interval,
     now() + interval '7 days', (select auth.uid()),
     jsonb_build_object('plan_code', v_plan.code))
  returning * into v_paiement;

  return jsonb_build_object(
    'payment_id',      v_paiement.id,
    'organization_id', v_paiement.organization_id,
    'reference',       v_paiement.reference,
    'provider',        v_paiement.provider,
    'amount',          v_paiement.amount,
    'currency',        v_paiement.currency,
    'checkout_url',    null,
    'hosted_checkout', v_provider.hosted_checkout,
    'idempotency_key', v_paiement.idempotency_key,
    'expires_at',      v_paiement.expires_at,
    'plan_name',       v_plan.name,
    'reused',          false
  );
end;
$function$
;
