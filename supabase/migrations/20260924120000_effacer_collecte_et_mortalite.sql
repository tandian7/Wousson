-- =====================================================================
-- Une collecte ou une mortalite s'efface, et le journal le garde (ADR-028)
--
-- Deux policies `delete`, un garde avant l'effacement, une trace apres.
-- Les autres evenements de cheptel ne s'effacent pas : effacer un arrivage
-- peut rendre un effectif negatif.
-- =====================================================================

-- Le bloc Collecte, ou le responsable par son role : c'est lui qui
-- nettoie ce qu'un membre a mal saisi.
create policy egg_collections_delete on public.egg_collections
  for delete to authenticated
  using (
    app.has_farm_access(farm_id)
    and (
      app.has_duty(organization_id, 'collection')
      or app.has_org_role(organization_id, array['farm_manager']::public.org_role[])
    )
  );

create policy livestock_events_delete on public.livestock_events
  for delete to authenticated
  using (
    event_type = 'mortality'
    and app.has_farm_access(farm_id)
    and (
      app.has_duty(organization_id, 'collection')
      or app.has_org_role(organization_id, array['farm_manager']::public.org_role[])
    )
  );


-- ---------------------------------------------------------------------
-- Le garde
--
-- Les declencheurs d'abonnement et de cloture ne couvrent que `insert or
-- update`, et renvoient `new` : branches sur un `delete`, ils renverraient
-- null et annuleraient l'effacement sans rien dire. D'ou une fonction a
-- part, qui renvoie `old`.
--
-- LA PLATEFORME PASSE OUTRE, comme dans `assert_period_open` : la
-- suppression d'une ferme ou d'une organisation efface aussi ses saisies,
-- y compris dans un mois clos ou sous un abonnement echu. Une session sans
-- utilisateur (migration, maintenance) aussi.
-- ---------------------------------------------------------------------
create or replace function app.guard_entry_delete()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_old jsonb := to_jsonb(old);
begin
  if (select auth.uid()) is null or app.is_platform_admin() then
    return old;
  end if;

  if app.organization_write_locked(old.organization_id) then
    raise exception
      'abonnement échu : la saisie est suspendue, vos données restent consultables. Le responsable de l’organisation peut le renouveler'
      using errcode = '42501';
  end if;

  perform app.assert_period_open(
    (v_old ->> 'farm_id')::uuid,
    (v_old ->> tg_argv[0])::date
  );

  return old;
end;
$fn$;

comment on function app.guard_entry_delete() is
  'Refuse l effacement d une saisie dans un mois clos ou sous abonnement '
  'echu (ADR-028). La colonne de date est passee en argument.';

revoke all on function app.guard_entry_delete()
  from public, anon, authenticated;

create trigger egg_collections_guard_delete
  before delete on public.egg_collections
  for each row execute function app.guard_entry_delete('collection_date');

create trigger livestock_events_guard_delete
  before delete on public.livestock_events
  for each row execute function app.guard_entry_delete('occurred_on');


-- ---------------------------------------------------------------------
-- La trace
--
-- `record_audit` garde la ligne entiere dans `before_data`. Pas pour la
-- plateforme : la suppression d'une ferme trace deja son propre geste, et
-- une ligne par collecte noierait le journal.
-- ---------------------------------------------------------------------
create trigger egg_collections_audit_delete
  after delete on public.egg_collections
  for each row
  when (auth.uid() is not null and not app.is_platform_admin())
  execute function app.record_audit();

create trigger livestock_events_audit_delete
  after delete on public.livestock_events
  for each row
  when (auth.uid() is not null and not app.is_platform_admin())
  execute function app.record_audit();
