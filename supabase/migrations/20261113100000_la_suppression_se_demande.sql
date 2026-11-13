-- =====================================================================
-- La suppression se demande (ADR-026)
--
-- LE RESPONSABLE DEMANDE, L'EQUIPE EXECUTE APRES TRENTE JOURS. Jusque-la
-- `delete_organization` n'exigeait que le nom : l'equipe pouvait effacer
-- une organisation que personne n'avait demande d'effacer.
--
-- LA DEMANDE NE PASSE PAS PAR LE CLIENT. Elle exige le mot de passe, que
-- seule la fonction `request-organization-deletion` peut verifier : la
-- fonction SQL n'est donc ouverte qu'a `service_role`. Un appel direct
-- avec une session volee ne pose aucune demande.
--
-- L'ANNULATION, ELLE, EST OUVERTE AU RESPONSABLE : annuler ne detruit rien.
-- =====================================================================

alter table public.organizations
  add column deletion_requested_at timestamptz,
  add column deletion_requested_by uuid references auth.users (id) on delete set null;

comment on column public.organizations.deletion_requested_at is
  'Instant ou le responsable a demande la suppression. Null : aucune demande en cours (ADR-026).';


create or replace function app.deletion_delay()
returns interval
language sql
immutable
set search_path = ''
as $fn$
  select interval '30 days';
$fn$;

revoke all on function app.deletion_delay() from public, anon, authenticated;


-- `organizations_update` ouvre la table a l'equipe plateforme. Sans ce
-- garde, elle poserait la date elle-meme, trente et un jours en arriere.
create or replace function app.guard_deletion_request()
returns trigger
language plpgsql
set search_path = ''
as $fn$
begin
  if (new.deletion_requested_at is distinct from old.deletion_requested_at
      or new.deletion_requested_by is distinct from old.deletion_requested_by)
     and coalesce(current_setting('wousson.deletion_request', true), '') <> 'on'
  then
    raise exception 'la demande de suppression ne se pose ni ne se retire à la main'
      using errcode = '42501';
  end if;
  return new;
end;
$fn$;

revoke all on function app.guard_deletion_request() from public, anon, authenticated;

create trigger organizations_guard_deletion_request
  before update on public.organizations
  for each row execute function app.guard_deletion_request();

-- Une organisation ne nait pas deja condamnee.
alter table public.organizations
  add constraint organizations_deletion_request_dated
  check (deletion_requested_by is null or deletion_requested_at is not null);


