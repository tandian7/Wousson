-- =====================================================================
-- L'inscription en libre-service (ADR-023)
--
-- Un visiteur cree son compte par `request-signup`, le confirme par
-- `confirm-signup`, puis cree ici son organisation, en essai de quatorze
-- jours. Aucune de ces etapes ne passe par l'equipe Wousson.
-- =====================================================================


-- ---------------------------------------------------------------------
-- Les conditions d'utilisation, et qui les a acceptees
--
-- Personne ne signe plus rien avec l'equipe Wousson : ce consentement est
-- le seul contrat qui existe entre elle et le client. Il se garde donc en
-- base, avec la version exacte du texte.
--
-- AUCUNE POLICY D'ECRITURE. Une acceptation s'ecrit par
-- `accept_legal_documents`, ou par `request-signup` avec la cle serveur ;
-- jamais par un `insert` qui pourrait antidater ou viser un autre compte.
-- ---------------------------------------------------------------------
create table public.legal_documents (
  code         text not null check (code in ('terms', 'privacy')),
  version      text not null check (length(btrim(version)) between 1 and 40),
  published_at timestamptz not null default now(),
  primary key (code, version)
);

comment on table public.legal_documents is
  'Versions publiees des CGU et de la politique de confidentialite. La plus '
  'recente de chaque document est celle a accepter (ADR-023).';

alter table public.legal_documents enable row level security;
alter table public.legal_documents force row level security;

-- Un texte publie est public : l'ecran d'inscription le lit sans compte.
-- Le droit de table s'ajoute a la policy : le durcissement du 26 aout ne
-- donne rien a `anon` par defaut, et c'est la seule table qu'il lit.
create policy legal_documents_select on public.legal_documents
  for select to anon, authenticated
  using (true);

grant select on public.legal_documents to anon;

create table public.legal_acceptances (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null references auth.users (id) on delete cascade,
  code        text not null,
  version     text not null,
  accepted_at timestamptz not null default now(),
  foreign key (code, version) references public.legal_documents (code, version),
  unique (user_id, code, version)
);

comment on table public.legal_acceptances is
  'Qui a accepte quelle version, et quand. Aucune policy d ecriture.';

alter table public.legal_acceptances enable row level security;
alter table public.legal_acceptances force row level security;

create policy legal_acceptances_select_own on public.legal_acceptances
  for select to authenticated
  using (user_id = (select auth.uid()));

-- Les versions du 23 septembre 2026, celles que le site public porte.
insert into public.legal_documents (code, version, published_at) values
  ('terms', '2026-09-23', '2026-09-23T00:00:00Z'),
  ('privacy', '2026-09-23', '2026-09-23T00:00:00Z');


-- La version en vigueur de chaque document.
create or replace function app.current_legal_versions()
returns table (code text, version text)
language sql
stable
security definer
set search_path = ''
as $fn$
  select distinct on (d.code) d.code, d.version
  from public.legal_documents d
  order by d.code, d.published_at desc;
$fn$;

revoke all on function app.current_legal_versions()
  from public, anon, authenticated;


