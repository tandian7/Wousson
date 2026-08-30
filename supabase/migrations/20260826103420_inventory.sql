-- =====================================================================
-- Stocks : articles et mouvements.
--
-- Un article ne porte aucune quantite. Le niveau courant est une somme de
-- mouvements. Voir docs/architecture/ADR-003-evenements-source-de-verite.md
-- =====================================================================

create type public.inventory_category as enum (
  'feed',        -- aliment
  'health',      -- produits veterinaires
  'energy',      -- carburant, gaz
  'equipment',   -- materiel
  'packaging',   -- alveoles, emballages
  'other'
);

create table public.inventory_items (
  id                 uuid primary key default gen_random_uuid(),
  organization_id    uuid not null,
  farm_id            uuid not null,
  name               text not null check (length(btrim(name)) between 1 and 200),
  category           public.inventory_category not null,

  -- Unite de tenue du stock : kg, L, sac, unite. Libre car les pratiques
  -- varient d'une exploitation a l'autre.
  unit               text not null check (length(btrim(unit)) between 1 and 20),

  -- Seuil d'alerte. Null desactive l'alerte pour cet article.
  reorder_threshold  numeric(14, 3) check (reorder_threshold >= 0),

  -- Ration journaliere par poule, en unite de stock. Sert a la deduction
  -- automatique de l'aliment (par exemple 0.120 kg/jour/poule).
  -- Ne concerne que la categorie `feed`.
  daily_ration_per_hen numeric(10, 4) check (daily_ration_per_hen > 0),

  is_active          boolean not null default true,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  created_by         uuid references auth.users (id),
  updated_by         uuid references auth.users (id),
  version            integer not null default 1,

  constraint inventory_items_farm_fkey
    foreign key (farm_id, organization_id)
    references public.farms (id, organization_id) on delete restrict,

  constraint inventory_items_id_organization_key unique (id, organization_id),
  constraint inventory_items_unique_name_per_farm unique (farm_id, name),

  -- Une ration n'a de sens que pour de l'aliment.
  constraint inventory_items_ration_is_feed
    check (daily_ration_per_hen is null or category = 'feed')
);

alter table public.inventory_items enable row level security;
alter table public.inventory_items force row level security;

create trigger inventory_items_bump_version
  before update on public.inventory_items
  for each row execute function app.bump_version();

create index inventory_items_farm_category_idx
  on public.inventory_items (organization_id, farm_id, category)
  where is_active;

comment on table public.inventory_items is
  'Article de stock. Ne porte aucune quantite : le niveau se calcule depuis les mouvements.';
comment on column public.inventory_items.daily_ration_per_hen is
  'Ration journaliere par poule, en unite de stock. Base de la deduction automatique d''aliment.';


-- =====================================================================
-- inventory_movements
--
-- La direction est portee par le type, jamais par le signe de la
-- quantite. Une quantite reste donc toujours positive, ce qui rend
-- impossible l'erreur de signe a la saisie comme au calcul.
-- =====================================================================

create type public.inventory_movement_type as enum (
  'purchase',        -- entree : achat
  'adjustment_in',   -- entree : correction d'inventaire
  'transfer_in',     -- entree : transfert depuis une autre ferme
  'consumption',     -- sortie : consommation
  'loss',            -- sortie : perte, casse, peremption
  'adjustment_out',  -- sortie : correction d'inventaire
  'transfer_out'     -- sortie : transfert vers une autre ferme
);

-- Origine du mouvement. Une deduction automatique doit rester
-- reconnaissable : l'exploitant doit pouvoir distinguer ce qu'il a saisi
-- de ce que le systeme a calcule pour lui.
create type public.movement_source as enum (
  'manual',
  'auto_feed_ratio'
);

create table public.inventory_movements (
  id                  uuid primary key default gen_random_uuid(),
  organization_id     uuid not null,
  farm_id             uuid not null,
  item_id             uuid not null,
  movement_type       public.inventory_movement_type not null,
  quantity            numeric(14, 3) not null check (quantity > 0),
  occurred_on         date not null,
  source              public.movement_source not null default 'manual',

  -- Lot concerne, pour une consommation d'aliment imputable.
  flock_id            uuid,

  -- Cout unitaire a l'entree. Alimente le cout de production reel.
  -- docs/finance-billing.md : jamais un montant nu, toujours avec sa devise.
  unit_cost           numeric(14, 4) check (unit_cost >= 0),
  currency            public.currency_code,

  -- Contre-passation, jamais de suppression.
  reverses_movement_id uuid references public.inventory_movements (id),

  notes               text,

  operation_id        uuid not null,
  device_id           text,

  created_at          timestamptz not null default now(),
  created_by          uuid references auth.users (id),

  constraint inventory_movements_item_fkey
    foreign key (item_id, organization_id)
    references public.inventory_items (id, organization_id) on delete restrict,

  constraint inventory_movements_farm_fkey
    foreign key (farm_id, organization_id)
    references public.farms (id, organization_id) on delete restrict,

  -- Trois colonnes. `flock_id` etant nullable, la contrainte ne s'applique
  -- pas quand il est absent (MATCH SIMPLE), ce qui est le comportement
  -- voulu : un mouvement de stock n'est pas toujours imputable a un lot.
  -- Des qu'un lot est designe, il doit appartenir a la meme ferme.
  constraint inventory_movements_flock_fkey
    foreign key (flock_id, organization_id, farm_id)
    references public.flocks (id, organization_id, farm_id) on delete restrict,

  constraint inventory_movements_operation_unique
    unique (organization_id, operation_id),

  -- Permet a une depense de pointer sur l'achat qui l'a produite, sans
  -- risque d'incoherence d'organisation. Voir la migration finance.
  constraint inventory_movements_id_organization_key
    unique (id, organization_id),

  -- Un montant ne circule jamais sans sa devise.
  constraint inventory_movements_cost_needs_currency
    check ((unit_cost is null) = (currency is null)),

  -- Une deduction automatique est toujours une consommation.
  constraint inventory_movements_auto_is_consumption
    check (source = 'manual' or movement_type = 'consumption')
);

alter table public.inventory_movements enable row level security;
alter table public.inventory_movements force row level security;

create index inventory_movements_item_date_idx
  on public.inventory_movements (organization_id, item_id, occurred_on);

create index inventory_movements_farm_date_idx
  on public.inventory_movements (organization_id, farm_id, occurred_on);

create index inventory_movements_flock_idx
  on public.inventory_movements (organization_id, flock_id, occurred_on)
  where flock_id is not null;

comment on table public.inventory_movements is
  'Source de verite du stock. La direction vient du type, jamais du signe de la quantite.';
comment on column public.inventory_movements.source is
  'Distingue une saisie humaine d''une deduction calculee par le systeme.';


-- =====================================================================
-- Niveau de stock reconstruit
-- =====================================================================

create view public.inventory_levels
with (security_invoker = true)
as
select
  m.organization_id,
  m.farm_id,
  m.item_id,
  sum(
    case
      when m.movement_type in ('purchase', 'adjustment_in', 'transfer_in')
        then  m.quantity
      else -m.quantity
    end
  ) as current_quantity,
  max(m.occurred_on) as last_movement_on
from public.inventory_movements m
group by m.organization_id, m.farm_id, m.item_id;

comment on view public.inventory_levels is
  'Niveau de stock courant par article, reconstruit depuis les mouvements. Jamais stocke.';
