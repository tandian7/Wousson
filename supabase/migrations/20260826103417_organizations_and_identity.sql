-- =====================================================================
-- Organisations, profils, appartenance, fermes, invitations.
--
-- Toutes les tables sont creees avec RLS ACTIVE et AUCUNE politique.
-- En PostgreSQL, RLS active sans politique refuse tout. Une table est
-- donc fermee des sa naissance, puis ouverte explicitement a l'etape 3.
-- L'ordre inverse laisserait une fenetre ou la table serait lisible par
-- n'importe quel utilisateur authentifie.
--
-- Voir docs/architecture/ADR-002-multi-tenancy-rls.md
-- =====================================================================


-- =====================================================================
-- organizations
-- =====================================================================

create table public.organizations (
  id               uuid primary key default gen_random_uuid(),
  name             text not null check (length(btrim(name)) between 1 and 200),
  slug             text not null unique
                     check (slug ~ '^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?$'),
  country_code     char(2) not null default 'GN' check (country_code ~ '^[A-Z]{2}$'),
  default_currency public.currency_code not null default 'GNF',
  timezone         text not null default 'Africa/Conakry',
  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now(),
  created_by       uuid references auth.users (id),
  updated_by       uuid references auth.users (id),
  version          integer not null default 1
);

alter table public.organizations enable row level security;
alter table public.organizations force row level security;

create trigger organizations_bump_version
  before update on public.organizations
  for each row execute function app.bump_version();

comment on table public.organizations is
  'Client de Wousson. Racine du cloisonnement multi-tenant.';
comment on column public.organizations.default_currency is
  'Devise par defaut des nouvelles ecritures. Chaque montant porte malgre tout sa propre devise.';


-- =====================================================================
-- profiles
--
-- Prolonge `auth.users`, que l'on ne modifie jamais directement.
-- Une ligne n'est jamais supprimee quand un utilisateur quitte une
-- organisation : « Collecte creee par Mamadou » doit rester lisible apres
-- desactivation. Voir docs/roles-access.md.
-- =====================================================================

create table public.profiles (
  id           uuid primary key references auth.users (id) on delete cascade,
  full_name    text check (length(btrim(full_name)) between 1 and 200),
  phone        text check (length(btrim(phone)) between 4 and 32),
  avatar_path  text,
  locale       text not null default 'fr',
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  version      integer not null default 1
);

alter table public.profiles enable row level security;
alter table public.profiles force row level security;

create trigger profiles_bump_version
  before update on public.profiles
  for each row execute function app.bump_version();

comment on table public.profiles is
  'Informations publiques d''un utilisateur. Jamais supprime : l''historique doit rester attribuable.';
comment on column public.profiles.avatar_path is
  'Chemin dans Supabase Storage. Aucun bucket public : les URLs sont signees et temporaires.';


-- Creation automatique du profil a l'inscription.
-- Sans cela, chaque acceptation d'invitation devrait creer le profil cote
-- client, ce qui echouerait silencieusement en cas de coupure reseau.
create or replace function app.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  insert into public.profiles (id, full_name, phone)
  values (
    new.id,
    nullif(btrim(coalesce(new.raw_user_meta_data ->> 'full_name', '')), ''),
    nullif(btrim(coalesce(new.raw_user_meta_data ->> 'phone', '')), '')
  )
  on conflict (id) do nothing;
  return new;
end;
$fn$;

comment on function app.handle_new_user() is
  'Cree le profil des la creation du compte Auth. Idempotent.';

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function app.handle_new_user();


-- =====================================================================
-- organization_members
--
-- Repond a « qui appartient a quelle organisation, avec quel role, et
-- dans quel etat ». C'est la table que lisent les fonctions RLS.
-- =====================================================================

create table public.organization_members (
  id              uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations (id) on delete cascade,
  user_id         uuid not null references auth.users (id) on delete cascade,
  role            public.org_role not null,
  status          public.member_status not null default 'invited',
  joined_at       timestamptz,
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now(),
  created_by      uuid references auth.users (id),
  updated_by      uuid references auth.users (id),
  version         integer not null default 1,

  -- Un utilisateur n'a qu'un seul role par organisation. Le multi-ferme se
  -- gere par `farm_members`, pas en dupliquant l'appartenance.
  constraint organization_members_unique_membership
    unique (organization_id, user_id)
);

