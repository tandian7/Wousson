-- Un œuf est bon ou cassé (ADR-053), première des deux migrations.
--
-- La colonne `egg_collections.dirty` reste en place : l'application en
-- ligne l'envoie encore à chaque collecte. Plus rien ne la lit. Elle
-- tombera dans la migration suivante, une fois la nouvelle version en ligne.
--
-- Aucune collecte n'est réécrite. L'œuf sale déjà saisi redevient bon parce
-- que plus aucun calcul ne lit la colonne. Le réécrire aurait demandé de
-- passer outre la garde d'abonnement de son organisation.


-- Le stock d'œufs vendables (ADR-046) ne retranche plus que les cassés.
create or replace function app.egg_stock_at(
  p_farm_id      uuid,
  p_on_date      date,
  p_exclude_sale uuid default null
)
returns integer
language sql
stable
security definer
set search_path = ''
as $fn$
  select (
    coalesce((
      select sum(c.total_eggs - c.broken)
        from public.egg_collections c
       where c.farm_id = p_farm_id
         and c.collection_date <= p_on_date
    ), 0)
    - coalesce((
      select sum(app.eggs_in_sale(s.quantity, s.unit))
        from public.sales s
       where s.farm_id = p_farm_id
         and s.sale_type = 'eggs'
         and s.status = 'confirmed'
         and s.occurred_on <= p_on_date
         and s.id is distinct from p_exclude_sale
    ), 0)
  )::integer;
$fn$;

revoke all on function app.egg_stock_at(uuid, date, uuid) from public, anon, authenticated;


-- Le suivi par période ne rend plus d'œufs sales. Le type de retour change :
-- la fonction se recrée.
drop function public.production_by_period(uuid, public.period_grain, date, date);

create function public.production_by_period(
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

comment on function public.production_by_period(uuid, public.period_grain, date, date) is
  'Production d''œufs par période : total, alvéoles, unités, cassés. Taux de '
  'ponte = œufs de la période / poules-jours de PONDEUSES, jamais une moyenne '
  'de taux.';

grant execute on function public.production_by_period(uuid, public.period_grain, date, date)
  to authenticated, service_role;
