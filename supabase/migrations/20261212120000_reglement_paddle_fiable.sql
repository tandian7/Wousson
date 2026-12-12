-- Un paiement encaissé par Paddle est toujours réglé (ADR-054, note du 12 décembre 2026).
--
-- Constat en bac à sable : une carte de test débitée côté Paddle, et en base
-- une intention annulée, un abonnement `trialing` resté sur son ancien essai
-- et aucun règlement. Trois causes, corrigées ici :
--
-- 1. `sync_provider_subscription` annulait l'intention ouverte dès que Paddle
--    disait `trialing` (« essai reporté »), sans trace, et liait l'abonnement
--    au fournisseur. Le règlement n'avait plus d'intention à régler, et la
--    grâce de sept jours s'appliquait à un essai échu. L'essai appartient à
--    Wousson seul (ADR-023) : un `trialing` venu de Paddle est ignoré, ne
--    lie rien, n'annule rien.
-- 2. Le client pouvait abandonner une intention déjà ouverte chez Paddle. Une
--    intention rattachée à une transaction ne s'abandonne plus ; et même
--    annulée, expirée ou échouée, elle se règle quand l'encaissement arrive.
-- 3. Un `trialing` piloté par un fournisseur gardait la grâce. Seuls un
--    abonnement actif et un impayé la gardent ; un essai échu verrouille.
--
-- Le premier paiement ne prolonge plus l'essai : l'abonnement commence le
-- jour du paiement et finit où Paddle dit que la période finit.

