-- =====================================================================
-- Le responsable distribue les gestes, par blocs (ADR-027)
--
-- Le role dit qui decide ; les blocs disent qui fait quoi. Les policies
-- d'ecriture de six tables, et les deux fonctions qui testaient le
-- gestionnaire elles-memes, passent de `has_org_role(farm_operator)` a
-- `has_duty`. Ce qui reste au responsable garde `has_org_role`.
-- =====================================================================

create type public.member_duty as enum (
  'collection',  -- collecte et cheptel
  'inventory',   -- aliment et stocks
  'sales',       -- ventes et encaissements
  'expenses'     -- depenses
);

comment on type public.member_duty is
  'Blocs de gestes attribues par le responsable (ADR-027).';

alter table public.organization_members
  add column duties public.member_duty[] not null default '{}';

alter table public.invitations
  add column duties public.member_duty[] not null default '{}';

comment on column public.organization_members.duties is
  'Blocs de gestes du membre. Seul un responsable de l organisation les change.';


-- ---------------------------------------------------------------------
-- Personne ne perd rien
--
-- Un gestionnaire faisait les quatre : il les garde. Un responsable ne
-- saisissait rien : il n'en recoit aucun.
-- ---------------------------------------------------------------------
update public.organization_members
   set duties = enum_range(null::public.member_duty)
 where role = 'farm_operator';

update public.invitations
   set duties = enum_range(null::public.member_duty)
 where role = 'farm_operator';


