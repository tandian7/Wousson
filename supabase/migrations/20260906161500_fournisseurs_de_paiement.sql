-- =====================================================================
-- Trois fournisseurs derriere un seul contrat (ADR-019)
--
-- Le produit savait refuser l'ecriture a une organisation echue depuis le
-- 1er septembre. Il ne savait pas encaisser : `subscriptions` n'a aucune
-- policy d'ecriture -- c'est voulu -- et le seul chemin,
-- `set_subscription`, est reserve a l'equipe Wousson. Un client suspendu
-- n'avait aucun geste a faire dans l'application pour repartir.
--
-- Le cœur ne connait que cinq valeurs neutres : fournisseur, identifiant
-- d'evenement, reference, montant, devise. Ce qui est propre a Stripe,
-- PayPal ou Orange Money vit dans une Edge Function, jamais ici.
-- =====================================================================


-- =====================================================================
-- 1. Statuts internes
--
-- Independants de ceux des fournisseurs. `checkout.session.completed`,
-- `PAYMENT.CAPTURE.COMPLETED` et `SUCCESSFUL` designent le meme fait ; la
-- traduction est le travail de l'adaptateur, pas du domaine.
-- =====================================================================

create type public.payment_status as enum (
  'pending',      -- reference remise, argent pas encore vu
  'processing',   -- le fournisseur a pris la main
  'succeeded',
  'failed',
  'cancelled',    -- abandonne, par le client ou par le fournisseur
  'refunded',
  'expired'       -- la reference a vecu plus longtemps que sa validite
);


-- =====================================================================
-- 2. Le registre des fournisseurs
--
-- La liste etait une contrainte `check`, DUPLIQUEE sur `subscriptions` et
-- `subscription_events`. Ajouter PayPal demandait de modifier deux
-- contraintes en restant coherent, et rien ne l'aurait verifie.
--
-- Une table porte en plus ce que le domaine doit savoir sans lire de
-- documentation d'API : les devises acceptees, et s'il y a une page de
-- paiement a ouvrir. C'est ce qui permet a `start_subscription_checkout`
-- de refuser PayPal en GNF sans jamais nommer PayPal.
--
-- GLOBALE, SANS `organization_id`, comme `plans` : ce n'est pas une donnee
-- de client mais l'offre de Wousson.
-- =====================================================================

create table public.payment_providers (
  code                  text primary key
                          check (code ~ '^[a-z][a-z0-9_]{1,30}$'),
  label                 text not null,

  kind                  text not null default 'mobile_money'
                          check (kind in ('mobile_money', 'card', 'wallet', 'offline')),

  -- Devises que le fournisseur sait debiter. Moitie de la regle de
  -- tarification ; l'autre moitie est `plan_prices`.
  currencies            public.currency_code[] not null
                          check (cardinality(currencies) > 0),

  -- Rend-il une page de paiement a ouvrir ? Faux signifie que le client
  -- part avec une reference et compose lui-meme.
  hosted_checkout       boolean not null default false,
  supports_refund       boolean not null default false,

  -- Sait-il porter l'abonnement lui-meme (Stripe Billing, PayPal
  -- Subscriptions) ? Personne ne le lit encore : un renouvellement est un
  -- reglement ponctuel qui etend la periode. La colonne existe pour que le
  -- jour ou l'un d'eux pilote le cycle ne soit pas une migration de plus.
  supports_provider_subscription boolean not null default false,

  -- Propose au client dans l'application. `manual` et `bank_transfer` ne
  -- le sont pas : ce sont des chemins de l'equipe Wousson.
  is_client_selectable  boolean not null default false,
  is_active             boolean not null default true,
  sort_order            integer not null default 0,

  created_at            timestamptz not null default now(),
  updated_at            timestamptz not null default now()
);

alter table public.payment_providers enable row level security;
alter table public.payment_providers force row level security;

create trigger payment_providers_touch
  before update on public.payment_providers
  for each row execute function app.set_updated_at();

comment on table public.payment_providers is
  'Moyens de paiement connus. Un fournisseur s ajoute par une ligne et un adaptateur, jamais par une migration de contrainte.';
comment on column public.payment_providers.currencies is
  'Devises debitables. Croisees avec plan_prices pour arreter le montant cote serveur.';
comment on column public.payment_providers.hosted_checkout is
  'Faux : le client part avec une reference et compose lui-meme. Le rail marche sans API sortante.';


insert into public.payment_providers
  (code, label, kind, currencies, hosted_checkout, supports_refund,
   supports_provider_subscription, is_client_selectable, is_active, sort_order)
values
  ('orange_money', 'Orange Money', 'mobile_money',
   array['GNF', 'XOF']::public.currency_code[], true, false, false, true, true, 1),

  ('paypal', 'PayPal', 'wallet',
   array['EUR', 'USD']::public.currency_code[], true, true, true, true, true, 2),

  ('stripe', 'Carte bancaire', 'card',
   array['EUR', 'USD']::public.currency_code[], true, true, true, true, true, 3),

  -- Presents pour l'histoire deja ecrite et pour le jour ou un adaptateur
  -- arrive. Non proposes : sans adaptateur, un bouton menerait a rien.
  ('mtn_money', 'MTN MoMo', 'mobile_money',
   array['GNF', 'XOF']::public.currency_code[], false, false, false, false, false, 4),
  ('wave', 'Wave', 'mobile_money',
   array['XOF']::public.currency_code[], false, false, false, false, false, 5),
  ('mobile_money', 'Mobile money', 'mobile_money',
   array['GNF', 'XOF']::public.currency_code[], false, false, false, false, false, 6),
  ('bank_transfer', 'Virement bancaire', 'offline',
   array['GNF', 'EUR', 'USD']::public.currency_code[], false, false, false, false, true, 7),
  ('manual', 'Reglement recu par Wousson', 'offline',
   array['GNF', 'EUR', 'USD']::public.currency_code[], false, false, false, false, true, 8);


