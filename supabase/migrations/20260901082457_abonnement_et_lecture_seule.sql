-- =====================================================================
-- L'abonnement decide de l'ecriture, jamais de la lecture
--
-- `app.organization_has_active_subscription` existait depuis la migration
-- billing, commentee, prete -- et appelee NULLE PART. Un abonnement echu
-- ne bloquait donc rien : le produit se vendait sans qu'aucun mecanisme
-- ne relie le paiement a l'acces.
--
-- LECTURE SEULE, ET NON ACCES COUPE. Une ferme impayee garde son cahier
-- de comptes sous les yeux : elle voit ce qu'elle a, elle ne peut plus
-- rien ajouter. Couper la lecture reviendrait a retenir des donnees qui
-- appartiennent au client, et se retourne contre le produit bien plus
-- vite que ca ne fait payer.
--
-- L'ABSENCE D'ABONNEMENT N'EST PAS UN IMPAYE, et c'est ce qui evite la
-- catastrophe. Il y a aujourd'hui zero plan et zero abonnement en base :
-- gater sur « possede un abonnement actif » aurait fige instantanement la
-- seule organisation existante. On ne bloque donc que ce qui a ete vendu
-- puis n'a pas ete paye.
--
-- POURQUOI UN DECLENCHEUR ET NON DOUZE POLICIES. L'etat d'abonnement
-- n'est pas une question de QUI -- c'est ce que RLS exprime -- mais de
-- savoir si le compte est a jour : une condition transversale, orthogonale
-- au role. L'ecrire dans chaque policy d'ecriture des sept tables
-- d'exploitation la dupliquerait sept fois. Et RLS refuse sans un mot :
-- l'utilisateur lirait un « 42501 » sans savoir que son abonnement est en
-- cause. Un declencheur, lui, peut le dire.
-- =====================================================================

