-- Annuler une vente annule ses règlements (ADR-059)
--
-- Recette du 12 décembre 2026 : une réforme vendue comptant ne s'annulait
-- pas. `guard_sale_covers_payments` (ADR-016) exige que plus aucun argent
-- confirmé ne soit rattaché à une vente qui sort des comptes, et
-- l'application n'offrait aucun moyen de contre-passer un règlement.
--
-- `cancel_sale` annule, dans une transaction, les règlements confirmés puis
-- la vente. La garde reste telle quelle : elle voit zéro encaissé. Les
-- déclencheurs existants tiennent le mois clos, l'abonnement et la réforme
-- (ADR-044). Rétablir une vente ne rétablit pas ses règlements.


create or replace function public.cancel_sale(p_sale_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_user     uuid := (select auth.uid());
  v_sale     public.sales%rowtype;
  v_payments integer;
begin
  select * into v_sale from public.sales s where s.id = p_sale_id;
  if not found then
    raise exception 'Vente introuvable' using errcode = '42501';
  end if;

  -- Les droits avant le verrou : un appelant d'une autre organisation ne
  -- bloque jamais une ligne qui n'est pas la sienne.
  perform app.require_farm_duty(v_sale.farm_id, 'sales');

  -- Deux appareils qui annulent la même vente passent l'un après l'autre,
  -- et le second relit l'état laissé par le premier.
  select * into v_sale
  from public.sales s
  where s.id = p_sale_id
  for update;

  if v_sale.status = 'cancelled' then
    return jsonb_build_object(
      'sale_id', v_sale.id,
      'cancelled_payments', 0,
      'already_cancelled', true);
  end if;

  if v_sale.status = 'reversed' then
    raise exception 'Cette vente est contre-passée : elle ne s’annule plus'
      using errcode = '22023';
  end if;

  update public.payments p
     set status = 'cancelled',
         updated_by = v_user,
         updated_at = now()
   where p.sale_id = v_sale.id
     and p.status = 'confirmed';
  get diagnostics v_payments = row_count;

  update public.sales s
     set status = 'cancelled',
         updated_by = v_user,
         updated_at = now()
   where s.id = v_sale.id;

  return jsonb_build_object(
    'sale_id', v_sale.id,
    'cancelled_payments', v_payments,
    'already_cancelled', false);
end;
$fn$;

comment on function public.cancel_sale(uuid) is
  'Annule une vente et ses règlements confirmés dans une transaction '
  '(ADR-059). Idempotente : une vente déjà annulée est rendue telle quelle.';

revoke all on function public.cancel_sale(uuid) from public, anon;
grant execute on function public.cancel_sale(uuid) to authenticated;


-- La trace : chaque changement de statut d'une vente ou d'un règlement,
-- avec la ligne d'avant. Pas pour la plateforme, dont la suppression trace
-- déjà son propre geste.
create trigger sales_audit_status
  after update of status on public.sales
  for each row
  when (old.status is distinct from new.status
        and auth.uid() is not null and not app.is_platform_admin())
  execute function app.record_audit();

create trigger payments_audit_status
  after update of status on public.payments
  for each row
  when (old.status is distinct from new.status
        and auth.uid() is not null and not app.is_platform_admin())
  execute function app.record_audit();