-- ---------------------------------------------------------------------
-- La contrainte de verification cede la place a une cle etrangere
--
-- Meme intention, meme cout de lecture, mais une seule liste et un seul
-- endroit ou l'allonger.
-- ---------------------------------------------------------------------
alter table public.subscriptions
  drop constraint subscriptions_provider_known,
  add constraint subscriptions_provider_fk
    foreign key (provider) references public.payment_providers (code)
    on update cascade on delete restrict;

alter table public.subscription_events
  drop constraint subscription_events_provider_known,
  add constraint subscription_events_provider_fk
    foreign key (provider) references public.payment_providers (code)
    on update cascade on delete restrict;


-- =====================================================================
-- 3. Le prix vit par devise
--
-- NI STRIPE NI PAYPAL NE FACTURENT EN GNF. PayPal ne connait pas la
-- devise ; Stripe ne l'accepte que d'un compte hors zone. Le seul plan
-- existant vaut 150 000 GNF : un prix unique par plan rendrait donc deux
-- fournisseurs sur trois inutilisables.
--
-- `plans.price_amount` RESTE le prix de reference, celui qu'on affiche et
-- que `set_subscription` inscrit dans le journal. Ce qui est reellement
-- debite se lit ici.
-- =====================================================================

create table public.plan_prices (
  id               uuid primary key default gen_random_uuid(),
  plan_id          uuid not null references public.plans (id) on delete cascade,

  currency         public.currency_code not null,
  billing_interval public.billing_interval not null,
  amount           numeric(14, 2) not null check (amount >= 0),

  is_active        boolean not null default true,

  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now(),

  constraint plan_prices_unique unique (plan_id, currency, billing_interval)
);

alter table public.plan_prices enable row level security;
alter table public.plan_prices force row level security;

create trigger plan_prices_touch
  before update on public.plan_prices
  for each row execute function app.set_updated_at();

create index plan_prices_lookup_idx
  on public.plan_prices (plan_id, billing_interval, currency)
  where is_active;

comment on table public.plan_prices is
  'Ce qui est reellement debite, par devise. plans.price_amount reste le prix de reference affiche.';


-- Le tarif de reference devient le premier tarif reel. AUCUN PRIX INVENTE :
-- publier un montant en euros est une decision commerciale, pas une
-- migration. Tant qu'aucune ligne EUR n'existe, PayPal et Stripe sont
-- refuses A LA CREATION DE L'INTENTION, avec un message qui le dit --
-- plutot qu'a la page du fournisseur, ou personne ne saurait pourquoi.
insert into public.plan_prices (plan_id, currency, billing_interval, amount)
select p.id, p.currency, p.billing_interval, p.price_amount
from public.plans p
on conflict (plan_id, currency, billing_interval) do nothing;


-- =====================================================================
-- 4. Le paiement, du premier clic au reglement
--
-- UNE INTENTION EST UN PAIEMENT, a l'etat `pending`. Deux tables se
-- seraient recopiees.
--
-- `public.payments` etait pris : c'est l'encaissement d'une vente d'œufs
-- par la ferme, une tout autre question.
--
-- ECRITE PAR DES FONCTIONS `security definer`, ET PAR ELLES SEULES, comme
-- `subscriptions` : aucun montant n'est decide par le client.
-- =====================================================================

create table public.subscription_payments (
  id                   uuid primary key default gen_random_uuid(),
  organization_id      uuid not null references public.organizations (id) on delete cascade,
  subscription_id      uuid references public.subscriptions (id) on delete set null,
  plan_id              uuid not null references public.plans (id) on delete restrict,

  provider             text not null references public.payment_providers (code)
                         on update cascade on delete restrict,

  -- La reference que le client fait voyager avec son argent (ADR-018).
  reference            text not null unique
                         check (reference ~ '^WSN-[2-9A-HJ-NP-Z]{6}$'),

  payment_type         text not null default 'subscription_initial'
                         check (payment_type in (
                           'subscription_initial',
                           'subscription_renewal'
                         )),

  status               public.payment_status not null default 'pending',

  -- ARRETES PAR LE SERVEUR. Le client n'envoie ni l'un ni l'autre et n'a
  -- aucun moyen de les proposer : il nomme un plan et un fournisseur.
  amount               numeric(14, 2) not null check (amount >= 0),
  currency             public.currency_code not null,
  billing_interval     public.billing_interval not null,

  provider_payment_id  text,
  checkout_url         text,

  -- Remise au fournisseur quand il accepte une cle d'idempotence.
  idempotency_key      text not null default gen_random_uuid()::text,

  metadata             jsonb not null default '{}'::jsonb,
  failure_reason       text,

  expires_at           timestamptz not null,
  settled_at           timestamptz,

  created_by           uuid references auth.users (id) on delete set null,
  created_at           timestamptz not null default now(),
  updated_at           timestamptz not null default now(),
  version              integer not null default 1,

  -- `settled_at` DIT QUE L'ARGENT EST ARRIVE, pas qu'il est encore la. Un
  -- remboursement le laisse pose : c'est la date que le client cite quand
  -- il conteste, et l'effacer perdrait le reglement d'origine.
  constraint subscription_payments_settled_consistency
    check ((status in ('succeeded', 'refunded')) = (settled_at is not null))
);

