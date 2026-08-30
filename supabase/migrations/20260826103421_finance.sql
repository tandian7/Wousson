-- =====================================================================
-- Finances : depenses, ventes, paiements, justificatifs.
--
-- docs/finance-billing.md :
--   Pas de suppression physique d'une transaction financiere importante.
--   Une correction se fait par contre-ecriture (`reversed`).
--   Stocker montant et devise ensemble, jamais un montant nu.
-- =====================================================================

create type public.expense_category as enum (
  'feed',         -- aliment
  'health',       -- sante animale
  'energy',       -- energie
  'staff',        -- personnel
  'transport',
  'maintenance',
  'other'
);

create type public.sale_type as enum (
  'eggs',         -- oeufs, vendus a l'alveole
  'cull_hens',    -- poules de reforme
  'other'
);

create type public.payment_method as enum (
  'cash',
  'mobile_money',
  'bank_transfer',
  'other'
);


-- =====================================================================
-- expenses
-- =====================================================================

create table public.expenses (
  id                   uuid primary key default gen_random_uuid(),
  organization_id      uuid not null,
  farm_id              uuid not null,
  category             public.expense_category not null,

  amount               numeric(14, 2) not null check (amount > 0),
  currency             public.currency_code not null,

  status               public.financial_status not null default 'draft',
  incurred_on          date not null,
  supplier             text,
  description          text,

  -- Achat de stock a l'origine de cette depense. Empeche de compter deux
  -- fois le meme achat dans le cout de production.
  inventory_movement_id uuid,

  -- Contre-ecriture. Une correction n'efface jamais l'ecriture d'origine.
  reverses_expense_id  uuid references public.expenses (id),

  operation_id         uuid not null,
  device_id            text,

  created_at           timestamptz not null default now(),
  updated_at           timestamptz not null default now(),
  created_by           uuid references auth.users (id),
  updated_by           uuid references auth.users (id),
  version              integer not null default 1,

  constraint expenses_farm_fkey
    foreign key (farm_id, organization_id)
    references public.farms (id, organization_id) on delete restrict,

  constraint expenses_inventory_movement_fkey
    foreign key (inventory_movement_id, organization_id)
    references public.inventory_movements (id, organization_id) on delete restrict,

  constraint expenses_operation_unique
    unique (organization_id, operation_id),

  constraint expenses_id_organization_key unique (id, organization_id),

  -- Un achat de stock ne justifie qu'une seule depense.
  constraint expenses_unique_inventory_movement
    unique (inventory_movement_id)
);

alter table public.expenses enable row level security;
alter table public.expenses force row level security;

create trigger expenses_bump_version
  before update on public.expenses
  for each row execute function app.bump_version();

create index expenses_farm_date_idx
  on public.expenses (organization_id, farm_id, incurred_on desc);

create index expenses_category_idx
  on public.expenses (organization_id, category, incurred_on desc);

create index expenses_status_idx
  on public.expenses (organization_id, status)
  where status in ('draft', 'confirmed');

comment on table public.expenses is
  'Depense categorisee. Jamais supprimee : une correction passe par une contre-ecriture.';
comment on column public.expenses.inventory_movement_id is
  'Achat de stock a l''origine de la depense. Evite le double comptage du cout.';


-- =====================================================================
-- sales
-- =====================================================================

create table public.sales (
  id                uuid primary key default gen_random_uuid(),
  organization_id   uuid not null,
  farm_id           uuid not null,
  flock_id          uuid,

  sale_type         public.sale_type not null,

  -- Unite de vente. Marche initial : l'alveole de 30 oeufs.
  quantity          numeric(14, 3) not null check (quantity > 0),
  unit              text not null check (length(btrim(unit)) between 1 and 20),
  unit_price        numeric(14, 2) not null check (unit_price >= 0),

  -- Calcule par PostgreSQL. Un total saisi a la main finit toujours par
  -- diverger de ses composantes.
  total_amount      numeric(16, 2) not null
                      generated always as (quantity * unit_price) stored,
  currency          public.currency_code not null,

  status            public.financial_status not null default 'draft',
  occurred_on       date not null,

  customer_name     text,
  customer_phone    text,

  reverses_sale_id  uuid references public.sales (id),

  operation_id      uuid not null,
  device_id         text,

  created_at        timestamptz not null default now(),
  updated_at        timestamptz not null default now(),
  created_by        uuid references auth.users (id),
  updated_by        uuid references auth.users (id),
  version           integer not null default 1,

  constraint sales_farm_fkey
    foreign key (farm_id, organization_id)
    references public.farms (id, organization_id) on delete restrict,

  -- Trois colonnes. `flock_id` est nullable : une vente n'est pas toujours
  -- imputable a un lot. Des qu'il est renseigne, le lot doit appartenir a
  -- la ferme de la vente.
  constraint sales_flock_fkey
    foreign key (flock_id, organization_id, farm_id)
    references public.flocks (id, organization_id, farm_id) on delete restrict,

  constraint sales_operation_unique
    unique (organization_id, operation_id),

  constraint sales_id_organization_key unique (id, organization_id),

  -- Support de la cle etrangere des paiements : garantit qu'un paiement
  -- porte la meme organisation ET la meme devise que sa vente.
  constraint sales_id_organization_currency_key
    unique (id, organization_id, currency)
);

