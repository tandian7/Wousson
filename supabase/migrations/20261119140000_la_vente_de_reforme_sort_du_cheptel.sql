-- =====================================================================
-- La vente de réforme sort les bêtes du cheptel (ADR-044)
--
-- L'essai du 18 novembre a vendu 5 poules de réforme : l'effectif est
-- resté à 1 047 pondeuses. La vente et le cheptel ne se parlaient pas, et
-- aucun écran ne proposait la réforme seule.
--
-- LE NOMBRE DE BÊTES EST UNE COLONNE, PAS LA QUANTITÉ. Une réforme se vend
-- à la pièce ou au kilo : la quantité facturée ne dit pas combien de
-- poules sont parties. `culled_count` le dit.
--
-- UN SEUL GESTE, UNE SEULE TRANSACTION. Le déclencheur écrit l'événement
-- `culling` avant que la vente n'existe ; si l'effectif passerait sous
-- zéro, la vente est refusée avec lui. Corriger la vente corrige la
-- réforme ; annuler la vente rend les bêtes au cheptel.
-- =====================================================================

-- PAS DE CLÉ ÉTRANGÈRE sur `culling_event_id`. Le déclencheur efface
-- l'événement pendant la mise à jour de la vente qui le désigne ; une
-- action `on delete set null` toucherait cette même ligne en cours de
-- modification, ce que PostgreSQL refuse. Seul le déclencheur l'écrit.
alter table public.sales
  add column culled_count integer,
  add column culling_event_id uuid;

alter table public.sales
  add constraint sales_culled_count_positive
    check (culled_count is null or culled_count > 0),
  add constraint sales_culled_count_is_cull
    check (culled_count is null or sale_type = 'cull_hens');

comment on column public.sales.culled_count is
  'Nombre de pondeuses sorties du cheptel par cette vente de réforme. '
  'Null pour les autres ventes, et pour les réformes antérieures au lien.';
comment on column public.sales.culling_event_id is
  'Événement `culling` écrit par la vente. Tenu par le serveur, jamais '
  'par le client.';


create or replace function app.sync_sale_culling()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_wanted boolean;
  v_floor  integer;
  v_event  uuid;
begin
  -- Le lien appartient au serveur : le client ne le pose ni ne le défait.
  if tg_op = 'INSERT' then
    new.culling_event_id := null;
  else
    new.culling_event_id := old.culling_event_id;
  end if;

  v_wanted := new.sale_type = 'cull_hens'
          and new.culled_count is not null
          and new.status = 'confirmed';

  -- Rien n'a changé de ce qui compte : on garde l'événement tel quel.
  if tg_op = 'UPDATE'
     and new.culling_event_id is not null
     and v_wanted
     and new.culled_count = old.culled_count
     and new.occurred_on = old.occurred_on
     and new.farm_id = old.farm_id then
    return new;
  end if;

  if new.culling_event_id is not null then
    delete from public.livestock_events e where e.id = new.culling_event_id;
    new.culling_event_id := null;
  end if;

  if not v_wanted then
    return new;
  end if;

  select low_count into v_floor
  from app.population_low_point(new.farm_id, 'layer', new.occurred_on);

  insert into public.livestock_events (
    organization_id, farm_id, event_type, category, quantity, occurred_on,
    notes, operation_id, created_by
  ) values (
    new.organization_id, new.farm_id, 'culling', 'layer', new.culled_count,
    new.occurred_on,
    'Réforme vendue' || coalesce(' (' || new.document_number || ')', ''),
    gen_random_uuid(), (select auth.uid())
  )
  returning id into v_event;

  perform app.assert_population_not_negative(
    new.farm_id, 'layer', new.occurred_on, coalesce(v_floor, 0));

  new.culling_event_id := v_event;
  return new;
end;
$fn$;

revoke all on function app.sync_sale_culling() from public, anon, authenticated;

-- « sy » après « su » : les gardes de date, de clôture et d'abonnement
-- ont déjà parlé, et le numéro de facture est posé.
create trigger sales_sync_culling
  before insert or update on public.sales
  for each row execute function app.sync_sale_culling();
