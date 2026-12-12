-- Un coût par alvéole inconnu ne s'affiche pas 0,00 (ADR-045)
--
-- Recette du 12 décembre 2026 : 300 kg d'aliment pondeuse sortis sans prix
-- d'achat connu, et le coût par alvéole de ces jours s'affichait 0,00 €.
-- L'aliment sans prix est compté à zéro dans la marge, et l'écran le
-- signale. Le coût par alvéole, lui, se lit seul sur l'accueil, les
-- indicateurs et les exports, sans ce signalement : un chiffre faux y
-- passe pour un chiffre juste.
--
-- `cost_per_tray` est désormais nul, donc « Non calculé », dès que de
-- l'aliment pondeuse ou commun est sorti sans prix sur la période.
-- L'aliment des poussins n'y entre pas : il ne pèse pas sur l'alvéole.
-- La marge et les autres colonnes ne changent pas.
--
-- `feed_outflow_value` gagne la quantité sans prix côté pondeuses. Le type
-- de retour change : la fonction tombe et revient. Ses deux lecteurs la
-- lisent par le nom de ses colonnes.

drop function app.feed_outflow_value(uuid, date, date, public.currency_code);

create function app.feed_outflow_value(
  p_farm_id  uuid,
  p_from     date,
  p_to       date,
  p_currency public.currency_code
)
returns table (
  layer_value    numeric,
  chick_value    numeric,
  unvalued       numeric,
  unvalued_layer numeric
)
language sql
stable
security invoker
set search_path = ''
as $fn$
  with sorties as (
    select
      o.occurred_on,
      o.item_id,
      coalesce(
        case o.destination
          when 'layer' then 'layer'::public.livestock_category
          when 'chick' then 'chick'::public.livestock_category
        end,
        case when o.destination is null then i.livestock_category end
      ) as category,
      case when (m.movement_type in ('purchase', 'adjustment_in', 'transfer_in'))
              = (o.movement_type in ('purchase', 'adjustment_in', 'transfer_in'))
        then m.quantity else -m.quantity end as signed_quantity
    from public.inventory_movements m
    join public.inventory_movements o
      on o.id = coalesce(m.corrects_movement_id, m.reverses_movement_id, m.id)
    join public.inventory_items i on i.id = o.item_id
    where m.farm_id = p_farm_id
      and i.category = 'feed'
      and o.movement_type in ('consumption', 'loss')
      and o.occurred_on between p_from and p_to
  ),
  valorisees as (
    select s.category, s.signed_quantity,
           app.item_unit_cost(s.item_id, s.occurred_on, p_currency) as cout
    from sorties s
  )
  select
    coalesce(sum(v.signed_quantity * coalesce(v.cout, 0))
               filter (where v.category is distinct from 'chick'), 0),
    coalesce(sum(v.signed_quantity * coalesce(v.cout, 0))
               filter (where v.category = 'chick'), 0),
    coalesce(sum(v.signed_quantity) filter (where v.cout is null), 0),
    coalesce(sum(v.signed_quantity) filter (
               where v.cout is null and v.category is distinct from 'chick'), 0)
  from valorisees v;
$fn$;

comment on function app.feed_outflow_value(uuid, date, date, public.currency_code) is
  'Aliment consommé ou perdu sur la fenêtre, valorisé au coût moyen '
  'pondéré : part pondeuses et commune, part poussins, quantité sortie '
  'sans prix connu, et sa part pondeuses et commune.';

revoke all on function app.feed_outflow_value(uuid, date, date, public.currency_code)
  from public, anon;
grant execute on function app.feed_outflow_value(uuid, date, date, public.currency_code)
  to authenticated;


create or replace function public.production_cost_by_period(
  p_farm_id uuid,
  p_grain   public.period_grain,
  p_from    date,
  p_to      date
)
returns table (
  period_start     date,
  period_end       date,
  currency         public.currency_code,
  expenses         numeric,
  feed_purchases   numeric,
  feed_cost        numeric,
  other_costs      numeric,
  production_cost  numeric,
  rearing_cost     numeric,
  unvalued_feed    numeric,
  sales            numeric,
  operating_margin numeric,
  total_eggs       bigint,
  trays_produced   numeric,
  cost_per_tray    numeric
)
language sql
stable
set search_path = ''
as $fn$
  with base as (
    select
      f.period_start,
      f.period_end,
      f.currency,
      f.expenses,
      f.sales,
      f.margin,
      p.total_eggs,
      greatest(f.period_start, p_from) as du,
      least(f.period_end, p_to)        as au
    from public.finance_by_period(p_farm_id, p_grain, p_from, p_to) f
    join public.production_by_period(p_farm_id, p_grain, p_from, p_to) p
      on p.period_start = f.period_start
  ),
  calcul as (
    select b.*, d.feed_purchases, d.other_layer, d.other_chick,
           a.layer_value, a.chick_value, a.unvalued, a.unvalued_layer
    from base b
    cross join lateral (
      select
        coalesce(sum(x.amount) filter (where x.inventory_movement_id is not null), 0)
          as feed_purchases,
        coalesce(sum(x.amount) filter (
          where x.inventory_movement_id is null
            and x.livestock_category is distinct from 'chick'), 0) as other_layer,
        coalesce(sum(x.amount) filter (
          where x.inventory_movement_id is null
            and x.livestock_category = 'chick'), 0) as other_chick
      from public.expenses x
      where x.farm_id = p_farm_id
        and x.currency = b.currency
        and x.status = 'confirmed'
        and x.incurred_on between b.du and b.au
    ) d
    cross join lateral app.feed_outflow_value(p_farm_id, b.du, b.au, b.currency) a
  )
  select
    c.period_start,
    c.period_end,
    c.currency,
    c.expenses,
    c.feed_purchases,
    round(c.layer_value, 2)                             as feed_cost,
    c.other_layer                                       as other_costs,
    round(c.layer_value + c.other_layer, 2)             as production_cost,
    round(c.chick_value + c.other_chick, 2)             as rearing_cost,
    c.unvalued                                          as unvalued_feed,
    c.sales,
    c.margin                                            as operating_margin,
    c.total_eggs,
    round(c.total_eggs::numeric / 30, 2)                as trays_produced,
    -- Null, et non zéro, quand rien n'a été produit, ou quand de l'aliment
    -- pondeuse est sorti sans prix : le coût n'est pas connu.
    case when c.unvalued_layer > 0 then null
         else round((c.layer_value + c.other_layer)
                      / nullif(c.total_eggs::numeric / 30, 0), 2)
    end                                                 as cost_per_tray
  from calcul c
  order by c.period_start, c.currency;
$fn$;
