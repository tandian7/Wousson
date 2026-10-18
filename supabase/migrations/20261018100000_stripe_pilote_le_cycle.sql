-- Stripe pilote le cycle, la base décide de l'accès (ADR-038).
--
-- Seul un paiement encaissé avance la fin de période. La synchronisation
-- de l'abonnement écrit son statut, sa formule et sa résiliation
-- programmée, jamais sa période : Stripe avance la sienne même quand le
-- prélèvement échoue.

-- =====================================================================
-- Tarif et fournisseur
-- =====================================================================

update public.plan_prices pp
set amount = 20
from public.plans p
where p.id = pp.plan_id
  and p.code = 'standard'
  and pp.currency = 'EUR'
  and pp.billing_interval = 'month';

comment on column public.plan_prices.amount is
  'Prix publie dans cette devise, hors taxe. Jamais converti depuis une autre : deux marches, deux prix, revises a la main.';

-- Une session Checkout expire au bout de 24 heures. L'intention qui la
-- porte meurt une heure avant : l'ecran ne rend jamais une page morte.
alter table public.payment_providers
  add column checkout_ttl interval not null default interval '7 days'
    check (checkout_ttl > interval '0');

update public.payment_providers
-- L'euro seul : un seul prix Stripe, quelle que soit la devise de
-- l'organisation.
set currencies = array['EUR']::public.currency_code[],
    checkout_ttl = interval '23 hours',
    supports_provider_subscription = true
where code = 'stripe';

alter table public.subscription_events
  drop constraint subscription_events_event_type_check,
  add constraint subscription_events_event_type_check
    check (event_type in (
      'created', 'trial_started', 'trial_ended',
      'activated', 'renewed', 'plan_changed',
      'payment_succeeded', 'payment_failed', 'payment_cancelled',
      'payment_processing',
      'refunded',
      'past_due', 'cancelled', 'expired'
    ));

-- =====================================================================
-- Sept jours de grace
-- =====================================================================

create or replace function app.provider_grace()
returns interval
language sql
immutable
set search_path = ''
as $fn$ select interval '7 days' $fn$;

comment on function app.provider_grace() is
  'Delai pendant lequel un abonnement pilote par un fournisseur reste ouvert apres sa fin de periode, le temps des relances.';

revoke all on function app.provider_grace() from public, anon;

-- La grace ne vaut que pour un abonnement pilote par un fournisseur.
-- L'essai, un abonnement manuel et un `past_due` pose par l'equipe
-- suspendent comme avant.
create or replace function app.organization_write_locked(p_organization_id uuid)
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
      and (
        s.status in ('cancelled', 'expired')
        or (s.status = 'past_due' and s.provider_subscription_id is null)
        or (
          s.status in ('trialing', 'active', 'past_due')
          and s.current_period_end is not null
          and s.current_period_end
              + case when s.provider_subscription_id is null
                     then interval '0'
                     else app.provider_grace() end
              <= now()
        )
      )
  );
$fn$;

revoke all on function app.organization_write_locked(uuid) from public, anon;

-- =====================================================================
-- L'intention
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
  v_devise    public.currency_code;
  v_provider  public.payment_providers%rowtype;
  v_plan      public.plans%rowtype;
  v_prix      public.plan_prices%rowtype;
  v_ouvert    public.subscription_payments%rowtype;
  v_sub       public.subscriptions%rowtype;
  v_type      text;
  v_paiement  public.subscription_payments%rowtype;
  v_client    text;
  v_essai     timestamptz;
