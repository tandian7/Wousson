-- Le client choisit sa périodicité au paiement : mensuelle ou annuelle (ADR-054).
--
-- `start_subscription_checkout` prenait la périodicité de l’offre, donc
-- toujours le mensuel : le tarif annuel publié par la migration précédente
-- n’était jamais proposable. Le client n’envoie toujours ni montant ni
-- devise, seulement `month` ou `year` ; la base lit le tarif.
--
-- La fonction rend aussi l’identifiant de la transaction chez le
-- fournisseur, dont Paddle.js a besoin pour ouvrir la superposition quand
-- l’intention est reprise.

drop function public.start_subscription_checkout(text, text, uuid);

create function public.start_subscription_checkout(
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
     and v_sub.status in ('trialing', 'active', 'past_due')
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

comment on function public.start_subscription_checkout(text, text, uuid, text) is
  'Ouvre une intention de règlement, mensuelle ou annuelle, et rend une référence. N ouvre aucun droit. Un appel répété rend la même référence.';

revoke all on function public.start_subscription_checkout(text, text, uuid, text)
  from public, anon;
grant execute on function public.start_subscription_checkout(text, text, uuid, text)
  to authenticated;
