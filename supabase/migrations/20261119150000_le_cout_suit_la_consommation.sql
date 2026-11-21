-- =====================================================================
-- Le coût de l'alvéole et la marge suivent la consommation (ADR-045)
--
-- L'essai du 18 novembre a acheté 200 kg d'aliment pour 1 000 000 GNF :
-- le coût de l'alvéole a bondi à 35 088 GNF ce jour-là, puis est retombé
-- à zéro, et la marge du jour était négative alors que l'aliment dormait
-- en stock. Coût et marge suivaient la caisse, pas la production.
--
-- L'ACHAT D'ALIMENT ENTRE EN STOCK, IL N'EST PAS UNE CHARGE. La charge
-- naît quand l'aliment sort : consommé ou perdu, valorisé au coût moyen
-- pondéré de ses entrées (achats, stock initial, transferts reçus) à la
-- date de la sortie.
--
-- `finance_by_period` GARDE SES COLONNES. `expenses` reste la caisse ;
-- seule `margin` change de sens : ventes moins charges consommées. C'est
-- elle que lisent l'accueil, les indicateurs, le bilan et la tendance :
-- les changer en un seul endroit évite deux marges qui se contredisent.
-- =====================================================================


-- ---------------------------------------------------------------------
-- 1. Coût moyen pondéré d'un article à une date
--
-- Chaque entrée valorisée compte pour sa quantité NETTE : une correction
-- ou une annulation liée (ADR-036) la réduit. Une entrée sans prix
-- (stock initial non valorisé) ne pèse pas sur la moyenne.
-- ---------------------------------------------------------------------

create or replace function app.item_unit_cost(
  p_item_id  uuid,
  p_as_of    date,
  p_currency public.currency_code
)
returns numeric
language sql
stable
security invoker
set search_path = ''
as $fn$
  with entrees as (
    select o.id, o.unit_cost,
           sum(case when m.movement_type in ('purchase', 'adjustment_in', 'transfer_in')
                    then m.quantity else -m.quantity end) as net
    from public.inventory_movements m
    join public.inventory_movements o
      on o.id = coalesce(m.corrects_movement_id, m.reverses_movement_id, m.id)
    where o.item_id = p_item_id
      and o.movement_type in ('purchase', 'adjustment_in', 'transfer_in')
      and o.unit_cost is not null
      and o.currency = p_currency
      and o.occurred_on <= p_as_of
    group by o.id, o.unit_cost
  )
  select sum(e.net * e.unit_cost) / nullif(sum(e.net), 0)
  from entrees e
  where e.net > 0;
$fn$;

comment on function app.item_unit_cost(uuid, date, public.currency_code) is
  'Coût moyen pondéré d''un article à une date, sur ses entrées valorisées '
  'nettes de leurs corrections. Null si aucune entrée n''a de prix.';


-- ---------------------------------------------------------------------
-- 2. L'aliment sorti sur une fenêtre, valorisé
--
-- Même lecture que `feed_by_period` : l'effet net de chaque sortie et de
-- ses corrections, rattaché à la date et à la destination d'origine. Les
-- pondeuses portent aussi l'aliment commun ; les poussins, le leur.
-- ---------------------------------------------------------------------

create or replace function app.feed_outflow_value(
  p_farm_id  uuid,
  p_from     date,
  p_to       date,
  p_currency public.currency_code
)
returns table (layer_value numeric, chick_value numeric, unvalued numeric)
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
    coalesce(sum(v.signed_quantity) filter (where v.cout is null), 0)
  from valorisees v;
$fn$;

comment on function app.feed_outflow_value(uuid, date, date, public.currency_code) is
  'Aliment consommé ou perdu sur la fenêtre, valorisé au coût moyen '
  'pondéré : part pondeuses et commune, part poussins, et quantité sortie '
  'sans prix connu.';

-- SECURITY INVOKER : elles lisent les mouvements à travers RLS, appelées
-- avec les droits du lecteur par les agrégats ci-dessous.
revoke all on function app.item_unit_cost(uuid, date, public.currency_code)
  from public, anon;
grant execute on function app.item_unit_cost(uuid, date, public.currency_code)
  to authenticated;
revoke all on function app.feed_outflow_value(uuid, date, date, public.currency_code)
  from public, anon;