begin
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
    raise exception 'réservé au responsable de l’organisation'
      using errcode = '42501';
  end if;

  select * into v_provider
  from public.payment_providers
  where code = p_provider and is_active and is_client_selectable;

  if not found then
    raise exception 'moyen de paiement indisponible : %', p_provider
      using errcode = '22023';
  end if;

  select * into v_plan from public.plans where code = p_plan_code and is_active;
  if not found then
    raise exception 'offre inconnue : %', p_plan_code
      using errcode = '22023';
  end if;

  select * into v_sub
  from public.subscriptions
  where organization_id = v_org;

  -- Deux appareils qui appuient ensemble ne doivent pas ouvrir deux
  -- prelevements mensuels.
  if v_sub.provider_subscription_id is not null
     and v_sub.provider = v_provider.code
     and v_sub.status in ('trialing', 'active', 'past_due')
  then
    raise exception
      'Un abonnement est déjà en cours. Gérez-le depuis « Gérer mon abonnement ».'
      using errcode = '22023';
  end if;

  -- La devise de l'organisation si le fournisseur la debite, sinon la
  -- premiere qu'il debite. Jamais recue de l'appelant.
  select o.default_currency into v_devise
  from public.organizations o
  where o.id = v_org;

  select pp.* into v_prix
  from public.plan_prices pp
  where pp.plan_id = v_plan.id
    and pp.is_active
    and pp.billing_interval = v_plan.billing_interval
    and pp.currency = any (v_provider.currencies)
  order by pp.currency = v_devise desc,
           array_position(v_provider.currencies, pp.currency)
  limit 1;

  if not found then
    raise exception
      '% ne règle pas en %. Aucun tarif n’est publié dans une devise qu’il accepte.',
      v_provider.label, v_plan.currency
      using errcode = '22023';
  end if;

  update public.subscription_payments
  set status = 'expired', updated_at = now()
  where organization_id = v_org
    and status in ('pending', 'processing')
    and expires_at <= now();

  if v_sub.provider = v_provider.code then
    v_client := v_sub.provider_customer_id;
  end if;

  if v_sub.status = 'trialing' and v_sub.current_period_end > now() then
    v_essai := v_sub.current_period_end;
  end if;

  select * into v_ouvert
  from public.subscription_payments
  where organization_id = v_org
    and provider = v_provider.code
    and plan_id = v_plan.id
    and currency = v_prix.currency
    and status in ('pending', 'processing')
    and expires_at > now()
  order by created_at desc
  limit 1;

  if found then
    v_paiement := v_ouvert;
  else
    v_type := case
      when v_sub.id is null then 'subscription_initial'
      else 'subscription_renewal'
    end;

    insert into public.subscription_payments
      (organization_id, subscription_id, plan_id, provider, reference,
       payment_type, status, amount, currency, billing_interval,
       expires_at, created_by, metadata)
    values
      (v_org, v_sub.id, v_plan.id, v_provider.code, app.new_payment_reference(),
       v_type, 'pending', v_prix.amount, v_prix.currency, v_prix.billing_interval,
       now() + v_provider.checkout_ttl, (select auth.uid()),
       jsonb_build_object('plan_code', v_plan.code))
    returning * into v_paiement;
  end if;

  return jsonb_build_object(
    'payment_id',           v_paiement.id,
    'organization_id',      v_paiement.organization_id,
    'reference',            v_paiement.reference,
    'provider',             v_paiement.provider,
    'amount',               v_paiement.amount,
    'currency',             v_paiement.currency,
    'billing_interval',     v_paiement.billing_interval,
    'plan_code',            v_plan.code,
    'checkout_url',         v_paiement.checkout_url,
    'hosted_checkout',      v_provider.hosted_checkout,
    'idempotency_key',      v_paiement.idempotency_key,
    'expires_at',           v_paiement.expires_at,
    'plan_name',            v_plan.name,
    'provider_customer_id', v_client,
    'trial_end',            v_essai,
    'reused',               v_ouvert.id is not null
  );
end;
$fn$;

-- =====================================================================
-- Le reglement : la fin de periode vient du fournisseur quand il la donne
-- =====================================================================

drop function public.settle_subscription_payment(
  text, text, text, text, numeric, public.currency_code, jsonb);