-- ---------------------------------------------------------------------
-- Le test des policies
-- ---------------------------------------------------------------------
create or replace function app.has_duty(
  p_organization_id uuid,
  p_duty public.member_duty
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $fn$
  select exists (
    select 1
    from public.organization_members om
    where om.organization_id = p_organization_id
      and om.user_id = (select auth.uid())
      and om.status = 'active'
      and p_duty = any (om.duties)
  );
$fn$;

comment on function app.has_duty(uuid, public.member_duty) is
  'Vrai si l''utilisateur courant est membre actif et porte ce bloc (ADR-027).';

-- Citee dans des policies : elle s'evalue avec les droits de l'appelant,
-- comme `has_org_role` (durcissement du 1er septembre).
revoke all on function app.has_duty(uuid, public.member_duty) from public, anon;
grant execute on function app.has_duty(uuid, public.member_duty) to authenticated;


-- ---------------------------------------------------------------------
-- Seul un responsable change les blocs
--
-- La policy `organization_members_update` s'ouvre au responsable et a
-- l'equipe plateforme. Les blocs sont une affaire d'exploitation :
-- l'equipe Wousson n'y touche pas (ADR-026). Un gestionnaire n'a deja
-- aucune ecriture sur cette table.
-- ---------------------------------------------------------------------
create or replace function app.guard_member_duties()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_actor uuid := (select auth.uid());
begin
  if new.duties is distinct from old.duties
     and v_actor is not null
     and not app.has_org_role(
       new.organization_id, array['farm_manager']::public.org_role[]
     ) then
    raise exception 'seul un responsable attribue les blocs de gestes'
      using errcode = '42501';
  end if;

  return new;
end;
$fn$;

revoke all on function app.guard_member_duties()
  from public, anon, authenticated;

create trigger organization_members_guard_duties
  before update on public.organization_members
  for each row execute function app.guard_member_duties();


-- ---------------------------------------------------------------------
-- Les policies d'ecriture : du role au bloc
-- ---------------------------------------------------------------------

-- Collecte et cheptel
drop policy egg_collections_insert on public.egg_collections;
create policy egg_collections_insert on public.egg_collections
  for insert to authenticated
  with check (
    app.has_farm_access(farm_id)
    and app.has_duty(organization_id, 'collection')
  );

drop policy egg_collections_update on public.egg_collections;
create policy egg_collections_update on public.egg_collections
  for update to authenticated
  using (
    app.has_farm_access(farm_id)
    and app.has_duty(organization_id, 'collection')
  )
  with check (
    app.has_farm_access(farm_id)
    and app.has_duty(organization_id, 'collection')
  );

-- La mortalite au seul bloc ; les autres mouvements au responsable par
-- son role, ou au bloc. La mise en ponte passe par sa fonction.
drop policy livestock_events_insert on public.livestock_events;
create policy livestock_events_insert on public.livestock_events
  for insert to authenticated
  with check (
    app.has_farm_access(farm_id)
    and event_type <> all (
      array['laying_start_out', 'laying_start_in']::public.flock_event_type[]
    )
    and (
      (app.has_org_role(organization_id, array['farm_manager']::public.org_role[])
       and event_type <> 'mortality')
      or app.has_duty(organization_id, 'collection')
    )
  );

-- Aliment et stocks
drop policy inventory_items_insert on public.inventory_items;
create policy inventory_items_insert on public.inventory_items
  for insert to authenticated
  with check (
    app.has_farm_access(farm_id)
    and app.has_duty(organization_id, 'inventory')
  );

drop policy inventory_items_update on public.inventory_items;
create policy inventory_items_update on public.inventory_items
  for update to authenticated
  using (
    app.has_farm_access(farm_id)
    and app.has_duty(organization_id, 'inventory')
  )
  with check (
    app.has_farm_access(farm_id)
    and app.has_duty(organization_id, 'inventory')
  );

drop policy inventory_movements_insert on public.inventory_movements;
create policy inventory_movements_insert on public.inventory_movements
  for insert to authenticated
  with check (
    created_by = (select auth.uid())
    and app.has_farm_access(farm_id)
    and app.has_duty(organization_id, 'inventory')
  );

-- Ventes et encaissements
drop policy sales_insert on public.sales;
create policy sales_insert on public.sales
  for insert to authenticated
  with check (
    app.has_farm_access(farm_id)
    and app.has_duty(organization_id, 'sales')
  );

drop policy sales_update on public.sales;
create policy sales_update on public.sales
  for update to authenticated
  using (
    status <> 'reversed'
    and app.has_farm_access(farm_id)
    and app.has_duty(organization_id, 'sales')
  )
  with check (
    app.has_farm_access(farm_id)
    and app.has_duty(organization_id, 'sales')
  );

drop policy payments_insert on public.payments;
create policy payments_insert on public.payments
  for insert to authenticated
  with check (
    app.has_duty(organization_id, 'sales')
    and exists (
      select 1 from public.sales s
      where s.id = payments.sale_id and app.has_farm_access(s.farm_id)
    )
  );

drop policy payments_update on public.payments;
create policy payments_update on public.payments
  for update to authenticated
  using (
    status <> 'reversed'
    and app.has_duty(organization_id, 'sales')
    and exists (
      select 1 from public.sales s
      where s.id = payments.sale_id and app.has_farm_access(s.farm_id)
    )
  )
  with check (
    app.has_duty(organization_id, 'sales')
    and exists (
      select 1 from public.sales s
      where s.id = payments.sale_id and app.has_farm_access(s.farm_id)
    )
  );

-- Depenses
drop policy expenses_insert on public.expenses;
create policy expenses_insert on public.expenses
  for insert to authenticated
  with check (
    app.has_farm_access(farm_id)
    and app.has_duty(organization_id, 'expenses')
  );

drop policy expenses_update on public.expenses;
create policy expenses_update on public.expenses
  for update to authenticated
  using (
    status <> 'reversed'
    and app.has_farm_access(farm_id)
    and app.has_duty(organization_id, 'expenses')
  )
  with check (
    app.has_farm_access(farm_id)
    and app.has_duty(organization_id, 'expenses')
  );


-- ---------------------------------------------------------------------
-- Les deux fonctions qui testaient le gestionnaire elles-memes
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.record_laying_start(p_farm_id uuid, p_quantity integer, p_occurred_on date, p_operation_id uuid, p_notes text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_user     uuid := (select auth.uid());
  v_org      uuid;
  v_group    uuid := gen_random_uuid();
  v_present  integer;
  v_existing public.livestock_events%rowtype;
begin
  if v_user is null then
    raise exception 'authentification requise'
      using errcode = '42501';
  end if;

  if p_quantity is null or p_quantity <= 0 then
    raise exception 'la quantité mise en ponte doit être positive'
      using errcode = '22023';
  end if;

  select om.organization_id
    into v_org
  from public.organization_members om
  where om.user_id = v_user
    and om.status = 'active'
  order by om.created_at
  limit 1;

  -- LE GESTIONNAIRE SEUL. Le responsable garde arrivage, reforme et
  -- transfert ; la mise en ponte est un constat de terrain, comme la
  -- mortalite (ADR-020, ADR-021).
  -- Le bloc Collecte et cheptel, quel que soit le role (ADR-027).
  if v_org is null or not app.has_duty(v_org, 'collection') then
    raise exception 'ce geste n’appartient pas à votre rôle'
      using errcode = '42501';
  end if;

  if not (p_farm_id = any (app.current_user_farm_ids())) then
    raise exception 'ferme hors de votre périmètre'
      using errcode = '42501';
  end if;

  -- IDEMPOTENCE (question 2 des neuf). Un double appui n'envoie pas 460
  -- poules deux fois.
  select * into v_existing
  from public.livestock_events e
  where e.organization_id = v_org
    and e.operation_id = p_operation_id
  limit 1;

  if found then
    return jsonb_build_object(
      'group_id', v_existing.transfer_group_id,
      'created', false
    );
  end if;

  -- ON NE MET PAS EN PONTE DES POUSSINS QUI N'Y SONT PAS -- NI CE JOUR-LA,
  -- NI APRES.
  --
  -- La saisie remonte sans limite vers le passe (ADR-015), donc une mise
  -- en ponte peut etre datee d'avant des mortalites deja enregistrees.
  -- Controler le seul effectif du jour du geste laisserait l'effectif
  -- poussins passer sous zero quelques jours plus tard, et cette valeur
  -- negative se propagerait a tous les taux qui en dependent.
  --
  -- On prend donc le MINIMUM de l'effectif poussins a partir de cette
  -- date : les seules dates ou il peut baisser sont celles qui portent
  -- deja un evenement.
  select min(public.farm_population_at(p_farm_id, d.jour, 'chick'))
    into v_present
  from (
    select p_occurred_on as jour
    union
    select distinct e.occurred_on
      from public.livestock_events e
     where e.farm_id = p_farm_id
       and e.category = 'chick'
       and e.occurred_on >= p_occurred_on
  ) d;

  if coalesce(v_present, 0) < p_quantity then
    raise exception 'la ferme ne compte que % poussins disponibles à partir du %',
      coalesce(v_present, 0), to_char(p_occurred_on, 'DD/MM/YYYY')
      using errcode = '22023';
  end if;

  insert into public.livestock_events
    (organization_id, farm_id, category, event_type, quantity, occurred_on,
     transfer_group_id, notes, operation_id, created_by)
  values
    (v_org, p_farm_id, 'chick', 'laying_start_out', p_quantity, p_occurred_on,
     v_group, p_notes, p_operation_id, v_user),
    (v_org, p_farm_id, 'layer', 'laying_start_in', p_quantity, p_occurred_on,
     v_group, p_notes, gen_random_uuid(), v_user);

  return jsonb_build_object('group_id', v_group, 'created', true);
end;
$function$;

CREATE OR REPLACE FUNCTION public.record_farm_transfer(p_from_farm uuid, p_to_farm uuid, p_quantity integer, p_occurred_on date, p_operation_id uuid, p_notes text DEFAULT NULL::text, p_category livestock_category DEFAULT 'layer'::livestock_category)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_user  uuid := (select auth.uid());
  v_org   uuid;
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

  select om.organization_id
    into v_org
  from public.organization_members om
  where om.user_id = v_user
    and om.status = 'active'
  order by om.created_at
  limit 1;

  -- Le responsable par son role, les autres par le bloc Collecte
  -- (ADR-027).
  if v_org is null
     or not (app.has_org_role(v_org, array['farm_manager']::public.org_role[])
             or app.has_duty(v_org, 'collection')) then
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
  -- creer un second.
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

  -- ON N'ENVOIE PAS PLUS DE POULES QU'IL N'Y EN A, DANS CETTE CATEGORIE.
  select coalesce(p.current_count, 0)
    into v_present
  from public.farm_populations p
  where p.farm_id = p_from_farm
    and p.category = p_category;

  if coalesce(v_present, 0) < p_quantity then
    raise exception 'la ferme d’origine ne compte que % bêtes de cette catégorie',
      coalesce(v_present, 0)
      using errcode = '22023';
  end if;

  -- LES DEUX COTES, DANS LA MEME INSTRUCTION. Une seule reussit ou
  -- aucune : c'est ce qui rend un envoi sans reception impossible.
  insert into public.livestock_events
    (organization_id, farm_id, category, event_type, quantity, occurred_on,
     transfer_group_id, counterpart_farm_id, notes, operation_id, created_by)
  values
    (v_org, p_from_farm, p_category, 'transfer_out', p_quantity, p_occurred_on,
     v_group, p_to_farm, p_notes, p_operation_id, v_user),
    (v_org, p_to_farm, p_category, 'transfer_in', p_quantity, p_occurred_on,
     v_group, p_from_farm, p_notes, gen_random_uuid(), v_user);

  return jsonb_build_object('transfer_group_id', v_group, 'created', true);
end;
$function$;


-- ---------------------------------------------------------------------
-- L'invitation porte les blocs, l'acceptation les pose
--
-- `create_invitation` gagne un parametre : l'ancienne signature part,
-- sans quoi deux fonctions coexisteraient. Un appel qui ne le passe pas
-- obtient le comportement d'avant.
-- ---------------------------------------------------------------------
drop function public.create_invitation(text, public.org_role, uuid, interval, uuid);

CREATE OR REPLACE FUNCTION public.create_invitation(p_email text, p_role org_role, p_farm_id uuid DEFAULT NULL::uuid, p_valid_for interval DEFAULT '7 days'::interval, p_organization_id uuid DEFAULT NULL::uuid, p_duties member_duty[] DEFAULT NULL::member_duty[])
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
  -- Sans precision, un gestionnaire recoit les quatre blocs et un
  -- responsable aucun : exactement ce que faisait chaque role avant
  -- l'ADR-027.
  v_duties public.member_duty[] := coalesce(
    p_duties,
    case when p_role = 'farm_operator'
      then enum_range(null::public.member_duty)
      else array[]::public.member_duty[]
    end
  );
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
    created_by, duties
  ) values (
    v_organization_id, v_email, p_role, p_farm_id,
    encode(extensions.digest(v_token, 'sha256'), 'hex'),
    now() + p_valid_for,
    v_user_id, v_duties
  )
  returning id into v_invitation_id;

  return jsonb_build_object(
    'invitation_id', v_invitation_id,
    'organization_id', v_organization_id,
    'email', v_email,
    'role', p_role,
    'duties', to_jsonb(v_duties),
    'expires_at', now() + p_valid_for,
    'token', v_token
  );
end;
$function$;

revoke all on function public.create_invitation(text, public.org_role, uuid, interval, uuid, public.member_duty[])
  from public, anon;
grant execute on function public.create_invitation(text, public.org_role, uuid, interval, uuid, public.member_duty[])
  to authenticated;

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
    organization_id, user_id, role, status, joined_at, created_by, duties
  ) values (
    v_invitation.organization_id, v_user_id, v_invitation.role,
    'active', now(), v_invitation.created_by, v_invitation.duties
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
    'duties', to_jsonb(v_invitation.duties),
    'farm_id', v_invitation.farm_id
  );