alter table public.organization_members enable row level security;
alter table public.organization_members force row level security;

create trigger organization_members_bump_version
  before update on public.organization_members
  for each row execute function app.bump_version();

-- Index servant directement les fonctions RLS : elles filtrent sur
-- (user_id, status) a chaque requete de chaque table.
create index organization_members_user_active_idx
  on public.organization_members (user_id, status)
  where status = 'active';

create index organization_members_org_idx
  on public.organization_members (organization_id, status);

comment on table public.organization_members is
  'Appartenance a une organisation. Seul le statut `active` ouvre un acces.';


-- =====================================================================
-- Fonctions d'appartenance
--
-- Definies ici, et non dans la migration de fondation, parce que
-- PostgreSQL valide le corps d'une fonction `language sql` des sa
-- creation : elle ne peut pas referencer une table qui n'existe pas
-- encore.
--
-- Rappel des choix, detailles dans ADR-002 :
--   security definer  lire organization_members sans etre filtre par sa
--                     propre politique, sinon recursion infinie
--   stable            evaluation une fois par requete, pas par ligne
--   search_path = ''  empeche le detournement de resolution de noms dans
--                     une fonction privilegiee
-- =====================================================================

-- Organisations ou l'utilisateur est membre ACTIF.
--
-- Un membre `invited`, `suspended` ou `disabled` n'obtient rien : c'est ce
-- qui rend une suspension immediatement effective, meme si l'appareil
-- possede encore un jeton d'acces valide.
create or replace function app.current_user_org_ids()
returns uuid[]
language sql
stable
security definer
set search_path = ''
as $fn$
  select coalesce(array_agg(om.organization_id), array[]::uuid[])
  from public.organization_members om
  where om.user_id = (select auth.uid())
    and om.status = 'active';
$fn$;

comment on function app.current_user_org_ids() is
  'Organisations ou l''utilisateur courant est membre actif.';


create or replace function app.is_org_member(p_organization_id uuid)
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
  );
$fn$;

comment on function app.is_org_member(uuid) is
  'Vrai si l''utilisateur courant est membre actif de cette organisation.';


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
      and om.role = any (p_roles)
  );
$fn$;

comment on function app.has_org_role(uuid, public.org_role[]) is
  'Vrai si l''utilisateur courant est membre actif avec l''un des roles donnes.';


-- =====================================================================
-- farms
-- =====================================================================

create table public.farms (
  id              uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations (id) on delete cascade,
  name            text not null check (length(btrim(name)) between 1 and 200),
  location        text,
  timezone        text not null default 'Africa/Conakry',
  is_active       boolean not null default true,
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now(),
  created_by      uuid references auth.users (id),
  updated_by      uuid references auth.users (id),
  version         integer not null default 1,

  -- Rend possible la cle etrangere composite des tables enfants, qui
  -- interdit structurellement qu'un enfant appartienne a une autre
  -- organisation que sa ferme. Voir ADR-002.
  constraint farms_id_organization_key unique (id, organization_id)
);

alter table public.farms enable row level security;
alter table public.farms force row level security;

create trigger farms_bump_version
  before update on public.farms
  for each row execute function app.bump_version();

create index farms_organization_idx
  on public.farms (organization_id)
  where is_active;

comment on table public.farms is
  'Site d''exploitation. Une organisation peut en compter plusieurs.';
comment on constraint farms_id_organization_key on public.farms is
  'Support des cles etrangeres composites : garantit la coherence organisation/ferme.';


-- =====================================================================
-- farm_members
--
-- Le role dit ce qu'un utilisateur peut faire ; `farm_members` dit sur
-- quelles donnees. Voir docs/roles-access.md, section Scope.
-- =====================================================================