create function public.settle_subscription_payment(
  p_provider                 text,
  p_provider_event_id        text,
  p_reference                text,
  p_provider_payment_id      text default null,
  p_amount                   numeric default null,
  p_currency                 public.currency_code default null,
  p_payload                  jsonb default '{}'::jsonb,
  p_period_end               timestamptz default null,
  p_provider_subscription_id text default null
)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_paiement  public.subscription_payments%rowtype;
  v_sub       public.subscriptions%rowtype;
  v_apres     public.subscriptions%rowtype;
  v_intervalle interval;
  v_fin       timestamptz;
  v_echec     text;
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

  if v_paiement.provider <> p_provider then
    return jsonb_build_object('applied', false, 'reason', 'provider_mismatch');
  end if;

  if v_paiement.status in ('succeeded', 'refunded') then
    return jsonb_build_object('applied', false, 'reason', 'already_settled');
  end if;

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

  select * into v_sub
  from public.subscriptions
  where organization_id = v_paiement.organization_id
  for update;

  v_intervalle := case v_paiement.billing_interval
                    when 'month' then interval '1 month'
                    else interval '1 year'
                  end;

  -- Une facture rejouee tard ne raccourcit jamais une periode deja payee.
  v_fin := case
    when p_period_end is not null then
      greatest(p_period_end, coalesce(v_sub.current_period_end, p_period_end))
    else
      greatest(now(), coalesce(v_sub.current_period_end, now())) + v_intervalle
  end;

  insert into public.subscriptions
    (organization_id, plan_id, status, current_period_start,
     current_period_end, cancelled_at, cancel_at_period_end,
     provider, provider_subscription_id)
  values
    (v_paiement.organization_id, v_paiement.plan_id, 'active',
     v_fin - v_intervalle, v_fin, null, false,
     p_provider, p_provider_subscription_id)
  on conflict (organization_id) do update
    set plan_id = excluded.plan_id,
        status = 'active',
        current_period_start = coalesce(
          public.subscriptions.current_period_start,
          excluded.current_period_start),
        current_period_end = excluded.current_period_end,
        cancelled_at = null,
        cancel_at_period_end = false,
        provider = excluded.provider,
        provider_subscription_id = coalesce(
          excluded.provider_subscription_id,
          public.subscriptions.provider_subscription_id),
        updated_at = now()
  returning * into v_apres;

  update public.subscription_payments
  set status = 'succeeded',
      settled_at = now(),
      subscription_id = v_apres.id,
      provider_payment_id = coalesce(p_provider_payment_id, provider_payment_id),
      failure_reason = null,
      metadata = metadata || jsonb_strip_nulls(jsonb_build_object(
        'invoice_url', p_payload ->> 'invoice_url')),
      updated_at = now()
  where id = v_paiement.id;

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

comment on function public.settle_subscription_payment(text, text, text, text, numeric, public.currency_code, jsonb, timestamptz, text) is
  'Point d entree neutre du reglement. Idempotente, reservee a service_role. Ne connait aucun fournisseur.';

revoke all on function public.settle_subscription_payment(text, text, text, text, numeric, public.currency_code, jsonb, timestamptz, text)
  from public, anon, authenticated;
grant execute on function public.settle_subscription_payment(text, text, text, text, numeric, public.currency_code, jsonb, timestamptz, text)
  to service_role;

-- =====================================================================
-- Le renouvellement : un paiement sans reference, ne d'une facture
-- =====================================================================

-- Le montant est celui que le fournisseur a preleve : c'est lui qui
-- applique le contrat, prorata et TVA compris. Le premier paiement, lui,
-- reste confronte a `plan_prices`.
create or replace function public.record_provider_renewal(
  p_provider                 text,
  p_provider_event_id        text,
  p_provider_subscription_id text,
  p_provider_payment_id      text,
  p_amount                   numeric,
  p_currency                 public.currency_code,
  p_period_end               timestamptz,
  p_payload                  jsonb default '{}'::jsonb
)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_sub      public.subscriptions%rowtype;
  v_paiement public.subscription_payments%rowtype;
