-- La ration se plafonne au stock de sa date (ADR-047)
--
-- Recette du 12 décembre 2026 : des collectes de rattrapage du 7 au 11
-- ont sorti 60 kg chacune, alors que le seul achat d'aliment est daté du
-- 12. Le plafond lisait le stock d'aujourd'hui, pas celui du jour de la
-- collecte : 300 kg sont sortis d'un stock vide, sans prix connu.
--
-- Le plafond est désormais le point bas du stock à partir du jour de la
-- collecte : le stock de ce jour, et celui de chaque date ultérieure qui
-- porte un mouvement. Une ration ne rend donc jamais négatif un stock déjà
-- lu plus tard. La collecte n'est toujours jamais refusée.
--
-- Une consommation annulée (effet net nul) ne bloque plus la ration : sans
-- cela, une collecte effacée puis ressaisie ne sortirait plus rien.


-- Le stock d'un article à la fin d'un jour, et son point bas à partir de
-- ce jour. SECURITY DEFINER : appelé par le déclencheur, qui doit voir
-- tous les mouvements de l'article.
create or replace function app.item_stock_low_point(
  p_item_id uuid,
  p_from    date
)
returns numeric
language sql
stable
security definer
set search_path = ''
as $fn$
  select min((
    select coalesce(sum(case when app.is_entry(m.movement_type)
                             then m.quantity else -m.quantity end), 0)
      from public.inventory_movements m
     where m.item_id = p_item_id
       and m.occurred_on <= d.jour
  ))
  from (
    select p_from as jour
    union
    select distinct m.occurred_on
      from public.inventory_movements m
     where m.item_id = p_item_id
       and m.occurred_on > p_from
  ) d;
$fn$;

comment on function app.item_stock_low_point(uuid, date) is
  'Point bas du stock d''un article à partir d''un jour : le minimum du '
  'stock de ce jour et de chaque date ultérieure qui porte un mouvement.';

revoke all on function app.item_stock_low_point(uuid, date)
  from public, anon, authenticated;


create or replace function app.deduct_ration_on_collection()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_layers  integer;
  v_item    record;
  v_wanted  numeric;
  v_stock   numeric;
  v_qty     numeric;
begin
  -- La saisie d'un membre, pas une écriture système (import, jeu d'essai).
  if (select auth.uid()) is null then
    return new;
  end if;

  v_layers := public.layers_counted_on(new.farm_id, new.collection_date);
  if coalesce(v_layers, 0) <= 0 then
    return new;
  end if;

  for v_item in
    select i.id, i.unit, i.daily_ration_per_hen
      from public.inventory_items i
     where i.farm_id = new.farm_id
       and i.is_active
       and i.category = 'feed'
       and i.livestock_category = 'layer'
       and i.daily_ration_per_hen > 0
     order by i.created_at
     for no key update
  loop
    continue when exists (
      select 1 from public.inventory_movements m
       where m.item_id = v_item.id
         and m.movement_type = 'consumption'
         and m.occurred_on = new.collection_date
         and m.corrects_movement_id is null
         and m.reverses_movement_id is null
         and app.movement_net_effect(m.id) > 0
    );

    v_wanted := round(v_item.daily_ration_per_hen * v_layers, 3);
    v_stock := app.item_stock_low_point(v_item.id, new.collection_date);

    v_qty := least(v_wanted, v_stock);
    continue when v_qty <= 0;

    insert into public.inventory_movements (
      organization_id, farm_id, item_id, movement_type, quantity,
      occurred_on, source, destination, notes, operation_id, created_by
    ) values (
      new.organization_id, new.farm_id, v_item.id, 'consumption', v_qty,
      new.collection_date, 'auto_feed_ratio', 'layer',
      'Ration automatique : ' || app.french_number(v_item.daily_ration_per_hen)
        || ' ' || v_item.unit || ' × ' || v_layers || ' pondeuses'
        || case when v_qty < v_wanted
             then ', limitée au stock (' || app.french_number(v_wanted)
                  || ' ' || v_item.unit || ' prévus)'
             else '' end,
      gen_random_uuid(), (select auth.uid())
    );
  end loop;

  return new;
end;
$fn$;

comment on function app.deduct_ration_on_collection() is
  'À l''enregistrement d''une collecte, sort la ration du jour de chaque '
  'aliment pondeuse, sauf consommation déjà saisie ce jour-là. Plafonnée '
  'au stock de la date et des dates suivantes : la collecte n''est jamais '
  'refusée (ADR-047).';
