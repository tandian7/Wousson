-- =====================================================================
-- Une mise en ponte compte à partir du lendemain
--
-- L'essai du 18 novembre a saisi la collecte (855 œufs, 85,5 %), puis
-- mis 50 poussins en ponte le même jour : le taux de la collecte déjà
-- faite est tombé à 81,7 %. Ces 50 bêtes n'avaient pas pondu un seul des
-- œufs ramassés.
--
-- Le dénominateur d'un jour est l'effectif de pondeuses de ce jour,
-- MOINS celles qui y sont entrées par une mise en ponte. L'arrivage du
-- jour, lui, compte : une mise en place de pondeuses déjà en ponte
-- ramasse dès le premier soir.
-- =====================================================================

create or replace function public.layers_counted_on(
  p_farm_id uuid,
  p_on_date date
)
returns integer
language sql
stable
set search_path = ''
as $fn$
  select public.farm_population_at(p_farm_id, p_on_date, 'layer')
       - coalesce((
           select sum(e.quantity)::integer
             from public.livestock_events e
            where e.farm_id = p_farm_id
              and e.occurred_on = p_on_date
              and e.event_type = 'laying_start_in'
         ), 0);
$fn$;

comment on function public.layers_counted_on(uuid, date) is
  'Pondeuses au dénominateur du taux de ponte d''un jour : l''effectif du '
  'jour, sans les bêtes mises en ponte ce jour-là.';

grant execute on function public.layers_counted_on(uuid, date) to authenticated;


create or replace view public.daily_laying_rates
with (security_invoker = true)
as
select
  c.organization_id,
  c.farm_id,
  c.collection_date,
  c.total_eggs,
  public.layers_counted_on(c.farm_id, c.collection_date) as hens_present,
  round(
    (c.total_eggs::numeric * 100)
      / nullif(public.layers_counted_on(c.farm_id, c.collection_date), 0),
    2
  ) as laying_rate_percent
from public.egg_collections c;


create or replace function public.production_by_period(
  p_farm_id uuid,
  p_grain   public.period_grain,
  p_from    date,
  p_to      date
)
returns table (
  period_start        date,
  period_end          date,
  total_eggs          bigint,
  trays               bigint,
  units               bigint,
  broken              bigint,
  dirty               bigint,
  collection_days     integer,
  laying_rate_percent numeric
)
language sql
stable
set search_path = ''
as $fn$
  select
    s.period_start,
    s.period_end,
    coalesce(sum(c.total_eggs), 0)::bigint as total_eggs,
    coalesce(sum(c.trays), 0)::bigint      as trays,
    coalesce(sum(c.units), 0)::bigint      as units,
    coalesce(sum(c.broken), 0)::bigint     as broken,
    coalesce(sum(c.dirty), 0)::bigint      as dirty,
    count(c.id)::integer                   as collection_days,
    round(
      (coalesce(sum(c.total_eggs), 0)::numeric * 100)
        / nullif(sum(public.layers_counted_on(p_farm_id, c.collection_date)), 0),
      2
    ) as laying_rate_percent
  from app.period_series(p_grain, p_from, p_to) s
  left join public.egg_collections c
    on c.farm_id = p_farm_id
   and c.collection_date between s.period_start and s.period_end
   and c.collection_date between p_from and p_to
  group by s.period_start, s.period_end
  order by s.period_start;
$fn$;