begin
  if p_provider_payment_id is null or p_period_end is null then
    raise exception 'facture ou fin de période absente' using errcode = '22023';
  end if;

  if p_provider_event_id is not null and exists (
    select 1 from public.subscription_events
    where provider = p_provider and provider_event_id = p_provider_event_id
  ) then
    return jsonb_build_object('applied', false, 'reason', 'already_applied');
  end if;

  select * into v_sub
  from public.subscriptions
  where provider = p_provider
    and provider_subscription_id = p_provider_subscription_id
  for update;

  if not found then
    return jsonb_build_object('applied', false, 'reason', 'unknown_subscription');
  end if;

  insert into public.subscription_payments
    (organization_id, subscription_id, plan_id, provider, reference,
     payment_type, status, amount, currency, billing_interval,
     provider_payment_id, expires_at, metadata)
  select v_sub.organization_id, v_sub.id, v_sub.plan_id, p_provider,
         app.new_payment_reference(), 'subscription_renewal', 'pending',
         coalesce(p_amount, 0), p_currency, p.billing_interval,
         p_provider_payment_id, now(),
         jsonb_build_object('plan_code', p.code)
  from public.plans p
  where p.id = v_sub.plan_id
  on conflict (provider, provider_payment_id)
    where provider_payment_id is not null
    do nothing;

  select * into v_paiement
  from public.subscription_payments
  where provider = p_provider
    and provider_payment_id = p_provider_payment_id;

  return public.settle_subscription_payment(
    p_provider, p_provider_event_id, v_paiement.reference,
    p_provider_payment_id, p_amount, p_currency, p_payload,
    p_period_end, p_provider_subscription_id);
end;
$fn$;

comment on function public.record_provider_renewal(text, text, text, text, numeric, public.currency_code, timestamptz, jsonb) is
  'Encaisse un renouvellement preleve par le fournisseur. Idempotente par evenement et par facture.';

revoke all on function public.record_provider_renewal(text, text, text, text, numeric, public.currency_code, timestamptz, jsonb)
  from public, anon, authenticated;
grant execute on function public.record_provider_renewal(text, text, text, text, numeric, public.currency_code, timestamptz, jsonb)
  to service_role;

-- =====================================================================
-- L'etat de l'abonnement chez le fournisseur
-- =====================================================================

-- Un instantane, relu chez le fournisseur : le rejouer ou le recevoir
-- dans le desordre ecrit le meme etat. Il ne touche jamais la periode,
-- et ne cree jamais d'abonnement : seul un paiement en cree un.
create or replace function public.sync_provider_subscription(
  p_provider                 text,
  p_provider_event_id        text,
  p_provider_subscription_id text,
  p_status                   text,
  p_reference                text default null,
  p_provider_customer_id     text default null,
  p_cancel_at_period_end     boolean default false,
  p_cancelled_at             timestamptz default null,
  p_plan_code                text default null,
  p_payload                  jsonb default '{}'::jsonb
)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_sub      public.subscriptions%rowtype;
  v_paiement public.subscription_payments%rowtype;
  v_plan     uuid;
  v_statut   public.subscription_status;
  v_evenement_id text := p_provider_event_id;
  v_traces   text[] := array[]::text[];
  v_trace    text;