alter table public.subscription_payments enable row level security;
alter table public.subscription_payments force row level security;

create trigger subscription_payments_bump_version
  before update on public.subscription_payments
  for each row execute function app.bump_version();

-- Un paiement fournisseur ne designe qu'une ligne.
create unique index subscription_payments_provider_ref_idx
  on public.subscription_payments (provider, provider_payment_id)
  where provider_payment_id is not null;

create index subscription_payments_organization_idx
  on public.subscription_payments (organization_id, created_at desc);

-- Sert la reprise d'une intention valide, et la peremption.
create index subscription_payments_open_idx
  on public.subscription_payments (organization_id, provider, status, expires_at)
  where status in ('pending', 'processing');

comment on table public.subscription_payments is
  'Reglements d abonnement, de l intention au reglement. Distincte de public.payments, qui porte les encaissements de ventes de la ferme.';
comment on column public.subscription_payments.amount is
  'Arrete par le serveur depuis plan_prices. Le client ne propose jamais de montant.';


-- ---------------------------------------------------------------------
-- Le journal relie l'evenement au paiement
-- ---------------------------------------------------------------------
alter table public.subscription_events
  add column payment_id uuid references public.subscription_payments (id)
    on delete set null;

create index subscription_events_payment_idx
  on public.subscription_events (payment_id)
  where payment_id is not null;

-- `refunded` et `payment_cancelled` manquaient. Sans eux, un remboursement
-- et un abandon se seraient ecrits en `payment_failed`, ce qui ne dit pas
-- la meme chose a qui relit six mois plus tard.
alter table public.subscription_events
  drop constraint subscription_events_event_type_check,
  add constraint subscription_events_event_type_check
    check (event_type in (
      'created', 'trial_started', 'trial_ended',
      'activated', 'renewed', 'plan_changed',
      'payment_succeeded', 'payment_failed', 'payment_cancelled',
      'refunded',
      'past_due', 'cancelled', 'expired'
    ));


-- ---------------------------------------------------------------------
-- La resiliation demandee par le client ne coupe rien
--
-- Elle laisse la periode payee aller a son terme. Couper le jour du clic
-- reviendrait a garder l'argent d'un mois entame et a fermer la porte.
-- Resilier immediatement reste un geste de l'equipe Wousson.
-- ---------------------------------------------------------------------
alter table public.subscriptions
  add column cancel_at_period_end boolean not null default false;

comment on column public.subscriptions.cancel_at_period_end is
  'Le client a demande a ne pas renouveler. La periode en cours va a son terme.';


-- =====================================================================
-- 5. La reference
--
-- Alphabet sans O, I, 0 ni 1 : une reference se dicte au telephone, et
-- `0`/`O` s'y confondent. Six caracteres sur trente-deux -- un milliard de
-- combinaisons pour quelques milliers de references vivantes.
-- =====================================================================

create or replace function app.new_payment_reference()
returns text
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_alphabet constant text := '23456789ABCDEFGHJKLMNPQRSTUVWXYZ';
  v_candidat text;
begin
  for _ in 1..20 loop
    v_candidat := 'WSN-';
    for _ in 1..6 loop
      v_candidat := v_candidat ||
        substr(v_alphabet, 1 + floor(random() * length(v_alphabet))::int, 1);
    end loop;

    if not exists (
      select 1 from public.subscription_payments where reference = v_candidat
    ) then
      return v_candidat;
    end if;
  end loop;

  -- Vingt echecs d'affilee signifient que l'espace est sature, pas qu'on a
  -- eu de la malchance. Echouer bruyamment vaut mieux que boucler.
  raise exception 'impossible de tirer une reference de paiement libre'
    using errcode = '53400';
end;
$fn$;

revoke all on function app.new_payment_reference() from public, anon, authenticated;


-- =====================================================================
-- 6. Ouvrir une intention de reglement
--
-- LE CLIENT NOMME UN PLAN ET UN FOURNISSEUR. Rien d'autre. Le montant, la
-- devise et l'echeance sont arretes ici.
--
-- APPEL REPETE : MEME REFERENCE. Sans cela, un client qui appuie deux fois
-- obtient deux references, paie contre l'une, et l'autre reste en attente
-- pour toujours.
--
-- PAS DE VERROU D'ABONNEMENT ECHU sur cette table, et c'est l'exception
-- qui rend le rail utile : une organisation suspendue doit pouvoir
-- demander sa reference, sinon elle est enfermee dehors.
-- =====================================================================