create or replace function app.organization_has_activity(p_org uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $fn$
  select exists (select 1 from public.egg_collections x where x.organization_id = p_org)
      or exists (select 1 from public.livestock_events x where x.organization_id = p_org)
      or exists (select 1 from public.inventory_movements x where x.organization_id = p_org)
      or exists (select 1 from public.sales x where x.organization_id = p_org)
      or exists (select 1 from public.expenses x where x.organization_id = p_org)
      or exists (select 1 from public.payments x where x.organization_id = p_org)
      or exists (select 1 from public.subscription_payments x where x.organization_id = p_org)
      or exists (select 1 from public.period_closures x where x.organization_id = p_org);
$fn$;

revoke all on function app.organization_has_activity(uuid) from public, anon, authenticated;


create or replace function app.deletion_status(p_org public.organizations)
returns jsonb
language sql
stable
set search_path = ''
as $fn$
  select jsonb_build_object(
    'requested_at', p_org.deletion_requested_at,
    'effective_at', p_org.deletion_requested_at + app.deletion_delay(),
    'delay_days', extract(day from app.deletion_delay())::integer
  );
$fn$;

revoke all on function app.deletion_status(public.organizations) from public, anon, authenticated;


-- `p_user_id` vient du jeton que la fonction Edge a verifie, jamais du
-- corps de la requete.
create or replace function public.request_organization_deletion(p_user_id uuid)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_org uuid;
  v_row public.organizations%rowtype;
begin
  select om.organization_id
    into v_org
  from public.organization_members om
  where om.user_id = p_user_id
    and om.status = 'active'
    and om.role = 'farm_manager'
  order by om.created_at
  limit 1;

  if v_org is null then
    raise exception 'réservé au responsable de l’organisation'
      using errcode = '42501';
  end if;

  select * into v_row
  from public.organizations o
  where o.id = v_org
  for update;

  -- Une seconde demande ne repousse pas l'echeance de la premiere.
  if v_row.deletion_requested_at is null then
    perform set_config('wousson.deletion_request', 'on', true);
    update public.organizations o
       set deletion_requested_at = now(),
           deletion_requested_by = p_user_id
     where o.id = v_org
    returning * into v_row;
    perform set_config('wousson.deletion_request', 'off', true);
  end if;

  return app.deletion_status(v_row);
end;
$fn$;

comment on function public.request_organization_deletion(uuid) is
  'Pose la demande de suppression de l''organisation du responsable. Reservee a service_role : le mot de passe est verifie par la fonction Edge (ADR-026).';

revoke all on function public.request_organization_deletion(uuid)
  from public, anon, authenticated;
grant execute on function public.request_organization_deletion(uuid)
  to service_role;


create or replace function public.cancel_organization_deletion()
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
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

  select * into v_row
  from public.organizations o
  where o.id = v_org
  for update;

  if v_row.deletion_requested_at is not null then
    perform set_config('wousson.deletion_request', 'on', true);
    update public.organizations o
       set deletion_requested_at = null,
           deletion_requested_by = null
     where o.id = v_org
    returning * into v_row;
    perform set_config('wousson.deletion_request', 'off', true);
  end if;

  return app.deletion_status(v_row);
end;
$fn$;

comment on function public.cancel_organization_deletion() is
  'Retire la demande de suppression. Reservee au responsable ; sans demande en cours, ne change rien (ADR-026).';

revoke all on function public.cancel_organization_deletion() from public, anon;
grant execute on function public.cancel_organization_deletion() to authenticated;


-- Le bandeau de tous les membres. L'echeance est calculee ici : le client
-- n'a pas a connaitre le delai.
create or replace function public.organization_deletion_status()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_user uuid := (select auth.uid());
  v_row  public.organizations%rowtype;
begin
  if v_user is null then
    raise exception 'authentification requise'
      using errcode = '42501';
  end if;

  select o.* into v_row
  from public.organization_members om
  join public.organizations o on o.id = om.organization_id
  where om.user_id = v_user
    and om.status = 'active'
  order by om.created_at
  limit 1;

  if not found then
    raise exception 'aucune organisation active'
      using errcode = '42501';
  end if;

  return app.deletion_status(v_row);
end;
$fn$;

revoke all on function public.organization_deletion_status() from public, anon;
grant execute on function public.organization_deletion_status() to authenticated;


-- ---------------------------------------------------------------------
-- public.delete_organization
--
-- Meme corps qu'avant, plus un refus : une organisation qui a saisi quoi
-- que ce soit ne s'efface qu'a la demande de son responsable, delai echu.
-- Une coquille vide (inscription abandonnee, doublon) s'efface sans.
--
-- UNE SUPPRESSION DEMANDEE EMPORTE LES COMPTES (ADR-039). Il ne reste
-- aucune saisie a leur attribuer. La coquille vide garde les siens :
-- personne n'a demande qu'ils disparaissent.
-- ---------------------------------------------------------------------
create or replace function public.delete_organization(
  p_organization_id uuid,
  p_confirm_name text
)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_org public.organizations%rowtype;
  v_farm record;
  v_farms integer := 0;
  v_members integer := 0;
  v_requested boolean;
  v_accounts uuid[];
  v_accounts_deleted integer := 0;
begin
  if not app.is_platform_admin() then
    raise exception 'réservé à l’équipe plateforme' using errcode = '42501';
  end if;

  select * into v_org
  from public.organizations
  where id = p_organization_id
  for update;

  if not found then
    raise exception 'organisation introuvable' using errcode = '22023';
  end if;

  if btrim(coalesce(p_confirm_name, '')) is distinct from btrim(v_org.name) then
    raise exception
      'le nom saisi ne correspond pas à l’organisation' using errcode = '22023';
  end if;

  if app.organization_has_activity(p_organization_id) then
    if v_org.deletion_requested_at is null then
      raise exception
        'le responsable de cette organisation n’a pas demandé sa suppression'
        using errcode = '22023';
    end if;

    if v_org.deletion_requested_at + app.deletion_delay() > now() then
      raise exception
        'le délai d’annulation court encore : suppression possible à partir du %',
        to_char(
          (v_org.deletion_requested_at + app.deletion_delay()) at time zone 'UTC',
          'DD/MM/YYYY'
        )
        using errcode = '22023';
    end if;
  end if;

  v_requested := v_org.deletion_requested_at is not null
    and v_org.deletion_requested_at + app.deletion_delay() <= now();

  select count(*) into v_farms
    from public.farms where organization_id = p_organization_id;

  select count(*), coalesce(array_agg(user_id), '{}')
    into v_members, v_accounts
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

  for v_farm in
    select id from public.farms where organization_id = p_organization_id
  loop
    perform app.purge_farm_contents(v_farm.id);
  end loop;

  delete from public.organizations where id = p_organization_id;

  if v_requested then
    delete from auth.users u
     where u.id = any (v_accounts)
       and not exists (
         select 1 from app.platform_admins pa where pa.user_id = u.id
       )
       and not exists (
         select 1 from public.organization_members om where om.user_id = u.id
       );
    get diagnostics v_accounts_deleted = row_count;
  end if;

  return jsonb_build_object(
    'organization_id', v_org.id,
    'organization_name', v_org.name,
    'farms_deleted', v_farms,
    'members_removed', v_members,
    'accounts_deleted', v_accounts_deleted
  );
end;
$fn$;