begin
  if p_status not in ('trialing', 'active', 'past_due', 'cancelled') then
    raise exception 'statut d’abonnement inattendu : %', p_status
      using errcode = '22023';
  end if;

  if p_provider_event_id is not null and exists (
    select 1 from public.subscription_events
    where provider = p_provider and provider_event_id = p_provider_event_id
  ) then
    return jsonb_build_object('applied', false, 'reason', 'already_applied');
  end if;

  select * into v_sub
  from public.subscriptions
  where provider = p_provider
    and provider_subscription_id = p_provider_subscription_id
  for update;

  if not found then
    if p_reference is null then
      return jsonb_build_object('applied', false, 'reason', 'unknown_subscription');
    end if;

    select * into v_paiement
    from public.subscription_payments
    where reference = p_reference;

    if not found then
      return jsonb_build_object('applied', false, 'reason', 'unknown_reference');
    end if;

    if v_paiement.provider <> p_provider then
      return jsonb_build_object('applied', false, 'reason', 'provider_mismatch');
    end if;

    select * into v_sub
    from public.subscriptions
    where organization_id = v_paiement.organization_id
    for update;

    if not found then
      return jsonb_build_object('applied', false, 'reason', 'no_subscription');
    end if;

    -- Un autre abonnement du meme fournisseur court deja : c'est un
    -- evenement d'un abonnement remplace, ou un double prelevement que
    -- l'equipe doit voir. On ne relie pas.
    if v_sub.provider_subscription_id is not null
       and v_sub.provider = p_provider
       and v_sub.status in ('trialing', 'active', 'past_due')
    then
      return jsonb_build_object('applied', false, 'reason', 'other_subscription_active');
    end if;

    update public.subscriptions
    set provider = p_provider,
        provider_subscription_id = p_provider_subscription_id,
        updated_at = now()
    where id = v_sub.id
    returning * into v_sub;

    -- Essai reporte : la carte est enregistree, rien n'est encore preleve.
    -- L'intention a fait son office.
    if p_status = 'trialing' and v_paiement.status in ('pending', 'processing') then
      update public.subscription_payments
      set status = 'cancelled', failure_reason = 'trial_carried_over',
          updated_at = now()
      where id = v_paiement.id;
    end if;
  end if;

  v_statut := case p_status
    -- Un essai Wousson relie a Stripe reste un essai ; un abonnement deja
    -- paye ne redevient pas un essai.
    when 'trialing' then
      case when v_sub.status = 'trialing' then 'trialing' else v_sub.status end
    else p_status::public.subscription_status
  end;

  if p_plan_code is not null then
    select id into v_plan from public.plans where code = p_plan_code;
  end if;

  if v_statut <> v_sub.status and v_statut in ('past_due', 'cancelled') then
    v_traces := v_traces || v_statut::text;
  end if;
  if v_plan is not null and v_plan <> v_sub.plan_id then
    v_traces := v_traces || 'plan_changed'::text;
  end if;

  update public.subscriptions
  set status = v_statut,
      cancel_at_period_end = coalesce(p_cancel_at_period_end, false),
      cancelled_at = case
        when v_statut = 'cancelled'
          then coalesce(cancelled_at, p_cancelled_at, now())
        else null
      end,
      provider_customer_id = coalesce(p_provider_customer_id, provider_customer_id),
      plan_id = coalesce(v_plan, plan_id),
      updated_at = now()
  where id = v_sub.id;

  foreach v_trace in array v_traces loop
    insert into public.subscription_events
      (organization_id, subscription_id, event_type, provider,
       provider_event_id, payload)
    values
      (v_sub.organization_id, v_sub.id, v_trace, p_provider,
       v_evenement_id, p_payload || jsonb_build_object('status', p_status));
    v_evenement_id := null;
  end loop;

  return jsonb_build_object(
    'applied',         true,
    'organization_id', v_sub.organization_id,
    'status',          v_statut,
    'changes',         to_jsonb(v_traces)
  );
end;
$fn$;

comment on function public.sync_provider_subscription(text, text, text, text, text, text, boolean, timestamptz, text, jsonb) is
  'Recopie l etat d un abonnement pilote par un fournisseur. Ne touche jamais la periode.';

revoke all on function public.sync_provider_subscription(text, text, text, text, text, text, boolean, timestamptz, text, jsonb)
  from public, anon, authenticated;
grant execute on function public.sync_provider_subscription(text, text, text, text, text, text, boolean, timestamptz, text, jsonb)
  to service_role;

