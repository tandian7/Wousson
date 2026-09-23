-- =====================================================================
-- Le responsable peut aussi saisir (ADR-024)
--
-- Un eleveur qui s'inscrit seul devient responsable, et la collecte
-- appartient au gestionnaire. Sans ce drapeau, il ne pourrait pas
-- enregistrer un oeuf.
--
-- Un drapeau et non une liste de roles : il n'existe qu'un cumul
-- possible. Le drapeau n'agit qu'a travers `app.has_org_role`, et a
-- travers `app.current_member_roles` pour les fonctions qui veulent la
-- liste. Aucune fonction ne decide plus par role en lisant `om.role`.
-- =====================================================================

alter table public.organization_members
  add column also_operates boolean not null default false;

alter table public.organization_members
  add constraint organization_members_also_operates_manager_only
  check (not also_operates or role = 'farm_manager');

comment on column public.organization_members.also_operates is
  'Le responsable declare saisir lui-meme : il recoit aussi les droits du '
  'gestionnaire. N a de sens que pour farm_manager (ADR-024).';


-- ---------------------------------------------------------------------
-- Chacun declare pour soi
--
-- La policy `organization_members_update` laisse un responsable modifier
-- les lignes de son organisation ; ce declencheur borne ce qu'il peut y
-- changer : le drapeau ne se pose que sur sa propre ligne.
--
-- Un membre qui cesse d'etre responsable perd le drapeau dans le meme
-- geste. Sans cela, la contrainte refuserait la retrogradation.
-- ---------------------------------------------------------------------
create or replace function app.guard_also_operates()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_actor uuid := (select auth.uid());
begin
  if new.role is distinct from 'farm_manager' then
    new.also_operates := false;
    return new;
  end if;

  if new.also_operates is distinct from
       (case when tg_op = 'UPDATE' then old.also_operates else false end)
     and v_actor is not null
     and v_actor <> new.user_id then
    raise exception 'chacun déclare pour soi s’il saisit lui-même'
      using errcode = '42501';
  end if;

  return new;
end;
$fn$;

revoke all on function app.guard_also_operates()
  from public, anon, authenticated;

create trigger organization_members_guard_also_operates
  before insert or update on public.organization_members
  for each row execute function app.guard_also_operates();


-- ---------------------------------------------------------------------
-- Les roles effectifs
-- ---------------------------------------------------------------------
create or replace function app.has_org_role(
  p_organization_id uuid,
  p_roles public.org_role[]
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
      and (
        om.role = any (p_roles)
        or (om.also_operates and 'farm_operator' = any (p_roles))
      )
  );
$fn$;

comment on function app.has_org_role(uuid, public.org_role[]) is
  'Vrai si l''utilisateur courant est membre actif avec l''un des roles '
  'donnes. Un responsable qui saisit repond aussi a farm_operator (ADR-024).';


create or replace function app.current_member_roles(p_organization_id uuid)
returns public.org_role[]
language sql
stable
security definer
set search_path = ''
as $fn$
  select coalesce(
    (select case
              when om.also_operates
                then array[om.role, 'farm_operator']::public.org_role[]
              else array[om.role]
            end
       from public.organization_members om
      where om.organization_id = p_organization_id
        and om.user_id = (select auth.uid())
        and om.status = 'active'),
    array[]::public.org_role[]
  );
$fn$;

comment on function app.current_member_roles(uuid) is
  'Roles effectifs de l utilisateur courant, drapeau also_operates compris. '
  'Toute fonction qui decide par role passe par elle ou par has_org_role.';

-- Appelee depuis des fonctions security definer seulement : personne
-- d'autre n'a a l'executer (durcissement du 1er septembre).
revoke all on function app.current_member_roles(uuid)
  from public, anon, authenticated;


-- ---------------------------------------------------------------------
-- La mise en ponte lisait `om.role` elle-meme
-- ---------------------------------------------------------------------
create or replace function public.record_laying_start(
  p_farm_id      uuid,
  p_quantity     integer,
  p_occurred_on  date,
  p_operation_id uuid,
  p_notes        text default null
)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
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

  -- LE GESTIONNAIRE, ou le responsable qui declare saisir lui-meme
  -- (ADR-024). `has_org_role` porte les deux cas ; lire `om.role` ici
  -- ignorerait le second.
  if v_org is null
     or not app.has_org_role(v_org, array['farm_operator']::public.org_role[]) then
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
$fn$;


-- ---------------------------------------------------------------------
-- Le journal distingue le drapeau
-- ---------------------------------------------------------------------
create or replace function app.record_audit()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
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
  -- ordinaire : ce sont les operations qui modifient ce qu'un compte peut
  -- faire, et celles qu'on recherche apres coup. Declarer qu'on saisit
  -- soi-meme en est une (ADR-024).
  if tg_op = 'UPDATE' and tg_table_name = 'organization_members' then
    if (v_before ->> 'role') is distinct from (v_after ->> 'role')
       or (v_before ->> 'also_operates')
          is distinct from (v_after ->> 'also_operates') then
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
$fn$;


-- ---------------------------------------------------------------------
-- Le contexte dit si le responsable saisit
-- ---------------------------------------------------------------------
create or replace function public.current_user_context()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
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

  select om.organization_id, om.role, om.status, om.created_at,
         om.also_operates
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
    'also_operates', coalesce(v_membership.also_operates, false),
    'status', v_membership.status,
    'member_since', v_membership.created_at,
    'farm_ids', to_jsonb(coalesce(v_farm_ids, array[]::uuid[]))
  );
end;
$fn$;


-- ---------------------------------------------------------------------
-- Le geste : declarer qu'on saisit, ou cesser de le faire
--
-- Une fonction plutot qu'un `update` direct : le refus d'un gestionnaire
-- se dit en clair, au lieu d'un « aucune ligne touchee » que l'ecran ne
-- saurait pas expliquer.
-- ---------------------------------------------------------------------
create or replace function public.set_self_operates(p_enabled boolean)
returns boolean
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_user uuid := (select auth.uid());
  v_id   uuid;
begin
  if v_user is null then
    raise exception 'authentification requise' using errcode = '42501';
  end if;

  if p_enabled is null then
    raise exception 'précisez si vous saisissez vous-même'
      using errcode = '22023';
  end if;

  select om.id into v_id
  from public.organization_members om
  where om.user_id = v_user
    and om.status = 'active'
    and om.role = 'farm_manager'
  order by om.created_at
  limit 1;

  if v_id is null then
    raise exception 'réservé au responsable de l’organisation'
      using errcode = '42501';
  end if;

  update public.organization_members
     set also_operates = p_enabled
   where id = v_id
     and also_operates is distinct from p_enabled;

  return p_enabled;
end;
$fn$;

comment on function public.set_self_operates(boolean) is
  'Le responsable declare saisir lui-meme, ou cesse de le faire. Sur sa '
  'propre appartenance seulement (ADR-024).';

revoke all on function public.set_self_operates(boolean) from public, anon;
grant execute on function public.set_self_operates(boolean) to authenticated;