create or replace function public.start_subscription_checkout(
  p_plan_code       text,
  p_provider        text,
  p_organization_id uuid default null
)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_org       uuid;
  v_provider  public.payment_providers%rowtype;
  v_plan      public.plans%rowtype;
  v_prix      public.plan_prices%rowtype;
  v_ouvert    public.subscription_payments%rowtype;
  v_sub       public.subscriptions%rowtype;
  v_type      text;
  v_paiement  public.subscription_payments%rowtype;
begin
  -- --- Qui, et pour quelle organisation -------------------------------
  --
  -- Le responsable, et lui seul (`billing.pay`). Le gestionnaire tient les
  -- comptes de la ferme, pas l'abonnement de l'organisation.
  if p_organization_id is not null then
    v_org := p_organization_id;
  else
    select om.organization_id into v_org
    from public.organization_members om
    where om.user_id = (select auth.uid())
      and om.status = 'active'
      and om.role = 'farm_manager'
    limit 1;
  end if;

  if v_org is null
     or not app.has_org_role(v_org, array['farm_manager']::public.org_role[])
  then
    raise exception 'reserve au responsable de l organisation'
      using errcode = '42501';
  end if;

  -- --- Le fournisseur --------------------------------------------------
  select * into v_provider
  from public.payment_providers
  where code = p_provider and is_active and is_client_selectable;

  if not found then
    raise exception 'moyen de paiement indisponible : %', p_provider
      using errcode = '22023';
  end if;

  -- --- Le plan et son tarif --------------------------------------------
  select * into v_plan from public.plans where code = p_plan_code and is_active;
  if not found then
    raise exception 'offre inconnue : %', p_plan_code
      using errcode = '22023';
  end if;

  -- LA DEVISE EST DEDUITE, jamais recue : l'intersection entre ce que le
  -- fournisseur debite et ce que le plan publie. L'ordre du tableau du
  -- fournisseur fait la preference.
  select pp.* into v_prix
  from public.plan_prices pp
  where pp.plan_id = v_plan.id
    and pp.is_active
    and pp.billing_interval = v_plan.billing_interval
    and pp.currency = any (v_provider.currencies)
  order by array_position(v_provider.currencies, pp.currency)
  limit 1;

  if not found then
    raise exception
      '% ne regle pas en %. Aucun tarif n est publie dans une devise qu il accepte.',
      v_provider.label, v_plan.currency
      using errcode = '22023';
  end if;

  -- --- Une intention valide existe deja : on rend la meme --------------
  select * into v_ouvert
  from public.subscription_payments
  where organization_id = v_org
    and provider = v_provider.code
    and plan_id = v_plan.id
    and status in ('pending', 'processing')
    and expires_at > now()
  order by created_at desc
  limit 1;

  if found then
    return jsonb_build_object(
      'payment_id',      v_ouvert.id,
      'organization_id', v_ouvert.organization_id,
      'reference',       v_ouvert.reference,
      'provider',        v_ouvert.provider,
      'amount',          v_ouvert.amount,
      'currency',        v_ouvert.currency,
      'checkout_url',    v_ouvert.checkout_url,
      'hosted_checkout', v_provider.hosted_checkout,
      'idempotency_key', v_ouvert.idempotency_key,
      'expires_at',      v_ouvert.expires_at,
      'plan_name',       v_plan.name,
      'reused',          true
    );
  end if;

  select * into v_sub
  from public.subscriptions
  where organization_id = v_org;

  v_type := case
    when v_sub.id is null then 'subscription_initial'
    else 'subscription_renewal'
  end;

  -- SEPT JOURS. Le temps d'aller chez un agent Orange Money, ce qui ne se
  -- fait pas toujours le jour meme. Au-dela, le tarif pourrait avoir
  -- change sous la reference.
  insert into public.subscription_payments
    (organization_id, subscription_id, plan_id, provider, reference,
     payment_type, status, amount, currency, billing_interval,
     expires_at, created_by, metadata)
  values
    (v_org, v_sub.id, v_plan.id, v_provider.code, app.new_payment_reference(),
     v_type, 'pending', v_prix.amount, v_prix.currency, v_prix.billing_interval,
     now() + interval '7 days', (select auth.uid()),
     jsonb_build_object('plan_code', v_plan.code))
  returning * into v_paiement;

  return jsonb_build_object(
    'payment_id',      v_paiement.id,
    'organization_id', v_paiement.organization_id,
    'reference',       v_paiement.reference,
    'provider',        v_paiement.provider,
    'amount',          v_paiement.amount,
    'currency',        v_paiement.currency,
    'checkout_url',    null,
    'hosted_checkout', v_provider.hosted_checkout,
    'idempotency_key', v_paiement.idempotency_key,
    'expires_at',      v_paiement.expires_at,
    'plan_name',       v_plan.name,
    'reused',          false
  );
end;
$fn$;

comment on function public.start_subscription_checkout(text, text, uuid) is
  'Ouvre une intention de reglement et rend une reference. N ouvre aucun droit. Un appel repete rend la meme reference.';

revoke all on function public.start_subscription_checkout(text, text, uuid)
  from public, anon;
grant execute on function public.start_subscription_checkout(text, text, uuid)
  to authenticated;


-- =====================================================================
-- 7. Abandonner une intention
--
-- Un reglement abouti ne s'annule pas : c'est un remboursement, et il
-- passe par le fournisseur.
-- =====================================================================

