-- Effacer une collecte rend la ration qu'elle a sortie (ADR-028, ADR-047)
--
-- Recette du 12 décembre 2026 : la collecte du 9 a été effacée, et la
-- ration qu'elle avait sortie (bon BS-2026-000004, 60 kg) est restée. Le
-- stock affichait 620 kg au lieu de 680, et la consommation du 9 restait
-- comptée au coût.
--
-- Dans la même transaction que l'effacement, chaque ration automatique du
-- jour reçoit son annulation, comme `cancel_stock_movement` l'écrit
-- (ADR-036) : une entrée liée par `reverses_movement_id`, de l'effet net
-- actuel, datée du jour où l'on efface. La sortie d'origine reste dans
-- l'historique, barrée ; rien ne s'efface du stock. Une ration déjà
-- annulée à la main n'est pas annulée deux fois.
--
-- La plateforme passe outre, comme pour la trace de l'effacement : la
-- suppression d'une ferme emporte ses mouvements.

create or replace function app.return_ration_on_collection_delete()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_movement public.inventory_movements%rowtype;
  v_net      numeric;
begin
  for v_movement in
    select m.*
      from public.inventory_movements m
     where m.farm_id = old.farm_id
       and m.source = 'auto_feed_ratio'
       and m.movement_type = 'consumption'
       and m.occurred_on = old.collection_date
       and m.corrects_movement_id is null
       and m.reverses_movement_id is null
     order by m.created_at
     for update
  loop
    continue when exists (
      select 1 from public.inventory_movements r
       where r.reverses_movement_id = v_movement.id
    );

    v_net := app.movement_net_effect(v_movement.id);
    continue when v_net <= 0;

    insert into public.inventory_movements (
      organization_id, farm_id, item_id, movement_type, quantity,
      occurred_on, reverses_movement_id, notes, operation_id, created_by
    ) values (
      v_movement.organization_id, v_movement.farm_id, v_movement.item_id,
      'adjustment_in', v_net, current_date, v_movement.id,
      'Collecte du ' || to_char(old.collection_date, 'DD/MM/YYYY')
        || ' effacée : ration rendue',
      gen_random_uuid(), (select auth.uid())
    );
  end loop;

  return old;
end;
$fn$;

comment on function app.return_ration_on_collection_delete() is
  'À l''effacement d''une collecte, annule par un mouvement lié chaque '
  'ration automatique sortie ce jour-là (ADR-036, ADR-047).';

revoke all on function app.return_ration_on_collection_delete()
  from public, anon, authenticated;

create trigger egg_collections_return_ration
  after delete on public.egg_collections
  for each row
  when (auth.uid() is not null and not app.is_platform_admin())
  execute function app.return_ration_on_collection_delete();