end;
$function$;


-- ---------------------------------------------------------------------
-- Le journal et le contexte
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION app.record_audit()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_actor        uuid := (select auth.uid());
  v_actor_role   public.org_role;
  v_organization uuid;
  v_farm         uuid;
  v_entity       uuid;
  v_action       public.audit_action;
  v_before       jsonb;
  v_after        jsonb;
  v_headers      jsonb;
  v_ip           inet;
begin
  v_before := case when tg_op in ('UPDATE', 'DELETE') then to_jsonb(old) end;
  v_after  := case when tg_op in ('INSERT', 'UPDATE') then to_jsonb(new) end;

  -- L'empreinte d'un jeton d'invitation n'a rien a faire dans un journal
  -- que les responsables peuvent lire.
  v_before := v_before - 'token_hash';
  v_after  := v_after  - 'token_hash';

  v_entity := coalesce(
    (v_after ->> 'id')::uuid,
    (v_before ->> 'id')::uuid
  );

  if tg_table_name = 'organizations' then
    v_organization := v_entity;
  else
    v_organization := coalesce(
      (v_after ->> 'organization_id')::uuid,
      (v_before ->> 'organization_id')::uuid
    );
  end if;

  if tg_table_name = 'farms' then
    v_farm := v_entity;
  else
    v_farm := coalesce(
      (v_after ->> 'farm_id')::uuid,
      (v_before ->> 'farm_id')::uuid
    );
  end if;

  v_action := (
    case tg_op
      when 'INSERT' then 'insert'
      when 'DELETE' then 'delete'
      else 'update'
    end
  )::public.audit_action;

  -- Un changement de role ou de statut se distingue d'une mise a jour
  -- ordinaire : ce sont les deux seules operations qui modifient ce qu'un
  -- compte peut faire, et ce sont celles qu'on recherche apres coup.
  if tg_op = 'UPDATE' and tg_table_name = 'organization_members' then
    if (v_before ->> 'role') is distinct from (v_after ->> 'role')
       or (v_before -> 'duties') is distinct from (v_after -> 'duties') then
      v_action := 'permission_change';
    elsif (v_before ->> 'status') is distinct from (v_after ->> 'status') then
      v_action := 'status_change';
    end if;
  end if;

  -- Role de l'acteur DANS l'organisation concernee. Nul pour l'equipe
  -- plateforme, qui n'y appartient pas : c'est `is_platform_actor` qui la
  -- designe.
  if v_actor is not null and v_organization is not null then
    select om.role into v_actor_role
    from public.organization_members om
    where om.user_id = v_actor
      and om.organization_id = v_organization;
  end if;

  v_headers := nullif(current_setting('request.headers', true), '')::jsonb;

  begin
    v_ip := nullif(
      btrim(split_part(coalesce(v_headers ->> 'x-forwarded-for', ''), ',', 1)),
      ''
    )::inet;
  exception when others then
    v_ip := null;
  end;

  insert into public.audit_log (
    actor_user_id, actor_role, is_platform_actor,
    organization_id, farm_id,
    action, entity_type, entity_id,
    before_data, after_data,
    ip_address, user_agent
  ) values (
    v_actor,
    v_actor_role,
    app.is_platform_admin(),
    v_organization, v_farm,
    v_action, tg_table_name, v_entity,
    v_before, v_after,
    v_ip, v_headers ->> 'user-agent'
  );

  return null;