grant execute on function app.feed_outflow_value(uuid, date, date, public.currency_code)
  to authenticated;


-- ---------------------------------------------------------------------
-- 3. La marge suit la consommation
-- ---------------------------------------------------------------------

create or replace function public.finance_by_period(
  p_farm_id uuid,
  p_grain   public.period_grain,
  p_from    date,
  p_to      date
)
returns table (
  period_start date,
  period_end   date,
  currency     public.currency_code,
  expenses     numeric,
  sales        numeric,
  collected    numeric,
  margin       numeric
)
language sql
stable
set search_path = ''
as $fn$
  with devises as (
    select distinct currency from public.expenses where farm_id = p_farm_id
    union
    select distinct currency from public.sales where farm_id = p_farm_id
  ),
  grille as (
    select s.period_start, s.period_end, d.currency,
           greatest(s.period_start, p_from) as du,
           least(s.period_end, p_to)        as au
    from app.period_series(p_grain, p_from, p_to) s
    cross join devises d
  ),
  montants as (
    select
      g.*,
      coalesce((
        select sum(x.amount) from public.expenses x
         where x.farm_id = p_farm_id and x.currency = g.currency
           and x.status = 'confirmed'
           and x.incurred_on between g.du and g.au
      ), 0) as expenses,
      coalesce((
        select sum(x.amount) from public.expenses x
         where x.farm_id = p_farm_id and x.currency = g.currency
           and x.status = 'confirmed'
           and x.inventory_movement_id is not null
           and x.incurred_on between g.du and g.au
      ), 0) as feed_purchases,
      coalesce((
        select sum(v.total_amount) from public.sales v
         where v.farm_id = p_farm_id and v.currency = g.currency
           and v.status = 'confirmed'
           and v.occurred_on between g.du and g.au
      ), 0) as sales,
      coalesce((
        select sum(pa.amount) from public.payments pa
          join public.sales v on v.id = pa.sale_id
         where v.farm_id = p_farm_id and pa.currency = g.currency
           and pa.status = 'confirmed'
           and pa.paid_on between g.du and g.au
      ), 0) as collected
    from grille g
  )
  select
    m.period_start,
    m.period_end,
    m.currency,
    m.expenses,
    m.sales,
    m.collected,
    -- Ventes moins charges : les dépenses payées hors achat d'aliment,
    -- et l'aliment au moment où il sort du stock.
    round(m.sales - (m.expenses - m.feed_purchases)
            - a.layer_value - a.chick_value, 2) as margin
  from montants m
  cross join lateral app.feed_outflow_value(p_farm_id, m.du, m.au, m.currency) a
  order by m.period_start, m.currency;
$fn$;

comment on function public.finance_by_period(uuid, public.period_grain, date, date) is
  'Dépenses payées, ventes, encaissements et marge par période et PAR '
  'DEVISE. La marge retire l''aliment quand il est consommé, pas quand il '
  'est acheté (ADR-045). Seules les écritures confirmées comptent.';


-- ---------------------------------------------------------------------
-- 4. Coût de production par période
--
-- Le type de retour change : la fonction tombe et revient. Les colonnes
-- d'avant gardent leur nom ; `expenses` reste la caisse.
-- ---------------------------------------------------------------------

drop function if exists public.production_cost_by_period(
  uuid, public.period_grain, date, date);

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
           a.layer_value, a.chick_value, a.unvalued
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
    -- Null, et non zéro, quand rien n'a été produit : un coût nul
    -- laisserait croire à une production gratuite.
    round((c.layer_value + c.other_layer)
            / nullif(c.total_eggs::numeric / 30, 0), 2) as cost_per_tray
  from calcul c
  order by c.period_start, c.currency;
$fn$;

comment on function public.production_cost_by_period(
  uuid, public.period_grain, date, date) is
  'Coût de production par période (ADR-045) : aliment consommé valorisé au '
  'coût moyen pondéré, plus les autres dépenses pondeuses et communes. '
  'L''achat d''aliment n''y entre pas : il est du stock. L''élevage des '
  'poussins sort à côté, et la caisse reste dans `expenses`.';

grant execute on function public.production_cost_by_period(
  uuid, public.period_grain, date, date) to authenticated;
