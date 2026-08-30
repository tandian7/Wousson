-- =====================================================================
-- Production d'oeufs : collectes quotidiennes.
--
-- Regles metier de CLAUDE.md :
--   Une collecte par jour, le soir.
--   Saisie en alveoles de 30 oeufs plus les oeufs a l'unite.
--   Taux de ponte = oeufs produits / poules presentes x 100.
-- =====================================================================

create table public.egg_collections (
  id              uuid primary key default gen_random_uuid(),
  organization_id uuid not null,
  farm_id         uuid not null,
  flock_id        uuid not null,

  -- Journee de production. C'est elle qui porte la regle « une par jour »,
  -- et non l'horodatage, qui varie avec l'heure reelle de la collecte.
  collection_date date not null,

  -- Saisie telle que la fait l'agent de terrain.
  trays           integer not null default 0 check (trays >= 0),
  units           integer not null default 0 check (units >= 0),

  -- Verite de calcul. Rend « 2 alveoles + 35 oeufs » et « 3 alveoles +
  -- 5 oeufs » comparables sans imposer de normalisation a la saisie, qui
  -- ferait echouer une synchronisation en pleine campagne.
  total_eggs      integer not null generated always as (trays * 30 + units) stored,

  -- Horodatage reel de la collecte, pour l'audit. Distinct de la journee.
  collected_at    timestamptz not null default now(),
  notes           text,

  -- Idempotence : un rejeu apres coupure viole l'unicite au lieu de
  -- creer un doublon. Voir docs/offline-sync.md.
  operation_id    uuid not null,
  device_id       text,

  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now(),
  created_by      uuid references auth.users (id),
  updated_by      uuid references auth.users (id),
  version         integer not null default 1,

  -- Trois colonnes : la collecte, son lot et sa ferme designent la meme
  -- realite. Voir docs/architecture/ADR-002-multi-tenancy-rls.md
  constraint egg_collections_flock_fkey
    foreign key (flock_id, organization_id, farm_id)
    references public.flocks (id, organization_id, farm_id) on delete restrict,

  -- Une collecte par jour et par lot.
  --
  -- Ce n'est pas une regle de dedoublonnage mais une regle metier. Si deux
  -- appareils enregistrent la collecte du meme soir sur le meme lot, ce
  -- n'est pas un rejeu : ce sont deux saisies concurrentes, donc un vrai
  -- conflit. La contrainte le rejette et le moteur de synchronisation le
  -- remonte a l'utilisateur au lieu de trancher silencieusement.
  -- Voir docs/offline-sync.md, section Conflits.
  constraint egg_collections_one_per_day
    unique (flock_id, collection_date),

  -- Idempotence : le vrai rejeu, lui, est absorbe ici.
  constraint egg_collections_operation_unique
    unique (organization_id, operation_id),

  -- Une collecte vide n'a pas de sens : c'est une saisie erronee.
  constraint egg_collections_not_empty
    check (trays > 0 or units > 0)
);

alter table public.egg_collections enable row level security;
alter table public.egg_collections force row level security;

create trigger egg_collections_bump_version
  before update on public.egg_collections
  for each row execute function app.bump_version();

create index egg_collections_flock_date_idx
  on public.egg_collections (organization_id, flock_id, collection_date desc);

create index egg_collections_farm_date_idx
  on public.egg_collections (organization_id, farm_id, collection_date desc);

comment on table public.egg_collections is
  'Collecte du soir. Une par jour et par lot, saisie en alveoles de 30 plus les unites.';
comment on column public.egg_collections.total_eggs is
  'Colonne generee : trays * 30 + units. Calculee par PostgreSQL, jamais saisie.';
comment on constraint egg_collections_one_per_day on public.egg_collections is
  'Regle metier, pas dedoublonnage : deux saisies du meme soir sont un conflit a arbitrer.';


-- =====================================================================
-- Taux de ponte
--
-- Taux = oeufs produits / poules presentes x 100, les poules presentes
-- etant elles-memes reconstruites depuis les evenements de lot.
--
-- Aucun taux n'est stocke. Si cette vue devient couteuse sur plusieurs
-- annees d'historique, la reponse est une vue materialisee rafraichie
-- depuis les memes evenements, pas une colonne mise a jour a la main.
-- Voir docs/architecture/ADR-003-evenements-source-de-verite.md
-- =====================================================================

create view public.daily_laying_rates
with (security_invoker = true)
as
select
  c.organization_id,
  c.farm_id,
  c.flock_id,
  c.collection_date,
  c.total_eggs,
  public.flock_population_at(c.flock_id, c.collection_date) as hens_present,
  round(
    (c.total_eggs::numeric * 100)
      / nullif(public.flock_population_at(c.flock_id, c.collection_date), 0),
    2
  ) as laying_rate_percent
from public.egg_collections c;

comment on view public.daily_laying_rates is
  'Taux de ponte quotidien. Null si l''effectif reconstruit est nul, plutot qu''une division par zero.';