end;
$function$;

CREATE OR REPLACE FUNCTION public.current_user_context()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_user_id uuid := (select auth.uid());
  v_membership record;
  v_org_name text;
  v_org_currency text;
  v_due_days integer;
  v_farm_ids uuid[] := array[]::uuid[];
begin
  if v_user_id is null then
    return jsonb_build_object('authenticated', false);
  end if;

  select om.organization_id, om.role, om.status, om.created_at, om.duties
  into v_membership
  from public.organization_members om
  where om.user_id = v_user_id and om.status = 'active'
  order by om.created_at
  limit 1;

  if v_membership.organization_id is not null then
    select o.name, o.default_currency, o.receivable_due_days
    into v_org_name, v_org_currency, v_due_days
    from public.organizations o
    where o.id = v_membership.organization_id;

    v_farm_ids := app.current_user_farm_ids();
  end if;

  return jsonb_build_object(
    'authenticated', true,
    'user_id', v_user_id,
    'email', (select p.email from public.profiles p where p.id = v_user_id),
    'full_name', (select p.full_name from public.profiles p where p.id = v_user_id),
    'is_platform_admin', app.is_platform_admin(),
    'organization_id', v_membership.organization_id,
    'organization_name', v_org_name,
    'organization_currency', v_org_currency,
    'receivable_due_days', v_due_days,
    'role', v_membership.role,
    'duties', to_jsonb(coalesce(v_membership.duties, array[]::public.member_duty[])),
    'status', v_membership.status,
    'member_since', v_membership.created_at,
    'farm_ids', to_jsonb(coalesce(v_farm_ids, array[]::uuid[]))
  );
