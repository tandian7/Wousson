-- =====================================================================
-- Abonnements : offres, abonnements, evenements.
--
-- docs/finance-billing.md :
--   Le frontend n'est jamais la source de verite du statut d'abonnement.
--   Les limites de plan sont controlees cote serveur.
--   Le domaine metier ne depend jamais directement des APIs Stripe.
--   Les webhooks sont authentifies, idempotents, journalises et rejouables.
-- =====================================================================

create type public.subscription_status as enum (
  'trialing',
  'active',
  'past_due',
  'cancelled',
  'expired'
);

create type public.billing_interval as enum (
  'month',
  'year'
);

-- Abstraction du fournisseur de paiement. Le domaine ne connait que cette
-- valeur ; aucune table ne porte de champ specifique a Stripe.
create type public.payment_provider as enum (
  'stripe',
  'mobile_money',
  'manual'          -- reglement hors ligne saisi par l'equipe Wousson
);


-- =====================================================================
-- plans
--
-- Catalogue global, volontairement SANS `organization_id` : ce n'est pas
-- une donnee de client mais l'offre commerciale de Wousson, identique
-- pour tous. C'est la seule table de ce schema dans ce cas.
-- =====================================================================

create table public.plans (
  id               uuid primary key default gen_random_uuid(),
  code             text not null unique check (code ~ '^[a-z0-9_]{2,40}$'),
  name             text not null,
  description      text,

  price_amount     numeric(14, 2) not null check (price_amount >= 0),
  currency         public.currency_code not null,
  billing_interval public.billing_interval not null,

  trial_days       integer not null default 0 check (trial_days >= 0),

  -- Limites du plan. `null` signifie « sans limite ». Elles sont
  -- appliquees cote serveur, jamais seulement masquees dans l'interface.
  max_farms        integer check (max_farms > 0),
  max_users        integer check (max_users > 0),
  max_flocks       integer check (max_flocks > 0),
  history_months   integer check (history_months > 0),

  is_active        boolean not null default true,
  sort_order       integer not null default 0,

  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now(),
  version          integer not null default 1
);

alter table public.plans enable row level security;
alter table public.plans force row level security;

create trigger plans_bump_version
  before update on public.plans
  for each row execute function app.bump_version();

comment on table public.plans is
  'Catalogue des offres. Table globale : aucune organization_id, ce n''est pas une donnee client.';
comment on column public.plans.max_farms is
  'Limite du plan. Null signifie sans limite. Appliquee cote serveur.';


-- =====================================================================
-- subscriptions
-- =====================================================================

create table public.subscriptions (
  id                       uuid primary key default gen_random_uuid(),
  organization_id          uuid not null references public.organizations (id) on delete cascade,
  plan_id                  uuid not null references public.plans (id) on delete restrict,

  status                   public.subscription_status not null,

  current_period_start     timestamptz,
  current_period_end       timestamptz,
  trial_ends_at            timestamptz,
  cancel_at                timestamptz,
  cancelled_at             timestamptz,

  -- Rattachement au fournisseur, garde volontairement generique.
  provider                 public.payment_provider not null default 'manual',
  provider_customer_id     text,
  provider_subscription_id text,

  created_at               timestamptz not null default now(),
  updated_at               timestamptz not null default now(),
  version                  integer not null default 1,

  -- Une organisation n'a qu'un abonnement courant. Un changement de plan
  -- modifie cette ligne et laisse une trace dans subscription_events.
  constraint subscriptions_one_per_organization unique (organization_id),

  constraint subscriptions_period_order
    check (current_period_end is null
        or current_period_start is null
        or current_period_end > current_period_start),

  constraint subscriptions_cancelled_consistency
    check (status <> 'cancelled' or cancelled_at is not null)
);

alter table public.subscriptions enable row level security;
alter table public.subscriptions force row level security;

create trigger subscriptions_bump_version
  before update on public.subscriptions
  for each row execute function app.bump_version();

create index subscriptions_status_idx
  on public.subscriptions (status, current_period_end);

-- Un abonnement fournisseur ne pointe que sur une organisation.
create unique index subscriptions_provider_ref_idx
  on public.subscriptions (provider, provider_subscription_id)
  where provider_subscription_id is not null;

comment on table public.subscriptions is
  'Abonnement courant d''une organisation. Statut determine par le backend, jamais par le client.';


-- =====================================================================
-- subscription_events
--
-- Journal complet du cycle de vie, y compris les paiements d'abonnement.
-- Sert a la fois d'audit et de garantie d'idempotence des webhooks.
-- =====================================================================

create table public.subscription_events (
  id                uuid primary key default gen_random_uuid(),
  organization_id   uuid not null references public.organizations (id) on delete cascade,
  subscription_id   uuid references public.subscriptions (id) on delete set null,

  event_type        text not null check (event_type in (
                      'created', 'trial_started', 'trial_ended',
                      'activated', 'renewed', 'plan_changed',
                      'payment_succeeded', 'payment_failed',
                      'past_due', 'cancelled', 'expired'
                    )),

  provider          public.payment_provider not null,

  -- Identifiant de l'evenement chez le fournisseur. C'est la cle
  -- d'idempotence des webhooks : un meme evenement rejoue par Stripe ou
  -- par un operateur mobile money viole l'unicite au lieu d'etre traite
  -- deux fois. Voir docs/finance-billing.md.
  provider_event_id text,

  amount            numeric(14, 2) check (amount >= 0),
  currency          public.currency_code,

  -- Charge utile brute recue du fournisseur, conservee pour pouvoir
  -- rejouer ou diagnostiquer un webhook.
  payload           jsonb,

  occurred_at       timestamptz not null default now(),
  created_at        timestamptz not null default now(),

  constraint subscription_events_amount_needs_currency
    check ((amount is null) = (currency is null))
);

alter table public.subscription_events enable row level security;
alter table public.subscription_events force row level security;

-- Idempotence des webhooks.
create unique index subscription_events_provider_event_idx
  on public.subscription_events (provider, provider_event_id)
  where provider_event_id is not null;

create index subscription_events_organization_idx
  on public.subscription_events (organization_id, occurred_at desc);

create index subscription_events_subscription_idx
  on public.subscription_events (subscription_id, occurred_at desc)
  where subscription_id is not null;

comment on table public.subscription_events is
  'Journal du cycle de vie des abonnements. Cle d''idempotence des webhooks fournisseur.';
comment on column public.subscription_events.payload is
  'Charge utile brute du fournisseur, conservee pour rejeu et diagnostic.';


-- =====================================================================
-- Etat d'abonnement lisible par le serveur
--
-- `security definer` : cette fonction doit pouvoir repondre meme lorsque
-- l'appelant n'a pas de droit de lecture sur `subscriptions`. Elle ne
-- retourne qu'un booleen, jamais de donnee.
-- =====================================================================

create or replace function app.organization_has_active_subscription(
  p_organization_id uuid
)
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
      and s.status in ('trialing', 'active')
      and (s.current_period_end is null or s.current_period_end > now())
  );
$fn$;

comment on function app.organization_has_active_subscription(uuid) is
  'Abonnement utilisable. Determine cote serveur : le client n''en est jamais la source de verite.';