-- Les memes versions, pour l'ecran d'inscription, qui les fait accepter
-- avant qu'aucun compte n'existe, et pour `request-signup`.
--
-- SECURITY INVOKER : `anon` l'appelle, et aucune fonction `security
-- definer` ne lui est ouverte. Elle lit la table a travers sa policy,
-- ce qui suffit pour un texte public.
create or replace function public.legal_versions_in_force()
returns table (code text, version text)
language sql
stable
security invoker
set search_path = ''
as $fn$
  select distinct on (d.code) d.code, d.version
  from public.legal_documents d
  order by d.code, d.published_at desc;
$fn$;

revoke all on function public.legal_versions_in_force() from public;
grant execute on function public.legal_versions_in_force()
  to anon, authenticated, service_role;


-- Reste-t-il une version en vigueur que ce compte n'a pas acceptee ?
create or replace function app.legal_pending(p_user_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $fn$
  select exists (
    select 1
    from app.current_legal_versions() v
    where not exists (
      select 1 from public.legal_acceptances a
      where a.user_id = p_user_id
        and a.code = v.code
        and a.version = v.version
    )
  );
$fn$;

revoke all on function app.legal_pending(uuid)
  from public, anon, authenticated;


-- Le geste : accepter les versions en vigueur. Une nouvelle version
-- publiee redemande l'acceptation a la connexion suivante.
create or replace function public.accept_legal_documents()
returns boolean
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_user uuid := (select auth.uid());
begin
  if v_user is null then
    raise exception 'authentification requise' using errcode = '42501';
  end if;

  insert into public.legal_acceptances (user_id, code, version)
  select v_user, v.code, v.version
  from app.current_legal_versions() v
  on conflict (user_id, code, version) do nothing;

  return true;
end;
$fn$;

comment on function public.accept_legal_documents() is
  'Enregistre l acceptation des versions en vigueur par l appelant.';

revoke all on function public.accept_legal_documents() from public, anon;
grant execute on function public.accept_legal_documents() to authenticated;


-- ---------------------------------------------------------------------
-- Creer son organisation
-- ---------------------------------------------------------------------
alter table public.organizations
  add column creation_operation_id uuid unique;

comment on column public.organizations.creation_operation_id is
  'Cle de rejeu de create_own_organization : un double appui ou une '
  'reponse perdue ne cree pas deux organisations.';

create or replace function public.create_own_organization(
  p_name text,
  p_farm_name text,
  p_operation_id uuid,
  p_duties public.member_duty[] default null
)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_user      uuid := (select auth.uid());
  v_confirmed timestamptz;
  v_existing  public.organizations%rowtype;
  v_org       uuid;
  v_farm      uuid;
  v_slug      text;
  v_plan      public.plans%rowtype;
  v_sub       uuid;
  v_end       timestamptz;
begin
  if v_user is null then
    raise exception 'authentification requise' using errcode = '42501';
  end if;

  if p_operation_id is null then
    raise exception 'identifiant d’opération manquant' using errcode = '22023';
  end if;

  -- IDEMPOTENCE AVANT TOUT. Le rejeu d'une creation reussie trouverait
  -- sinon une appartenance active et refuserait, alors que l'organisation
  -- demandee existe : la reponse perdue deviendrait une erreur.
  select * into v_existing
  from public.organizations o
  where o.creation_operation_id = p_operation_id
    and o.created_by = v_user;

  if found then
    return jsonb_build_object(
      'organization_id', v_existing.id,
      'organization_name', v_existing.name,
      'farm_id', (select f.id from public.farms f
                   where f.organization_id = v_existing.id
                   order by f.created_at limit 1),
      'created', false
    );
  end if;

  select u.email_confirmed_at into v_confirmed
  from auth.users u where u.id = v_user;

  if v_confirmed is null then
    raise exception 'l’adresse de ce compte n’est pas confirmée'
      using errcode = '42501';
  end if;

  if app.legal_pending(v_user) then
    raise exception 'acceptez d’abord les conditions d’utilisation'
      using errcode = '42501';
  end if;

  if app.is_platform_admin() then
    raise exception 'un compte de l’équipe Wousson ne crée pas d’organisation cliente'
      using errcode = '42501';
  end if;

  -- Un compte, une organisation : ce que `current_user_context` suppose.
  if exists (
    select 1 from public.organization_members om
    where om.user_id = v_user and om.status = 'active'
  ) then
    raise exception 'ce compte appartient déjà à une organisation'
      using errcode = '23505';
  end if;

  if length(btrim(coalesce(p_name, ''))) = 0 then
    raise exception 'le nom de l’organisation est obligatoire'
      using errcode = '22023';
  end if;

  if length(btrim(coalesce(p_farm_name, ''))) = 0 then
    raise exception 'le nom de la ferme est obligatoire'
      using errcode = '22023';
  end if;

  select * into v_plan from public.plans where code = 'standard';
  if not found then
    raise exception 'plan inconnu : %', 'standard' using errcode = '22023';
  end if;

  v_slug := nullif(regexp_replace(
    regexp_replace(lower(btrim(p_name)), '[^a-z0-9]+', '-', 'g'),
    '(^-+|-+$)', '', 'g'
  ), '');
  v_slug := coalesce(left(v_slug, 50), 'ferme');
  if exists (select 1 from public.organizations o where o.slug = v_slug) then
    v_slug := v_slug || '-' || substr(gen_random_uuid()::text, 1, 6);
  end if;

  insert into public.organizations (name, slug, created_by, creation_operation_id)
  values (btrim(p_name), v_slug, v_user, p_operation_id)
  returning id into v_org;

  insert into public.farms (organization_id, name, created_by)
  values (v_org, btrim(p_farm_name), v_user)
  returning id into v_farm;

  -- L'eleveur qui s'inscrit fait tout lui-meme jusqu'a preuve du
  -- contraire : sans precision, il recoit les quatre blocs (ADR-027).
  insert into public.organization_members (
    organization_id, user_id, role, status, joined_at, created_by, duties
  ) values (
    v_org, v_user, 'farm_manager', 'active', now(), v_user,
    coalesce(p_duties, enum_range(null::public.member_duty))
  );

  -- L'ESSAI EST UN ABONNEMENT, pas une absence d'abonnement. Une
  -- organisation sans ligne ne se bloque jamais ; celle-ci passe en
  -- lecture seule a l'echeance, par `app.organization_write_locked`.
  v_end := now() + make_interval(days => v_plan.trial_days);

  insert into public.subscriptions (
    organization_id, plan_id, status, current_period_start,
    current_period_end, trial_ends_at, provider
  ) values (
    v_org, v_plan.id, 'trialing', now(), v_end, v_end, 'manual'
  )
  returning id into v_sub;

  insert into public.subscription_events (
    organization_id, subscription_id, event_type, provider, payload
  ) values (
    v_org, v_sub, 'trial_started', 'manual',
    jsonb_build_object('plan', v_plan.code, 'trial_ends_at', v_end)
  );

  return jsonb_build_object(
    'organization_id', v_org,
    'organization_name', btrim(p_name),
    'farm_id', v_farm,
    'trial_ends_at', v_end,
    'created', true
  );
end;
$fn$;

comment on function public.create_own_organization(text, text, uuid, public.member_duty[]) is
  'Un compte confirme, sans organisation, cree la sienne : ferme, '
  'appartenance de responsable, essai de quatorze jours (ADR-023).';

revoke all on function public.create_own_organization(text, text, uuid, public.member_duty[])
  from public, anon;
grant execute on function public.create_own_organization(text, text, uuid, public.member_duty[])
  to authenticated;


-- ---------------------------------------------------------------------
-- Le contexte dit s'il reste des conditions a accepter
-- ---------------------------------------------------------------------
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
    'legal_pending', app.legal_pending(v_user_id),
    -- AUCUNE APPARTENANCE, QUEL QU'EN SOIT LE STATUT. Un membre suspendu
    -- recoit le meme contexte qu'un compte neuf ; lui proposer de creer
    -- son organisation l'eloignerait de celle qui l'a suspendu.
    'can_create_organization', (
      not app.is_platform_admin()
      and not exists (
        select 1 from public.organization_members om
        where om.user_id = v_user_id)
    ),
    'duties', to_jsonb(coalesce(v_membership.duties, array[]::public.member_duty[])),
    'status', v_membership.status,
    'member_since', v_membership.created_at,
    'farm_ids', to_jsonb(coalesce(v_farm_ids, array[]::uuid[]))
  );
end;
$function$;
