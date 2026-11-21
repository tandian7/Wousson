-- =====================================================================
-- La collecte déduit la ration (ADR-047)
--
-- `CLAUDE.md` : « consommation d'aliment déductible automatiquement d'un
-- ratio ». L'essai du 21 novembre 2026 a constaté que le stock d'aliment
-- ne baissait que si la consommation était saisie à la main ; et depuis
-- l'ADR-045, une consommation oubliée est une charge oubliée.
--
-- LA COLLECTE EST LE GESTE QUOTIDIEN, ET IL N'Y A PAS D'ORDONNANCEUR
-- (ADR-012). Quand la collecte d'un jour est enregistrée, chaque aliment
-- pondeuse de la ferme qui déclare sa ration sort de
-- « ration × pondeuses comptées ce jour-là » (la même base que le taux de
-- ponte), daté du jour de la collecte.
--
-- CE QUE LA DÉDUCTION NE FAIT JAMAIS :
--   * doubler une saisie : si une consommation de cet aliment existe déjà
--     ce jour-là, manuelle ou automatique, rien n'est déduit ;
--   * refuser la collecte : elle est plafonnée au stock disponible, et
--     rien n'est déduit d'un stock vide. Perdre un comptage d'œufs à cause
--     de l'aliment serait le mauvais arbitrage ;
--   * se cacher : le mouvement porte `source = 'auto_feed_ratio'` et une
--     note qui dit son calcul. Il se corrige comme les autres (ADR-036).
--
-- Les poussins ne ramassent pas d'œufs : leur aliment reste en saisie.
-- =====================================================================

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
    );

    v_wanted := round(v_item.daily_ration_per_hen * v_layers, 3);

    select coalesce(sum(case
             when m.movement_type in ('purchase', 'adjustment_in', 'transfer_in')
               then m.quantity else -m.quantity end), 0)
      into v_stock
      from public.inventory_movements m
     where m.item_id = v_item.id;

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
  'au stock : la collecte n''est jamais refusée (ADR-047).';

revoke all on function app.deduct_ration_on_collection()
  from public, anon, authenticated;

create trigger egg_collections_deduct_ration
  after insert on public.egg_collections
  for each row execute function app.deduct_ration_on_collection();