alter table public.sales enable row level security;
alter table public.sales force row level security;

create trigger sales_bump_version
  before update on public.sales
  for each row execute function app.bump_version();

create index sales_farm_date_idx
  on public.sales (organization_id, farm_id, occurred_on desc);

create index sales_flock_idx
  on public.sales (organization_id, flock_id, occurred_on desc)
  where flock_id is not null;

create index sales_status_idx
  on public.sales (organization_id, status)
  where status in ('draft', 'confirmed');

comment on table public.sales is
  'Vente d''oeufs ou de poules de reforme. Le total est calcule, jamais saisi.';


-- =====================================================================
-- payments
--
-- Reglement client d'une vente. Les creances sont la difference entre le
-- montant d'une vente confirmee et la somme de ses paiements confirmes.
--
-- Le paiement porte `currency` uniquement pour que la cle etrangere
-- composite garantisse l'egalite avec la devise de la vente. Additionner
-- des montants de devises differentes est une erreur silencieuse : le
-- SGBD la rend impossible.
-- =====================================================================

create table public.payments (
  id               uuid primary key default gen_random_uuid(),
  organization_id  uuid not null,
  sale_id          uuid not null,

  amount           numeric(14, 2) not null check (amount > 0),
  currency         public.currency_code not null,
  method           public.payment_method not null,
  status           public.financial_status not null default 'confirmed',
  paid_on          date not null,

  -- Reference externe : numero de transaction mobile money, bordereau.
  external_reference text,

  reverses_payment_id uuid references public.payments (id),

  operation_id     uuid not null,
  device_id        text,

  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now(),
  created_by       uuid references auth.users (id),
  updated_by       uuid references auth.users (id),
  version          integer not null default 1,

  constraint payments_sale_fkey
    foreign key (sale_id, organization_id, currency)
    references public.sales (id, organization_id, currency) on delete restrict,

  constraint payments_operation_unique
    unique (organization_id, operation_id)
);

alter table public.payments enable row level security;
alter table public.payments force row level security;

create trigger payments_bump_version
  before update on public.payments
  for each row execute function app.bump_version();

create index payments_sale_idx
  on public.payments (organization_id, sale_id);

create index payments_date_idx
  on public.payments (organization_id, paid_on desc);

comment on table public.payments is
  'Reglement client d''une vente. La devise est verrouillee sur celle de la vente par cle etrangere.';


-- =====================================================================
-- attachments : justificatifs
--
-- docs/finance-billing.md : un justificatif est rattache a l'operation
-- qu'il justifie, avec son auteur et son horodatage. Aucun fichier public
-- par defaut : seul le chemin Storage est stocke, l'acces passe par une
-- URL signee et temporaire.
-- =====================================================================

create table public.attachments (
  id              uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations (id) on delete cascade,

  expense_id      uuid,
  sale_id         uuid,

  storage_path    text not null unique,
  file_name       text not null,
  mime_type       text,
  size_bytes      bigint check (size_bytes >= 0),

  operation_id    uuid not null,
  created_at      timestamptz not null default now(),
  created_by      uuid references auth.users (id),

  constraint attachments_expense_fkey
    foreign key (expense_id, organization_id)
    references public.expenses (id, organization_id) on delete cascade,

  constraint attachments_sale_fkey
    foreign key (sale_id, organization_id)
    references public.sales (id, organization_id) on delete cascade,

  constraint attachments_operation_unique
    unique (organization_id, operation_id),

  -- Un justificatif justifie exactement une operation.
  constraint attachments_exactly_one_target
    check ((expense_id is not null)::int + (sale_id is not null)::int = 1)
);

alter table public.attachments enable row level security;
alter table public.attachments force row level security;

create index attachments_expense_idx
  on public.attachments (organization_id, expense_id)
  where expense_id is not null;

create index attachments_sale_idx
  on public.attachments (organization_id, sale_id)
  where sale_id is not null;

comment on table public.attachments is
  'Justificatif rattache a une depense ou a une vente. Le fichier vit dans Storage, jamais en base.';
comment on column public.attachments.storage_path is
  'Chemin dans Supabase Storage. Aucun bucket public : acces par URL signee et temporaire.';


-- =====================================================================
-- Creances
--
-- Reste du : montant d'une vente confirmee moins ses paiements confirmes.
-- Les ventes annulees ou contre-passees sont exclues.
-- =====================================================================

create view public.sale_balances
with (security_invoker = true)
as
select
  s.organization_id,
  s.farm_id,
  s.id as sale_id,
  s.occurred_on,
  s.customer_name,
  s.currency,
  s.total_amount,
  coalesce(p.paid_amount, 0) as paid_amount,
  s.total_amount - coalesce(p.paid_amount, 0) as outstanding_amount
from public.sales s
left join lateral (
  select sum(pay.amount) as paid_amount
  from public.payments pay
  where pay.sale_id = s.id
    and pay.status = 'confirmed'
) p on true
where s.status = 'confirmed';

comment on view public.sale_balances is
  'Creances clients. Calculees depuis les ventes et paiements confirmes, jamais stockees.';
