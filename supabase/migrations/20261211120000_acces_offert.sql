-- Accès offert : une organisation que le non-paiement ne restreint jamais
-- (ADR-054, précisions du 11 décembre 2026).
--
-- UNE TABLE À PART, ET NON UNE COLONNE D'`organizations` : la politique de
-- mise à jour de cette table laisse l'équipe plateforme écrire, et le
-- responsable la modifie par `update_organization_settings`. Ici, RLS est
-- forcée et aucune policy n'existe : ni un membre, ni un administrateur de
-- la plateforme ne peut poser ou retirer l'exemption. Seuls le
-- `service_role` et une migration le peuvent, et l'audit garde la trace.
--
-- AUCUNE FAUSSE LIGNE D'ABONNEMENT « ACTIVE » : elle fausserait le tableau
-- de bord de la plateforme (ADR-040), qui compte maintenant ces
-- organisations à part, sous « exempt ».

create table public.billing_exemptions (
  id              uuid primary key default gen_random_uuid(),
  organization_id uuid not null unique
                    references public.organizations (id) on delete cascade,
  reason          text not null check (length(btrim(reason)) > 0),
  created_at      timestamptz not null default now()
);

alter table public.billing_exemptions enable row level security;
alter table public.billing_exemptions force row level security;

revoke all on public.billing_exemptions from public, anon, authenticated;

comment on table public.billing_exemptions is
  'Organisations dont l’accès est offert. Aucune policy : écriture par le service_role ou une migration seulement.';

create trigger billing_exemptions_audit
  after insert or update or delete on public.billing_exemptions
  for each row execute function app.record_audit();

-- ---------------------------------------------------------------------
-- Le verrou d'écriture : l'exemption l'emporte sur tout abonnement.
-- `has_active_access` le suit, sans changer.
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
                       or s.provider_subscription_id is not null
                     then app.provider_grace()
                     else interval '0' end
              <= now()
        )
      )
  );
$fn$;

revoke all on function app.organization_write_locked(uuid) from public, anon;

-- ---------------------------------------------------------------------
-- Ce que l'application lit : l'état du serveur, pas un calcul local.
-- ---------------------------------------------------------------------
create or replace function public.organization_billing_exempt()
returns boolean
language sql
stable
security definer
set search_path = ''
as $fn$
  select exists (
    select 1 from public.billing_exemptions e
     where app.is_org_member(e.organization_id)
  );
$fn$;

comment on function public.organization_billing_exempt() is
  'Vrai si l’organisation de l’appelant a un accès offert. Lecture seule.';

revoke all on function public.organization_billing_exempt() from public, anon;
grant execute on function public.organization_billing_exempt() to authenticated;

-- ---------------------------------------------------------------------
-- Le tableau de bord de la plateforme compte les accès offerts à part.
-- ---------------------------------------------------------------------
create or replace function public.platform_dashboard()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_now    timestamptz := now();
  v_month  timestamptz :=
    date_trunc('month', v_now at time zone 'UTC') at time zone 'UTC';
  v_result jsonb;
