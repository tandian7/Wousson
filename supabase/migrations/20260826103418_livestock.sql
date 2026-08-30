-- =====================================================================
-- Cheptel : batiments, lots, evenements de lot.
--
-- Aucun effectif n'est stocke. L'effectif est une somme d'evenements.
-- Voir docs/architecture/ADR-003-evenements-source-de-verite.md
-- =====================================================================


-- =====================================================================
-- houses : batiments d'elevage
-- docs/database.md place les poultry houses sous Farms.
-- =====================================================================

create table public.houses (
  id              uuid primary key default gen_random_uuid(),
  organization_id uuid not null,
  farm_id         uuid not null,
  name            text not null check (length(btrim(name)) between 1 and 120),
  capacity        integer check (capacity > 0),
  is_active       boolean not null default true,
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now(),
  created_by      uuid references auth.users (id),
  updated_by      uuid references auth.users (id),
  version         integer not null default 1,

  constraint houses_farm_fkey
    foreign key (farm_id, organization_id)
    references public.farms (id, organization_id) on delete cascade,

  constraint houses_id_organization_key unique (id, organization_id),

  -- Permet a un lot de garantir que son batiment est bien dans SA ferme,
  -- et pas seulement dans la meme organisation.
  constraint houses_id_org_farm_key unique (id, organization_id, farm_id),

  constraint houses_unique_name_per_farm unique (farm_id, name)
);

alter table public.houses enable row level security;
alter table public.houses force row level security;

create trigger houses_bump_version
  before update on public.houses
  for each row execute function app.bump_version();

create index houses_organization_farm_idx
  on public.houses (organization_id, farm_id)
  where is_active;

comment on table public.houses is
  'Batiment d''elevage. La capacite est indicative : elle ne contraint pas les effectifs.';


-- =====================================================================
-- flocks : lots
--
-- Aucune colonne d'effectif, ni initial ni courant. La population de
-- depart est un evenement `arrival` marque `is_initial`. Voir ADR-003.
-- =====================================================================

create table public.flocks (
  id              uuid primary key default gen_random_uuid(),
  organization_id uuid not null,
  farm_id         uuid not null,
  house_id        uuid,
  code            text not null check (length(btrim(code)) between 1 and 60),
  breed           text,
  hatch_date      date,
  started_on      date not null,
  closed_on       date,
  status          text not null default 'active'
                    check (status in ('active', 'closed')),
  notes           text,
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now(),
  created_by      uuid references auth.users (id),
  updated_by      uuid references auth.users (id),
  version         integer not null default 1,

  constraint flocks_farm_fkey
    foreign key (farm_id, organization_id)
    references public.farms (id, organization_id) on delete restrict,

  -- Cle a trois colonnes : le batiment doit appartenir a la MEME ferme,
  -- pas seulement a la meme organisation.
  --
  -- `on delete set null (house_id)` designe explicitement la colonne a
  -- annuler. Sans cette precision, PostgreSQL annulerait aussi
  -- organization_id, qui est NOT NULL, et la suppression d'un batiment
  -- echouerait. Syntaxe disponible depuis PostgreSQL 15.
  constraint flocks_house_fkey
    foreign key (house_id, organization_id, farm_id)
    references public.houses (id, organization_id, farm_id)
    on delete set null (house_id),

  constraint flocks_id_organization_key unique (id, organization_id),

  -- Permet aux evenements et aux collectes de garantir la coherence
  -- lot/ferme, pas seulement lot/organisation.
  constraint flocks_id_org_farm_key unique (id, organization_id, farm_id),

  constraint flocks_unique_code_per_farm unique (farm_id, code),

  constraint flocks_closed_after_started
    check (closed_on is null or closed_on >= started_on),

  constraint flocks_hatch_before_started
    check (hatch_date is null or hatch_date <= started_on),

  -- Un lot clos porte toujours sa date de cloture, et reciproquement.
  constraint flocks_status_consistency
    check (
      (status = 'closed' and closed_on is not null)
      or (status = 'active' and closed_on is null)
    )
);

alter table public.flocks enable row level security;
alter table public.flocks force row level security;

create trigger flocks_bump_version
  before update on public.flocks
  for each row execute function app.bump_version();

create index flocks_organization_farm_idx
  on public.flocks (organization_id, farm_id, status);

create index flocks_house_idx
  on public.flocks (organization_id, house_id)
  where house_id is not null;

comment on table public.flocks is
  'Lot de pondeuses. Ne porte aucun effectif : celui-ci se calcule depuis flock_events.';
comment on column public.flocks.started_on is
  'Date de mise en place. La population initiale est un evenement arrival is_initial.';


-- =====================================================================
-- flock_events : la source de verite du cheptel
-- =====================================================================

create type public.flock_event_type as enum (
  'arrival',       -- arrivage, y compris la mise en place initiale
  'mortality',     -- mortalite
  'culling',       -- reforme
  'transfer_in',   -- entree par transfert depuis un autre lot
  'transfer_out'   -- sortie par transfert vers un autre lot
);