create or replace function public.cancel_subscription_checkout(
  p_reference text
)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_paiement public.subscription_payments%rowtype;
begin
  select * into v_paiement
  from public.subscription_payments
  where reference = p_reference
  for update;

  if not found then
    raise exception 'reference inconnue' using errcode = '22023';
  end if;

  if not app.has_org_role(
       v_paiement.organization_id,
       array['farm_manager']::public.org_role[]
     ) then
    raise exception 'reserve au responsable de l organisation'
      using errcode = '42501';
  end if;

  if v_paiement.status <> 'pending' then
    raise exception 'ce reglement n est plus annulable' using errcode = '22023';
  end if;

  update public.subscription_payments
  set status = 'cancelled', updated_at = now()
  where id = v_paiement.id;

  insert into public.subscription_events
    (organization_id, subscription_id, payment_id, event_type, provider,
     amount, currency, payload)
  values
    (v_paiement.organization_id, v_paiement.subscription_id, v_paiement.id,
     'payment_cancelled', v_paiement.provider, v_paiement.amount,
     v_paiement.currency,
     jsonb_build_object('reference', v_paiement.reference, 'by', 'client'));

  return jsonb_build_object(
    'reference', v_paiement.reference,
    'status',    'cancelled'
  );
end;
$fn$;

comment on function public.cancel_subscription_checkout(text) is
  'Abandonne une intention non reglee. Un reglement abouti se rembourse, il ne s annule pas.';

revoke all on function public.cancel_subscription_checkout(text) from public, anon;
grant execute on function public.cancel_subscription_checkout(text) to authenticated;


-- =====================================================================
-- 8. Ne pas renouveler
--
-- Pose un drapeau. Ne coupe rien : la periode payee va a son terme.
-- =====================================================================

create or replace function public.request_subscription_cancellation(
  p_cancel          boolean default true,
  p_organization_id uuid default null
)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_org uuid;
  v_sub public.subscriptions%rowtype;
begin
  v_org := coalesce(p_organization_id, (
    select om.organization_id
    from public.organization_members om
    where om.user_id = (select auth.uid())
      and om.status = 'active'
      and om.role = 'farm_manager'
    limit 1
  ));

  if v_org is null
     or not app.has_org_role(v_org, array['farm_manager']::public.org_role[])
  then
    raise exception 'reserve au responsable de l organisation'
      using errcode = '42501';
  end if;

  update public.subscriptions
  set cancel_at_period_end = p_cancel, updated_at = now()
  where organization_id = v_org
  returning * into v_sub;

  if not found then
    raise exception 'aucun abonnement a resilier' using errcode = '22023';
  end if;

  return jsonb_build_object(
    'cancel_at_period_end', v_sub.cancel_at_period_end,
    'current_period_end',   v_sub.current_period_end
  );
end;
$fn$;

comment on function public.request_subscription_cancellation(boolean, uuid) is
  'Demande de non-renouvellement. La periode en cours n est pas touchee.';

revoke all on function public.request_subscription_cancellation(boolean, uuid)
  from public, anon;
grant execute on function public.request_subscription_cancellation(boolean, uuid)
  to authenticated;


-- =====================================================================
-- 9. Ce que l'adaptateur rapporte de sa page de paiement
--
-- `payments-checkout` a cree la session chez le fournisseur ; il en
-- rapporte une adresse et un identifiant. Il n'a pas le droit de toucher
-- au montant : c'est tout l'objet de cette fonction etroite.
-- =====================================================================

create or replace function public.attach_provider_checkout(
  p_reference           text,
  p_provider_payment_id text,
  p_checkout_url        text default null
)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_paiement public.subscription_payments%rowtype;
begin
  update public.subscription_payments
  set provider_payment_id = coalesce(p_provider_payment_id, provider_payment_id),
      checkout_url        = coalesce(p_checkout_url, checkout_url),
      updated_at          = now()
  where reference = p_reference
    and status in ('pending', 'processing')
  returning * into v_paiement;

  if not found then
    raise exception 'reference inconnue ou deja reglee' using errcode = '22023';
  end if;

  return jsonb_build_object(
    'reference',    v_paiement.reference,
    'checkout_url', v_paiement.checkout_url
  );
end;
$fn$;

comment on function public.attach_provider_checkout(text, text, text) is
  'Enregistre la session creee chez le fournisseur. Ne touche ni au montant ni au statut.';

revoke all on function public.attach_provider_checkout(text, text, text)
  from public, anon, authenticated;
grant execute on function public.attach_provider_checkout(text, text, text)
  to service_role;


-- =====================================================================
-- 10. Le reglement
--
-- POINT D'ENTREE UNIQUE ET NEUTRE (ADR-018). Elle ne connait ni Stripe ni
-- Orange Money : un nom de fournisseur, un identifiant d'evenement, une
-- reference, un montant, une devise.
--
-- RESERVEE A `service_role`. Un client authentifie qui l'appellerait est
-- refuse par le droit d'execution, pas par une condition dans le corps.
--
-- ELLE NE LEVE PAS D'EXCEPTION SUR UN REFUS METIER. Un webhook doit
-- pouvoir repondre 200 a un evenement qu'il a compris et refuse, sans quoi
-- le fournisseur reessaie indefiniment. `applied` et `reason` disent quoi.
-- =====================================================================