create or replace function app.organization_write_locked(p_organization_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $fn$
  select exists (
    select 1
    from public.subscriptions s
    where s.organization_id = p_organization_id
      and (
        s.status in ('past_due', 'cancelled', 'expired')
        or (
          s.status in ('trialing', 'active')
          and s.current_period_end is not null
          and s.current_period_end <= now()
        )
      )
  );
$fn$;

comment on function app.organization_write_locked(uuid) is
  'Vrai si l organisation a un abonnement echu ou impaye. Faux quand elle n en a aucun : on ne coupe pas ce qui n a jamais ete vendu.';

revoke all on function app.organization_write_locked(uuid) from public, anon;


create or replace function app.require_active_subscription()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_org uuid := coalesce(new.organization_id, old.organization_id);
begin
  -- PAS DE CONTOURNEMENT POUR LA PLATEFORME, et ce n'est pas un oubli.
  -- L'ADR-004 lui refuse tout acces RLS aux donnees d'exploitation : une
  -- derogation ici serait du code mort, et surtout elle laisserait croire
  -- que l'equipe Wousson peut saisir chez un client. Elle ne le peut pas,
  -- abonnement a jour ou non.
  if app.organization_write_locked(v_org) then
    raise exception
      'abonnement echu : la saisie est suspendue, vos donnees restent consultables'
      using errcode = '42501';
  end if;

  return new;
end;
$fn$;

comment on function app.require_active_subscription() is
  'Refuse l ecriture quand l abonnement de l organisation est echu. La lecture n est jamais touchee.';


-- ---------------------------------------------------------------------
-- Les sept tables d'exploitation, et elles seules
--
-- CE QUI N'EST PAS ICI EST DELIBERE. `profiles` reste modifiable : on
-- corrige son nom meme impaye. `organization_members` et `invitations`
-- aussi -- un responsable doit pouvoir retirer quelqu'un pendant une
-- suspension, et l'en empecher serait une prise d'otage de plus.
-- `attachments` suit ses parents, deja bloques.
-- ---------------------------------------------------------------------
create trigger egg_collections_subscription
  before insert or update on public.egg_collections
  for each row execute function app.require_active_subscription();

create trigger livestock_events_subscription
  before insert or update on public.livestock_events
  for each row execute function app.require_active_subscription();

create trigger inventory_items_subscription
  before insert or update on public.inventory_items
  for each row execute function app.require_active_subscription();

create trigger inventory_movements_subscription
  before insert or update on public.inventory_movements
  for each row execute function app.require_active_subscription();

create trigger expenses_subscription
  before insert or update on public.expenses
  for each row execute function app.require_active_subscription();

create trigger sales_subscription
  before insert or update on public.sales
  for each row execute function app.require_active_subscription();

create trigger payments_subscription
  before insert or update on public.payments
  for each row execute function app.require_active_subscription();


-- =====================================================================
-- Les moyens de paiement deviennent une liste, non une enumeration
--
-- `payment_provider` etait un type enumere : stripe, mobile_money,
-- manual. Ajouter Orange Money y demande un `alter type ... add value`,
-- et PostgreSQL interdit d'EMPLOYER une valeur ajoutee dans la meme
-- transaction que son ajout. Or la suite de tests applique les migrations
-- puis teste, le tout dans une seule transaction annulee : la nouvelle
-- valeur serait donc intestable le jour ou on l'ajoute.
--
-- CE N'EST PAS UN DETAIL D'OUTILLAGE. Un moyen de paiement n'est pas une
-- categorie fermee comme un statut d'abonnement : Orange Money
-- aujourd'hui, MTN, Wave ou Moov demain, selon les pays. Une contrainte
-- de verification se modifie en une ligne, se teste dans la transaction
-- qui la pose, et se lit aussi bien.
--
-- LE COEUR METIER RESTE DECOUPLE (interdit de `CLAUDE.md`). Aucune de ces
-- valeurs n'apparait dans une regle : elles nomment d'ou vient l'argent,
-- elles ne decident de rien. `provider_subscription_id` reste un texte
-- libre, et c'est le webhook du fournisseur -- lui seul -- qui sait le
-- lire.
-- =====================================================================

alter table public.subscriptions
  alter column provider drop default,
  alter column provider type text using provider::text,
  alter column provider set default 'manual';

alter table public.subscription_events
  alter column provider type text using provider::text;

drop type public.payment_provider;


-- ---------------------------------------------------------------------
-- La liste, et ce que chaque valeur designe
--
--   orange_money   Orange Money Guinee, le rail dominant du marche
--   mtn_money      MTN MoMo, present dans plusieurs pays voisins
--   wave           Wave, repandu au Senegal et en Cote d'Ivoire
--   mobile_money   un operateur mobile non encore distingue ici
--   stripe         carte bancaire, pour un client hors zone
--   bank_transfer  virement, pour une exploitation qui en a l'habitude
--   manual         reglement recu de la main a la main, saisi par Wousson
--
-- `mobile_money` RESTE, et ce n'est pas un doublon d'Orange Money : il
-- sert le jour ou un reglement arrive d'un operateur qu'on n'a pas encore
-- distingue. Sans lui, il faudrait une migration pour encaisser.
-- ---------------------------------------------------------------------
alter table public.subscriptions
  add constraint subscriptions_provider_known
    check (provider in (
      'orange_money', 'mtn_money', 'wave', 'mobile_money',
      'stripe', 'bank_transfer', 'manual'
    ));

alter table public.subscription_events
  add constraint subscription_events_provider_known
    check (provider in (
      'orange_money', 'mtn_money', 'wave', 'mobile_money',
      'stripe', 'bank_transfer', 'manual'
    ));

comment on column public.subscriptions.provider is
  'D ou vient le reglement. Liste ouverte par contrainte de verification, non par type enumere : un moyen de paiement s ajoute par pays.';


-- ---------------------------------------------------------------------
-- Enregistrer un abonnement
--
-- `subscriptions` N'A AUCUNE POLICY D'ECRITURE, par conception : un
-- abonnement change parce qu'un paiement a eu lieu, jamais parce que
-- quelqu'un a touche un bouton. Tant qu'aucun encaissement automatique
-- n'existe, l'equipe Wousson doit pourtant pouvoir enregistrer un
-- reglement recu de la main a la main -- d'ou `provider = 'manual'`,
-- prevu des l'origine.
--
-- RESERVEE A LA PLATEFORME. Un client qui prolongerait son propre
-- abonnement n'aurait plus de raison de payer.
-- ---------------------------------------------------------------------
create or replace function public.set_subscription(
  p_organization_id uuid,
  p_plan_code       text,
  p_status          public.subscription_status,
  p_period_end      timestamptz,
  p_provider        text default 'manual',
  p_provider_ref    text default null
)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_plan     public.plans%rowtype;
  v_existant uuid;
  v_after    public.subscriptions%rowtype;
begin
  if not app.is_platform_admin() then
    raise exception 'reserve a l equipe Wousson'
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
$fn$;

comment on function public.set_subscription(uuid, text, public.subscription_status, timestamptz, text, text) is
  'Enregistre ou prolonge l abonnement d une organisation. Reserve a l equipe Wousson. Laisse une trace dans subscription_events.';

revoke all on function public.set_subscription(uuid, text, public.subscription_status, timestamptz, text, text) from public, anon;
grant execute on function public.set_subscription(uuid, text, public.subscription_status, timestamptz, text, text) to authenticated;


-- ---------------------------------------------------------------------
-- Le catalogue : une offre, mensuelle
--
-- UN SEUL PLAN, ET C'EST UN CHOIX. Une grille a trois colonnes se
-- construit quand on sait ce qui differencie les clients ; aujourd'hui on
-- ne le sait pas. Ajouter une ligne ici fera apparaitre la colonne sur le
-- site sans qu'aucune page ne change.
--
-- PRIX EN GNF, la monnaie dans laquelle le client compte deja ses
-- alveoles. Un tarif en euros lui demanderait une conversion mentale a
-- chaque fois qu'il se demande si l'outil vaut son cout.
--
-- AUCUNE LIMITE POSEE. `max_farms`, `max_users` et `history_months`
-- restent nuls -- « sans limite ». Brider une premiere offre avant de
-- savoir comment les fermes s'en servent produit des refus que personne
-- ne saura justifier.
-- ---------------------------------------------------------------------
insert into public.plans
  (code, name, description, price_amount, currency, billing_interval,
   trial_days, sort_order)
values (
  'standard',
  'Wousson',
  'Toutes les fonctionnalites, sans limite de fermes ni d utilisateurs.',
  150000,
  'GNF',
  'month',
  -- Quatorze jours : le temps de saisir deux semaines de collectes et de
  -- voir un premier taux de ponte. En dessous, on juge un formulaire ; le
  -- produit ne se juge qu'une fois qu'il a de la donnee dedans.
  14,
  1
)
on conflict (code) do update
  set name = excluded.name,
      description = excluded.description,
      price_amount = excluded.price_amount,
      currency = excluded.currency,
      billing_interval = excluded.billing_interval,
      trial_days = excluded.trial_days;

-- ---------------------------------------------------------------------
-- Le client encaisse aussi ses propres ventes
--
-- `payment_method` sur `payments` decrit comment le CLIENT DE LA FERME a
-- regle son alveole : especes, mobile money, virement. C'est une autre
-- question que celle du fournisseur d'abonnement, et elle merite les
-- memes distinctions -- « mobile money » ne dit pas lequel, et un
-- exploitant qui rapproche ses comptes veut savoir si l'argent est chez
-- Orange ou chez MTN.
-- ---------------------------------------------------------------------
alter table public.payments
  alter column method type text using method::text;

drop type public.payment_method;

alter table public.payments
  add constraint payments_method_known
    check (method in (
      'cash', 'orange_money', 'mtn_money', 'wave', 'mobile_money',
      'bank_transfer', 'other'
    ));

comment on column public.payments.method is
  'Comment le client de la ferme a regle. Liste ouverte par contrainte : un operateur s ajoute sans migration de type.';