-- =====================================================================
-- Echec : un paiement en cours n'est pas un echec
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
    raise exception 'statut d’échec inattendu : %', p_status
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
     case p_status
       when 'cancelled' then 'payment_cancelled'
       when 'processing' then 'payment_processing'
       else 'payment_failed'
     end,
     p_provider, p_provider_event_id,
     v_paiement.amount, v_paiement.currency,
     p_payload || jsonb_build_object('reason', p_reason, 'status', p_status));

  return jsonb_build_object('applied', true, 'status', p_status);
end;
$fn$;

-- =====================================================================
-- Remboursement : retrouve par la facture quand la reference manque
-- =====================================================================

drop function public.refund_subscription_payment(
  text, text, text, numeric, jsonb);

create function public.refund_subscription_payment(
  p_provider            text,
  p_provider_event_id   text,
  p_reference           text,
  p_amount              numeric default null,
  p_payload             jsonb default '{}'::jsonb,
  p_provider_payment_id text default null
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

  if p_reference is not null then
    select * into v_paiement
    from public.subscription_payments
    where reference = p_reference
    for update;
  elsif p_provider_payment_id is not null then
    select * into v_paiement
    from public.subscription_payments
    where provider = p_provider
      and provider_payment_id = p_provider_payment_id
    for update;
  end if;

  if v_paiement.id is null then
    return jsonb_build_object('applied', false, 'reason', 'unknown_reference');
  end if;

  if v_paiement.status <> 'succeeded' then
    return jsonb_build_object('applied', false, 'reason', 'not_settled');
  end if;

  v_integral := p_amount is null or p_amount >= v_paiement.amount;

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

comment on function public.refund_subscription_payment(text, text, text, numeric, jsonb, text) is
  'Consigne un remboursement. Integral, il ferme la periode ; partiel, il ne coupe rien.';

revoke all on function public.refund_subscription_payment(text, text, text, numeric, jsonb, text)
  from public, anon, authenticated;
grant execute on function public.refund_subscription_payment(text, text, text, numeric, jsonb, text)
  to service_role;

-- =====================================================================
-- Resilier : un abonnement pilote se resilie chez son fournisseur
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
    raise exception 'réservé au responsable de l’organisation'
      using errcode = '42501';
  end if;

  select * into v_sub
  from public.subscriptions
  where organization_id = v_org
  for update;

  if not found then
    raise exception 'aucun abonnement à résilier' using errcode = '22023';
  end if;

  -- Changer la base seule laisserait le prelevement courir.
  if v_sub.provider_subscription_id is not null
     and v_sub.status in ('trialing', 'active', 'past_due')
  then
    raise exception
      'Cet abonnement se résilie depuis « Gérer mon abonnement ».'
      using errcode = '22023';
  end if;

  update public.subscriptions
  set cancel_at_period_end = p_cancel, updated_at = now()
  where id = v_sub.id
  returning * into v_sub;

  return jsonb_build_object(
    'cancel_at_period_end', v_sub.cancel_at_period_end,
    'current_period_end',   v_sub.current_period_end
  );
end;
$fn$;

-- =====================================================================
-- Le portail client
-- =====================================================================

create or replace function public.billing_portal_target(
  p_organization_id uuid default null
)
returns jsonb
language plpgsql
stable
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
    raise exception 'réservé au responsable de l’organisation'
      using errcode = '42501';
  end if;

  select * into v_sub
  from public.subscriptions
  where organization_id = v_org;

  if v_sub.provider_customer_id is null then
    raise exception 'Aucun abonnement en ligne à gérer.' using errcode = '22023';
  end if;

  return jsonb_build_object(
    'provider',    v_sub.provider,
    'customer_id', v_sub.provider_customer_id
  );
end;
$fn$;

comment on function public.billing_portal_target(uuid) is
  'Le client du fournisseur pour qui ouvrir le portail. Responsable seul.';

revoke all on function public.billing_portal_target(uuid) from public, anon;
grant execute on function public.billing_portal_target(uuid) to authenticated;