create or replace function public.settle_subscription_payment(
  p_provider            text,
  p_provider_event_id   text,
  p_reference           text,
  p_provider_payment_id text default null,
  p_amount              numeric default null,
  p_currency            public.currency_code default null,
  p_payload             jsonb default '{}'::jsonb
)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_paiement public.subscription_payments%rowtype;
  v_sub      public.subscriptions%rowtype;
  v_apres    public.subscriptions%rowtype;
  v_debut    timestamptz;
  v_fin      timestamptz;
  v_echec    text;
begin
  -- --- 1. Idempotence d'abord ------------------------------------------
  --
  -- Un evenement deja applique ressort sans rien prolonger et SANS ERREUR,
  -- pour que le fournisseur cesse de reessayer. Le garde reel est l'index
  -- unique `subscription_events (provider, provider_event_id)` : c'est
  -- PostgreSQL qui tranche entre deux livraisons simultanees, pas ce test.
  if p_provider_event_id is not null and exists (
    select 1 from public.subscription_events
    where provider = p_provider and provider_event_id = p_provider_event_id
  ) then
    return jsonb_build_object('applied', false, 'reason', 'already_applied');
  end if;

  -- --- 2. La reference designe l'organisation --------------------------
  --
  -- C'est la difference de fond avec une carte : un versement Orange Money
  -- arrive avec un numero d'appelant, et un numero n'est pas une identite.
  select * into v_paiement
  from public.subscription_payments
  where reference = p_reference
  for update;

  if not found then
    return jsonb_build_object('applied', false, 'reason', 'unknown_reference');
  end if;

  if v_paiement.provider <> p_provider then
    return jsonb_build_object('applied', false, 'reason', 'provider_mismatch');
  end if;

  -- Apres la liberation du verrou, la ligne est relue : c'est ici que la
  -- seconde d'entre deux livraisons concurrentes s'arrete.
  if v_paiement.status in ('succeeded', 'refunded') then
    return jsonb_build_object('applied', false, 'reason', 'already_settled');
  end if;

  -- --- 3. Devise et montant --------------------------------------------
  --
  -- LE MONTANT DE REFERENCE VIENT DE LA BASE, jamais de la charge utile.
  -- Un montant SUPERIEUR passe : on ne refuse pas de l'argent deja
  -- encaisse par l'operateur, et le refuser laisserait le client suspendu
  -- avec sa transaction aboutie.
  if p_currency is not null and p_currency <> v_paiement.currency then
    v_echec := 'currency_mismatch';
  elsif p_amount is not null and p_amount < v_paiement.amount then
    v_echec := 'amount_insufficient';
  end if;

  if v_echec is not null then
    update public.subscription_payments
    set status = 'failed', failure_reason = v_echec, updated_at = now()
    where id = v_paiement.id;

    insert into public.subscription_events
      (organization_id, subscription_id, payment_id, event_type, provider,
       provider_event_id, amount, currency, payload)
    values
      (v_paiement.organization_id, v_paiement.subscription_id, v_paiement.id,
       'payment_failed', p_provider, p_provider_event_id,
       p_amount, coalesce(p_currency, v_paiement.currency),
       p_payload || jsonb_build_object('reason', v_echec,
                                       'expected_amount', v_paiement.amount,
                                       'expected_currency', v_paiement.currency));

    return jsonb_build_object('applied', false, 'reason', v_echec);
  end if;

  -- --- 4. La periode s'etend --------------------------------------------
  --
  -- Depuis `greatest(now(), current_period_end)` : payer en avance ne perd
  -- pas les jours restants, et payer avec trois mois de retard ne les
  -- rattrape pas.
  select * into v_sub
  from public.subscriptions
  where organization_id = v_paiement.organization_id
  for update;

  v_debut := greatest(now(), coalesce(v_sub.current_period_end, now()));
  v_fin := v_debut + case v_paiement.billing_interval
                       when 'month' then interval '1 month'
                       else interval '1 year'
                     end;

  insert into public.subscriptions
    (organization_id, plan_id, status, current_period_start,
     current_period_end, cancelled_at, cancel_at_period_end,
     provider, provider_subscription_id)
  values
    (v_paiement.organization_id, v_paiement.plan_id, 'active', now(),
     v_fin, null, false, p_provider, null)
  on conflict (organization_id) do update
    set plan_id = excluded.plan_id,
        status = 'active',
        -- La periode COURANTE ne se reecrit pas a chaque prolongation :
        -- sans cela, « client depuis » repartirait de zero a chaque
        -- reglement.
        current_period_start = coalesce(
          public.subscriptions.current_period_start,
          excluded.current_period_start),
        current_period_end = excluded.current_period_end,
        cancelled_at = null,
        -- Payer apres avoir demande a ne pas renouveler EST un
        -- renouvellement. Laisser le drapeau leve resilierait un
        -- abonnement qui vient d'etre paye.
        cancel_at_period_end = false,
        provider = excluded.provider,
        updated_at = now()
  returning * into v_apres;

  update public.subscription_payments
  set status = 'succeeded',
      settled_at = now(),
      subscription_id = v_apres.id,
      provider_payment_id = coalesce(p_provider_payment_id, provider_payment_id),
      failure_reason = null,
      updated_at = now()
  where id = v_paiement.id;

  -- --- 5. La trace, en dernier ------------------------------------------
  --
  -- ECRITE APRES LES DEUX MISES A JOUR, ET SANS RATTRAPAGE D'ERREUR. Si
  -- l'index unique refuse -- deux livraisons du meme evenement ont franchi
  -- l'etape 1 en meme temps -- toute la transaction est annulee, et le
  -- rejeu du fournisseur ressort `already_applied`. Un `on conflict do
  -- nothing` aurait laisse la prolongation sans son evenement.
  insert into public.subscription_events
    (organization_id, subscription_id, payment_id, event_type, provider,
     provider_event_id, amount, currency, payload)
  values
    (v_paiement.organization_id, v_apres.id, v_paiement.id,
     'payment_succeeded', p_provider, p_provider_event_id,
     v_paiement.amount, v_paiement.currency,
     p_payload || jsonb_build_object('reference', v_paiement.reference));

  insert into public.subscription_events
    (organization_id, subscription_id, payment_id, event_type, provider,
     amount, currency, payload)
  values
    (v_paiement.organization_id, v_apres.id, v_paiement.id,
     case when v_paiement.payment_type = 'subscription_initial'
          then 'activated' else 'renewed' end,
     p_provider, v_paiement.amount, v_paiement.currency,
     jsonb_build_object('period_end', v_fin));

  return jsonb_build_object(
    'applied',            true,
    'organization_id',    v_paiement.organization_id,
    'subscription_id',    v_apres.id,
    'payment_id',         v_paiement.id,
    'current_period_end', v_fin
  );