create table public.flock_events (
  id                  uuid primary key default gen_random_uuid(),
  organization_id     uuid not null,
  farm_id             uuid not null,
  flock_id            uuid not null,
  event_type          public.flock_event_type not null,
  quantity            integer not null check (quantity > 0),
  occurred_on         date not null,
  is_initial          boolean not null default false,

  -- Transferts : les deux lignes d'un meme mouvement partagent ce groupe.
  transfer_group_id   uuid,
  counterpart_flock_id uuid,

  -- Contre-passation. Un evenement errone n'est ni modifie ni supprime.
  reverses_event_id   uuid references public.flock_events (id),

  notes               text,

  -- Idempotence. Genere par le client avant tout appel reseau : un rejeu
  -- apres coupure viole l'unicite au lieu de creer un doublon.
  -- Voir docs/offline-sync.md.
  operation_id        uuid not null,
  device_id           text,

  created_at          timestamptz not null default now(),
  created_by          uuid references auth.users (id),

  -- Trois colonnes : garantit que l'evenement, son lot et sa ferme
  -- designent la meme realite. Une cle a deux colonnes autoriserait un
  -- evenement rattache a la bonne organisation mais a la mauvaise ferme.
  constraint flock_events_flock_fkey
    foreign key (flock_id, organization_id, farm_id)
    references public.flocks (id, organization_id, farm_id) on delete restrict,

  -- Le lot en vis-a-vis d'un transfert peut appartenir a une AUTRE ferme
  -- de la meme organisation : deux colonnes seulement, volontairement.
  constraint flock_events_counterpart_fkey
    foreign key (counterpart_flock_id, organization_id)
    references public.flocks (id, organization_id) on delete restrict,

  -- Filet de securite de l'idempotence, exige par docs/offline-sync.md.
  constraint flock_events_operation_unique
    unique (organization_id, operation_id),

  -- `is_initial` ne concerne que les arrivages.
  constraint flock_events_initial_is_arrival
    check (not is_initial or event_type = 'arrival'),

  -- Un transfert porte toujours son groupe et son lot en vis-a-vis.
  -- Un evenement qui n'est pas un transfert n'en porte jamais.
  constraint flock_events_transfer_consistency
    check (
      (event_type in ('transfer_in', 'transfer_out')
        and transfer_group_id is not null
        and counterpart_flock_id is not null
        and counterpart_flock_id <> flock_id)
      or (event_type not in ('transfer_in', 'transfer_out')
        and transfer_group_id is null
        and counterpart_flock_id is null)
    )
);

alter table public.flock_events enable row level security;
alter table public.flock_events force row level security;

-- Une seule mise en place initiale par lot.
create unique index flock_events_one_initial_per_flock
  on public.flock_events (flock_id)
  where is_initial;

-- Index principal : sert le calcul d'effectif et le filtrage RLS.
create index flock_events_flock_date_idx
  on public.flock_events (organization_id, flock_id, occurred_on);

create index flock_events_farm_date_idx
  on public.flock_events (organization_id, farm_id, occurred_on);

create index flock_events_transfer_group_idx
  on public.flock_events (transfer_group_id)
  where transfer_group_id is not null;

comment on table public.flock_events is
  'Source de verite du cheptel. Aucune ligne n''est modifiee : on contre-passe.';
comment on column public.flock_events.operation_id is
  'Cle d''idempotence generee par le client. Unique par organisation.';
comment on column public.flock_events.reverses_event_id is
  'Evenement annule par celui-ci. Une correction laisse toujours une trace.';


-- =====================================================================
-- Effectif reconstruit
--
-- `security_invoker` : la vue s'execute avec les droits de l'appelant,
-- donc les politiques RLS de flock_events s'appliquent. Sans cette
-- option, une vue contournerait l'isolation multi-tenant.
-- =====================================================================

create view public.flock_populations
with (security_invoker = true)
as
select
  e.organization_id,
  e.farm_id,
  e.flock_id,
  sum(
    case e.event_type
      when 'arrival'      then  e.quantity
      when 'transfer_in'  then  e.quantity
      when 'mortality'    then -e.quantity
      when 'culling'      then -e.quantity
      when 'transfer_out' then -e.quantity
    end
  )::integer as current_count,
  max(e.occurred_on) as last_event_on
from public.flock_events e
group by e.organization_id, e.farm_id, e.flock_id;

comment on view public.flock_populations is
  'Effectif courant par lot, reconstruit depuis les evenements. Jamais stocke.';


-- Effectif a une date donnee. Permet de repondre a « quel etait
-- l'effectif de ce lot le 14 mars », ce qu'un compteur ne permet pas.
create or replace function public.flock_population_at(
  p_flock_id uuid,
  p_on_date  date
)
returns integer
language sql
stable
set search_path = ''
as $fn$
  select coalesce(sum(
    case e.event_type
      when 'arrival'      then  e.quantity
      when 'transfer_in'  then  e.quantity
      when 'mortality'    then -e.quantity
      when 'culling'      then -e.quantity
      when 'transfer_out' then -e.quantity
    end
  ), 0)::integer
  from public.flock_events e
  where e.flock_id = p_flock_id
    and e.occurred_on <= p_on_date;
$fn$;

comment on function public.flock_population_at(uuid, date) is
  'Effectif d''un lot a une date donnee. Sans security definer : RLS s''applique.';