create table public.farm_members (
  id              uuid primary key default gen_random_uuid(),
  organization_id uuid not null,
  farm_id         uuid not null,
  user_id         uuid not null references auth.users (id) on delete cascade,
  created_at      timestamptz not null default now(),
  created_by      uuid references auth.users (id),

  constraint farm_members_unique_membership unique (farm_id, user_id),

  constraint farm_members_farm_fkey
    foreign key (farm_id, organization_id)
    references public.farms (id, organization_id) on delete cascade
);

alter table public.farm_members enable row level security;
alter table public.farm_members force row level security;

create index farm_members_user_idx
  on public.farm_members (user_id, organization_id);

create index farm_members_farm_idx
  on public.farm_members (organization_id, farm_id);

comment on table public.farm_members is
  'Rattachement d''un utilisateur a une ferme. Un farm_manager voit toute son organisation sans y figurer.';


-- =====================================================================
-- Fonctions de scope ferme
--
-- Definies ici car elles dependent de `farms` et `farm_members`.
-- =====================================================================

create or replace function app.current_user_farm_ids()
returns uuid[]
language sql
stable
security definer
set search_path = ''
as $fn$
  select coalesce(array_agg(distinct f.id), array[]::uuid[])
  from public.farms f
  join public.organization_members om
    on om.organization_id = f.organization_id
   and om.user_id = (select auth.uid())
   and om.status = 'active'
  where om.role = 'farm_manager'
     or exists (
       select 1
       from public.farm_members fm
       where fm.farm_id = f.id
         and fm.user_id = (select auth.uid())
     );
$fn$;

comment on function app.current_user_farm_ids() is
  'Fermes accessibles : toutes celles de l''organisation pour un farm_manager, '
  'uniquement les fermes rattachees pour les autres roles.';


create or replace function app.has_farm_access(p_farm_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $fn$
  select p_farm_id = any (app.current_user_farm_ids());
$fn$;

comment on function app.has_farm_access(uuid) is
  'Vrai si l''utilisateur courant a acces a cette ferme.';


-- =====================================================================
-- invitations
--
-- Voir docs/roles-access.md, section Invitations.
--
-- Le jeton n'est jamais stocke en clair : seule son empreinte l'est. Une
-- lecture de la table ne permet donc pas d'accepter une invitation a la
-- place de son destinataire.
-- =====================================================================

create table public.invitations (
  id              uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations (id) on delete cascade,
  email           text not null check (email = lower(btrim(email)) and position('@' in email) > 1),
  role            public.org_role not null,
  farm_id         uuid,
  status          text not null default 'pending'
                    check (status in ('pending', 'accepted', 'revoked', 'expired')),
  token_hash      text not null unique,
  expires_at      timestamptz not null,
  accepted_at     timestamptz,
  accepted_by     uuid references auth.users (id),
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now(),
  created_by      uuid references auth.users (id),

  constraint invitations_farm_fkey
    foreign key (farm_id, organization_id)
    references public.farms (id, organization_id) on delete cascade,

  constraint invitations_expiry_after_creation
    check (expires_at > created_at),

  -- Une invitation acceptee porte toujours qui l'a acceptee et quand.
  constraint invitations_accepted_consistency
    check (
      (status = 'accepted' and accepted_at is not null and accepted_by is not null)
      or (status <> 'accepted' and accepted_at is null and accepted_by is null)
    )
);

alter table public.invitations enable row level security;
alter table public.invitations force row level security;

create trigger invitations_set_updated_at
  before update on public.invitations
  for each row execute function app.set_updated_at();

-- Une seule invitation en attente par adresse et par organisation.
create unique index invitations_unique_pending
  on public.invitations (organization_id, email)
  where status = 'pending';

create index invitations_organization_idx
  on public.invitations (organization_id, status);

comment on table public.invitations is
  'Invitation a rejoindre une organisation. Le jeton n''est stocke que sous forme d''empreinte.';
comment on column public.invitations.token_hash is
  'Empreinte du jeton envoye par courriel. La valeur en clair ne quitte jamais l''envoi initial.';