end;
$fn$;

comment on function public.settle_subscription_payment(text, text, text, text, numeric, public.currency_code, jsonb) is
  'Point d entree neutre du reglement. Idempotente, reservee a service_role. Ne connait aucun fournisseur.';

revoke all on function public.settle_subscription_payment(text, text, text, text, numeric, public.currency_code, jsonb)
  from public, anon, authenticated;
grant execute on function public.settle_subscription_payment(text, text, text, text, numeric, public.currency_code, jsonb)
  to service_role;


-- =====================================================================
-- 11. L'echec, l'abandon, la peremption
--
-- Un fournisseur annonce aussi ce qui n'a pas abouti. Sans ce chemin, une
-- intention refusee resterait `pending` jusqu'a son expiration, et le
-- client verrait « en attente » devant un paiement que sa banque a refuse.
-- =====================================================================

create or replace function public.fail_subscription_payment(
  p_provider          text,
  p_provider_event_id text,
  p_reference         text,
  p_status            public.payment_status default 'failed',
  p_reason            text default null,
  p_payload           jsonb default '{}'::jsonb
)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_paiement public.subscription_payments%rowtype;
begin
  if p_status not in ('failed', 'cancelled', 'expired', 'processing') then
    raise exception 'statut d echec inattendu : %', p_status
      using errcode = '22023';
  end if;

  if p_provider_event_id is not null and exists (
    select 1 from public.subscription_events
    where provider = p_provider and provider_event_id = p_provider_event_id
  ) then
    return jsonb_build_object('applied', false, 'reason', 'already_applied');
  end if;

  select * into v_paiement
  from public.subscription_payments
  where reference = p_reference
  for update;

  if not found then
    return jsonb_build_object('applied', false, 'reason', 'unknown_reference');
  end if;

  -- UN ECHEC N'EFFACE JAMAIS UN REGLEMENT. Stripe envoie parfois un
  -- `payment_intent.payment_failed` apres une capture reussie sur une
  -- autre tentative de la meme session.
  if v_paiement.status in ('succeeded', 'refunded') then
    return jsonb_build_object('applied', false, 'reason', 'already_settled');
  end if;

  update public.subscription_payments
  set status = p_status,
      failure_reason = coalesce(p_reason, failure_reason),
      updated_at = now()
  where id = v_paiement.id;

  insert into public.subscription_events
    (organization_id, subscription_id, payment_id, event_type, provider,
     provider_event_id, amount, currency, payload)
  values
    (v_paiement.organization_id, v_paiement.subscription_id, v_paiement.id,
     case when p_status = 'cancelled' then 'payment_cancelled'
          else 'payment_failed' end,
     p_provider, p_provider_event_id,
     v_paiement.amount, v_paiement.currency,
     p_payload || jsonb_build_object('reason', p_reason, 'status', p_status));

  return jsonb_build_object('applied', true, 'status', p_status);
end;
$fn$;

comment on function public.fail_subscription_payment(text, text, text, public.payment_status, text, jsonb) is
  'Consigne un reglement qui n a pas abouti. N efface jamais un paiement deja reussi.';

revoke all on function public.fail_subscription_payment(text, text, text, public.payment_status, text, jsonb)
  from public, anon, authenticated;
grant execute on function public.fail_subscription_payment(text, text, text, public.payment_status, text, jsonb)
  to service_role;


-- =====================================================================
-- 12. Le remboursement
--
-- UN REMBOURSEMENT INTEGRAL FERME LA PERIODE. Sans cela, il suffirait de
-- payer, d'obtenir un an, puis de se faire rembourser pour garder l'acces.
-- La periode est ramenee a maintenant : le verrou d'abonnement echu prend
-- le relais, et les donnees restent consultables.
--
-- UN REMBOURSEMENT PARTIEL NE COUPE RIEN. Rendre trois jours ne justifie
-- pas de fermer la saisie ; l'ecart se regle par `set_subscription`.
-- =====================================================================