begin
  if not app.is_platform_admin() then
    raise exception 'réservé à l’équipe plateforme' using errcode = '42501';
  end if;

  with
  -- Toute saisie d'exploitation, réduite à « qui, quand, quoi ».
  entries as (
    select organization_id, created_at, 'collections' as kind
      from public.egg_collections
    union all
    select organization_id, created_at, 'livestock_events'
      from public.livestock_events
    union all
    select organization_id, created_at, 'inventory_movements'
      from public.inventory_movements
    union all
    select organization_id, created_at, 'sales' from public.sales
    union all
    select organization_id, created_at, 'expenses' from public.expenses
  ),
  -- L'état lu comme le verrou d'écriture le lit : un essai échu reste
  -- `trialing` dans la table, il est pourtant fermé.
  states as (
    select
      o.id,
      case
        when exists (
          select 1 from public.billing_exemptions x
           where x.organization_id = o.id) then 'exempt'
        when s.id is null then 'none'
        when app.organization_write_locked(o.id) then 'locked'
        else s.status::text
      end as state,
      s.current_period_end,
      coalesce(s.cancel_at_period_end, false) as cancelling
    from public.organizations o
    left join public.subscriptions s on s.organization_id = o.id
  ),
  paid as (
    select p.organization_id, p.amount, p.currency::text as currency,
           p.billing_interval, p.settled_at, p.provider
      from public.subscription_payments p
     where p.status = 'succeeded'
  ),
  -- Le revenu mensuel récurrent : le dernier règlement de chaque
  -- abonnement ouvert, ramené au mois.
  recurring as (
    select distinct on (p.organization_id)
           p.currency,
           case when p.billing_interval = 'year'
                then round(p.amount / 12, 2) else p.amount end as monthly
      from paid p
      join states st on st.id = p.organization_id
     where st.state in ('active', 'past_due')
     order by p.organization_id, p.settled_at desc
  ),
  months as (
    select generate_series(
             v_month - interval '11 months', v_month, interval '1 month'
           ) as month_start
  )
  select jsonb_build_object(
    'generated_at', v_now,

    'customers', jsonb_build_object(
      'total', (select count(*) from public.organizations),
      'new_30d', (
        select count(*) from public.organizations o
         where o.created_at > v_now - interval '30 days'),
      'new_previous_30d', (
        select count(*) from public.organizations o
         where o.created_at >  v_now - interval '60 days'
           and o.created_at <= v_now - interval '30 days'),
      -- « Activé » : une première collecte enregistrée (ADR-026).
      'activated', (
        select count(distinct c.organization_id)
          from public.egg_collections c),
      'active_7d', (
        select count(distinct e.organization_id) from entries e
         where e.created_at > v_now - interval '7 days'),
      'active_30d', (
        select count(distinct e.organization_id) from entries e
         where e.created_at > v_now - interval '30 days'),
      'paying', (select count(distinct p.organization_id) from paid p),
      'farms', (select count(*) from public.farms f where f.is_active),
      'members', (
        select count(*) from public.organization_members m
         where m.status = 'active')
    ),

    'subscriptions', jsonb_build_object(
      'trialing', (select count(*) from states where state = 'trialing'),
      'active',   (select count(*) from states where state = 'active'),
      'past_due', (select count(*) from states where state = 'past_due'),
      'locked',   (select count(*) from states where state = 'locked'),
      'none',     (select count(*) from states where state = 'none'),
      -- Accès offert par l'équipe : ni payant, ni échu, ni sans abonnement.
      'exempt',   (select count(*) from states where state = 'exempt'),
      'trials_ending_7d', (
        select count(*) from states
         where state = 'trialing'
           and current_period_end <= v_now + interval '7 days'),
      'cancelling', (
        select count(*) from states
         where state in ('active', 'past_due') and cancelling)
    ),

    'revenue', (
      select coalesce(jsonb_agg(r order by r ->> 'currency'), '[]'::jsonb)
      from (
        select jsonb_build_object(
                 'currency', p.currency,
                 'total', sum(p.amount),
                 'payments', count(*),
                 'this_month',
                   coalesce(sum(p.amount)
                     filter (where p.settled_at >= v_month), 0),
                 'last_month',
                   coalesce(sum(p.amount) filter (
                     where p.settled_at >= v_month - interval '1 month'
                       and p.settled_at <  v_month), 0),
                 'mrr', coalesce((
                   select sum(rc.monthly) from recurring rc
                    where rc.currency = p.currency), 0)
               ) as r
          from paid p
         group by p.currency
      ) per_currency
    ),

    'refunds', (
      select count(*) from public.subscription_payments p
       where p.status = 'refunded'),

    -- Douze mois, y compris ceux où rien ne s'est passé.
    'months', (
      select jsonb_agg(
               jsonb_build_object(
                 'month', to_char(m.month_start at time zone 'UTC',
                                  'YYYY-MM'),
                 'signups', (
                   select count(*) from public.organizations o
                    where o.created_at >= m.month_start
                      and o.created_at <  m.month_start + interval '1 month'),
                 'revenue', (
                   select coalesce(
                            jsonb_object_agg(x.currency, x.amount),
                            '{}'::jsonb)
                     from (
                       select p.currency, sum(p.amount) as amount
                         from paid p
                        where p.settled_at >= m.month_start
                          and p.settled_at <
                              m.month_start + interval '1 month'
                        group by p.currency
                     ) x)
               ) order by m.month_start)
        from months m
    ),

    'usage_30d', (
      select jsonb_build_object(
        'collections',
          count(*) filter (where e.kind = 'collections'),
        'livestock_events',
          count(*) filter (where e.kind = 'livestock_events'),
        'inventory_movements',
          count(*) filter (where e.kind = 'inventory_movements'),
        'sales',    count(*) filter (where e.kind = 'sales'),
        'expenses', count(*) filter (where e.kind = 'expenses'))
        from entries e
       where e.created_at > v_now - interval '30 days'
    ),

    'recent_payments', (
      select coalesce(jsonb_agg(l.line order by l.settled_at desc),
                      '[]'::jsonb)
      from (
        select p.settled_at,
               jsonb_build_object(
                 'organization', o.name,
                 'amount', p.amount,
                 'currency', p.currency,
                 'provider', p.provider,
                 'settled_at', p.settled_at
               ) as line
          from paid p
          join public.organizations o on o.id = p.organization_id
         order by p.settled_at desc
         limit 10
      ) l
    )
  )
  into v_result;

  return v_result;
end;
$fn$;

comment on function public.platform_dashboard() is
  'Pilotage de la plateforme, réservé à l’équipe Wousson : clients, abonnements (dont les accès offerts), règlements d’abonnement et comptages d’usage. Aucune valeur d’exploitation.';

revoke all on function public.platform_dashboard() from public, anon;
grant execute on function public.platform_dashboard() to authenticated;

-- ---------------------------------------------------------------------
-- La ferme de test de l'équipe.
--
-- Organisation ffa95825-480b-409d-a2d7-af63fa1993cc, nommée « Lamine
-- CISSE » ; elle porte la ferme « Tandian Badiar Farm ». Désignée par son
-- identifiant, lu en base. Sans effet là où elle n'existe pas (base de
-- test, copie vide). Aucune donnée métier n'est touchée.
-- ---------------------------------------------------------------------
insert into public.billing_exemptions (organization_id, reason)
select o.id, 'Ferme de test de l’équipe Wousson : jamais restreinte par le non-paiement'
  from public.organizations o
 where o.id = 'ffa95825-480b-409d-a2d7-af63fa1993cc';