-- ---------------------------------------------------------------------
-- 3. Le verrou : la grâce ne vaut pas pour un essai
-- ---------------------------------------------------------------------
create or replace function app.organization_write_locked(p_organization_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $fn$
  select not exists (
           select 1 from public.billing_exemptions e
            where e.organization_id = p_organization_id
         )
         and exists (
    select 1
    from public.subscriptions s
    where s.organization_id = p_organization_id
      and (
        s.status in ('cancelled', 'expired')
        or (
          s.status in ('trialing', 'active', 'past_due')
          and s.current_period_end is not null
          and s.current_period_end
              + case when s.status = 'past_due'
                       or (s.status = 'active'
                           and s.provider_subscription_id is not null)
                     then app.provider_grace()
                     else interval '0' end
              <= now()
        )
      )
  );
$fn$;

comment on function app.organization_write_locked(uuid) is
  'Vrai si la saisie est suspendue : abonnement résilié, expiré, ou échu. Sept jours de grâce pour un impayé et pour un abonnement actif piloté par un fournisseur ; aucun pour un essai. Faux sans abonnement ou si l’accès est offert.';

revoke all on function app.organization_write_locked(uuid) from public, anon;

-- ---------------------------------------------------------------------
-- 2. Une intention ouverte chez le fournisseur ne s'abandonne plus
-- ---------------------------------------------------------------------
create or replace function public.cancel_subscription_checkout(p_reference text)
returns jsonb
language plpgsql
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
    raise exception 'référence inconnue' using errcode = '22023';
  end if;

  if not app.has_org_role(
       v_paiement.organization_id,
       array['farm_manager']::public.org_role[]
     ) then
    raise exception 'réservé au responsable de l’organisation'
      using errcode = '42501';
  end if;

  if v_paiement.status <> 'pending' then
    raise exception 'ce règlement n’est plus annulable' using errcode = '22023';
  end if;

  -- Une transaction existe chez le fournisseur : le client peut l'avoir
  -- payée sans que le webhook soit arrivé. Seul le fournisseur l'annule.
  if v_paiement.provider_payment_id is not null then
    raise exception
      'ce paiement est ouvert chez le fournisseur : il ne peut pas être abandonné ici, reprenez-le ou laissez-le expirer'
      using errcode = '22023';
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

-- ---------------------------------------------------------------------
-- Le checkout : seul un abonnement payé bloque un second paiement
-- ---------------------------------------------------------------------
create or replace function public.start_subscription_checkout(
  p_plan_code        text,
  p_provider         text,
  p_organization_id  uuid default null,
  p_billing_interval text default null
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
  v_periode   public.billing_interval;
begin
  if p_billing_interval is not null
     and p_billing_interval not in ('month', 'year')
  then
    raise exception 'périodicité inconnue : %', p_billing_interval
      using errcode = '22023';
  end if;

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

  v_periode := coalesce(p_billing_interval::public.billing_interval, v_plan.billing_interval);

  select * into v_sub
  from public.subscriptions
  where organization_id = v_org;

  -- Deux appareils qui appuient ensemble ne doivent pas ouvrir deux
  -- prélèvements.
  if v_sub.provider_subscription_id is not null
     and v_sub.provider = v_provider.code
     and v_sub.status in ('active', 'past_due')
  then
    raise exception
      'Un abonnement est déjà en cours. Gérez-le depuis « Gérer mon abonnement ».'
      using errcode = '22023';
  end if;

  -- La devise de l’organisation si le fournisseur la débite, sinon la
  -- première qu’il débite. Jamais reçue de l’appelant.
  select o.default_currency into v_devise
  from public.organizations o
  where o.id = v_org;

  select pp.* into v_prix
  from public.plan_prices pp
  where pp.plan_id = v_plan.id
    and pp.is_active
    and pp.billing_interval = v_periode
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

  -- Une intention ouverte se reprend, à périodicité égale : passer du
  -- mensuel à l’annuel ouvre une seconde intention, sans réutiliser
  -- l’autre.
  select * into v_ouvert
  from public.subscription_payments
  where organization_id = v_org
    and provider = v_provider.code
    and plan_id = v_plan.id
    and currency = v_prix.currency
    and billing_interval = v_prix.billing_interval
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
    'provider_payment_id',  v_paiement.provider_payment_id,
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

-- ---------------------------------------------------------------------
-- 1. L'état chez le fournisseur : l'essai n'est jamais le sien
-- ---------------------------------------------------------------------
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
  v_lie      boolean := false;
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
    -- L'ESSAI EST A WOUSSON (ADR-023). Un abonnement que le fournisseur dit
    -- en essai n'a rien encaissé : il ne se relie pas, n'annule aucune
    -- intention et ne touche aucune période.
    if p_status = 'trialing' then
      return jsonb_build_object('applied', false, 'reason', 'provider_trial_ignored');
    end if;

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

    -- Un autre abonnement du même fournisseur court déjà : c'est un
    -- événement d'un abonnement remplacé, ou un double prélèvement que
    -- l'équipe doit voir. On ne relie pas.
    if v_sub.provider_subscription_id is not null
       and v_sub.provider = p_provider
       and v_sub.status in ('active', 'past_due')
    then
      return jsonb_build_object('applied', false, 'reason', 'other_subscription_active');
    end if;

    update public.subscriptions
    set provider = p_provider,
        provider_subscription_id = p_provider_subscription_id,
        updated_at = now()
    where id = v_sub.id
    returning * into v_sub;

    v_lie := true;
  end if;

  v_statut := case
    -- Rien n'est encaissé tant que le règlement n'est pas passé : un
    -- abonnement qu'on vient de relier garde son statut jusque-là, la
    -- période étant celle de l'ancien essai. Un `trialing` du fournisseur
    -- ne change jamais le statut.
    when p_status = 'trialing' then v_sub.status
    when v_lie and p_status = 'active' then v_sub.status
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

-- ---------------------------------------------------------------------
-- Le règlement : un encaissement l'emporte sur un abandon, et le premier
-- paiement commence l'abonnement ce jour-là
-- ---------------------------------------------------------------------
create or replace function public.settle_subscription_payment(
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
  v_essai     boolean;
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

  -- Un statut `cancelled`, `expired` ou `failed` ne ferme pas la porte :
  -- l'argent est chez le fournisseur, l'abandon n'a pas pu l'arrêter.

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

  -- L'essai de Wousson s'arrête au premier paiement : l'abonnement
  -- commence ce jour-là, les jours d'essai restants ne se reportent pas.
  v_essai := v_sub.id is null or v_sub.status = 'trialing';

  -- Une facture rejouée tard ne raccourcit jamais une période déjà payée.
  v_fin := case
    when v_essai and p_period_end is not null then p_period_end
    when v_essai then now() + v_intervalle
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
        current_period_start = case
          when v_essai then excluded.current_period_start
          else coalesce(public.subscriptions.current_period_start,
                        excluded.current_period_start)
        end,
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
     p_payload || jsonb_build_object(
       'reference', v_paiement.reference,
       'previous_status', v_paiement.status));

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