create or replace function public.refund_subscription_payment(
  p_provider          text,
  p_provider_event_id text,
  p_reference         text,
  p_amount            numeric default null,
  p_payload           jsonb default '{}'::jsonb
)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_paiement public.subscription_payments%rowtype;
  v_integral boolean;
begin
  if p_provider_event_id is not null and exists (
    select 1 from public.subscription_events
    where provider = p_provider and provider_event_id = p_provider_event_id
  ) then
    return jsonb_build_object('applied', false, 'reason', 'already_applied');
  end if;

  select * into v_paiement
  from public.subscription_payments
  where reference = p_reference
  for update;

  if not found then
    return jsonb_build_object('applied', false, 'reason', 'unknown_reference');
  end if;

  if v_paiement.status <> 'succeeded' then
    return jsonb_build_object('applied', false, 'reason', 'not_settled');
  end if;

  v_integral := p_amount is null or p_amount >= v_paiement.amount;

  -- `settled_at` RESTE POSE : l'argent a bien ete recu, puis rendu.
  -- L'effacer perdrait la date du reglement d'origine, celle que le client
  -- cite quand il conteste.
  update public.subscription_payments
  set status = 'refunded',
      failure_reason = case when v_integral then 'refunded_full'
                            else 'refunded_partial' end,
      updated_at = now()
  where id = v_paiement.id;

  if v_integral then
    update public.subscriptions
    set current_period_end = least(coalesce(current_period_end, now()), now()),
        updated_at = now()
    where organization_id = v_paiement.organization_id;
  end if;

  insert into public.subscription_events
    (organization_id, subscription_id, payment_id, event_type, provider,
     provider_event_id, amount, currency, payload)
  values
    (v_paiement.organization_id, v_paiement.subscription_id, v_paiement.id,
     'refunded', p_provider, p_provider_event_id,
     coalesce(p_amount, v_paiement.amount), v_paiement.currency,
     p_payload || jsonb_build_object('full', v_integral));

  return jsonb_build_object('applied', true, 'full_refund', v_integral);
end;
$fn$;

comment on function public.refund_subscription_payment(text, text, text, numeric, jsonb) is
  'Consigne un remboursement. Integral, il ferme la periode ; partiel, il ne coupe rien.';

revoke all on function public.refund_subscription_payment(text, text, text, numeric, jsonb)
  from public, anon, authenticated;
grant execute on function public.refund_subscription_payment(text, text, text, numeric, jsonb)
  to service_role;


-- =====================================================================
-- 13. Les references perimees
--
-- Une intention laissee ouverte empeche d'en creer une autre : la reprise
-- rend la meme reference tant qu'elle est valide. Sans peremption, un
-- client qui abandonne sans annuler resterait sept jours avec une
-- reference dont il ne veut plus.
-- =====================================================================

create or replace function public.expire_stale_checkouts()
returns integer
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_n integer;
begin
  update public.subscription_payments
  set status = 'expired', updated_at = now()
  where status in ('pending', 'processing')
    and expires_at <= now();

  get diagnostics v_n = row_count;
  return v_n;
end;
$fn$;

comment on function public.expire_stale_checkouts() is
  'Perime les intentions non reglees. Sans effet sur un abonnement.';

revoke all on function public.expire_stale_checkouts()
  from public, anon, authenticated;
grant execute on function public.expire_stale_checkouts() to service_role;


-- =====================================================================
-- 14. Ce que le client a le droit de lire
--
-- AUCUNE POLICY D'ECRITURE, nulle part. Les trois tables de ce fichier ne
-- sont ecrites que par des fonctions `security definer`. Un client qui
-- tenterait un `insert` direct sur `subscription_payments` -- avec le
-- montant de son choix -- n'est refuse par aucune condition : il l'est
-- parce qu'il n'existe rien pour l'autoriser.
-- =====================================================================

create policy payment_providers_select on public.payment_providers
  for select to authenticated
  using (is_active or app.is_platform_admin());

-- Le site public annonce les moyens de paiement acceptes.
create policy payment_providers_select_anon on public.payment_providers
  for select to anon
  using (is_active and is_client_selectable);

grant select on public.payment_providers to anon;


create policy plan_prices_select on public.plan_prices
  for select to authenticated
  using (
    app.is_platform_admin()
    or exists (
      select 1 from public.plans p
      where p.id = plan_id and p.is_active
    )
  );

create policy plan_prices_select_anon on public.plan_prices
  for select to anon
  using (
    is_active and exists (
      select 1 from public.plans p
      where p.id = plan_id and p.is_active
    )
  );

grant select on public.plan_prices to anon;


-- Le responsable seul. Le gestionnaire lit l'abonnement -- il tient les
-- comptes -- mais pas les reglements de l'organisation, qui portent la
-- reference avec laquelle on paie.
create policy subscription_payments_select on public.subscription_payments
  for select to authenticated
  using (
    app.has_org_role(organization_id, array['farm_manager']::public.org_role[])
    or app.is_platform_admin()
  );