end;
$function$;


-- ---------------------------------------------------------------------
-- Le geste : attribuer les blocs d'un membre
--
-- Une fonction plutot qu'un `update` direct : un refus se dit en clair,
-- et un membre d'une autre organisation n'est pas « aucune ligne
-- touchee » mais une erreur. Le responsable s'attribue les siens de la
-- meme facon.
-- ---------------------------------------------------------------------
create or replace function public.set_member_duties(
  p_user_id uuid,
  p_duties public.member_duty[]
)
returns public.member_duty[]
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_actor uuid := (select auth.uid());
  v_org   uuid;
  v_id    uuid;
  v_duties public.member_duty[];
begin
  if v_actor is null then
    raise exception 'authentification requise' using errcode = '42501';
  end if;

  if p_duties is null then
    raise exception 'précisez les blocs de gestes' using errcode = '22023';
  end if;

  select om.organization_id into v_org
  from public.organization_members om
  where om.user_id = v_actor
    and om.status = 'active'
    and om.role = 'farm_manager'
  order by om.created_at
  limit 1;

  if v_org is null then
    raise exception 'réservé au responsable de l’organisation'
      using errcode = '42501';
  end if;

  select om.id into v_id
  from public.organization_members om
  where om.organization_id = v_org
    and om.user_id = p_user_id;

  if v_id is null then
    raise exception 'ce compte n’est pas membre de votre organisation'
      using errcode = '42501';
  end if;

  -- Sans doublon, dans l'ordre du type : deux listes egales s'ecrivent
  -- pareil, et le journal ne note pas un changement qui n'en est pas un.
  select coalesce(array_agg(d order by d), array[]::public.member_duty[])
    into v_duties
  from (select distinct unnest(p_duties) as d) x;

  update public.organization_members
     set duties = v_duties
   where id = v_id
     and duties is distinct from v_duties;

  return v_duties;
end;
$fn$;

comment on function public.set_member_duties(uuid, public.member_duty[]) is
  'Le responsable attribue les blocs de gestes d un membre de son '
  'organisation, lui compris (ADR-027).';

revoke all on function public.set_member_duties(uuid, public.member_duty[])
  from public, anon;
grant execute on function public.set_member_duties(uuid, public.member_duty[])
  to authenticated;
