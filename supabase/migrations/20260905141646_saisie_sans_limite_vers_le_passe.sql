-- =====================================================================
-- La saisie remonte sans limite ; seul demain est ferme
--
-- ADR-015. La fenetre de saisie retroactive -- 92 jours par defaut,
-- reglable de 7 jours a dix ans -- disparait. Ce qu'elle visait, la
-- saisie de memoire, ne se distingue pas d'une saisie relevee : une base
-- ne voit qu'une date. Elle refusait donc aussi bien le cahier veritable
-- que le souvenir approximatif, et le premier est ce qu'un client
-- apporte le jour ou il arrive.
--
-- LE DECLENCHEUR RESTE, IL CHANGE DE REGLE. Une date future n'a aucun
-- usage : on enregistre ce qui a eu lieu. Elle faisait apparaitre dans
-- le selecteur de periode un mois qui n'a pas commence, et faussait deux
-- journees de taux de ponte a la fois. Cette borne ne vivait que dans le
-- calendrier ; un appel direct a l'API posait une collecte en 2030.
-- =====================================================================


-- ---------------------------------------------------------------------
-- La regle, en un seul endroit
--
-- Un seul declencheur pour six tables : la colonne de date se passe en
-- argument. Ecrire six fonctions identiques a un nom de colonne pres,
-- c'est six endroits ou la regle peut diverger.
-- ---------------------------------------------------------------------
create or replace function app.enforce_not_in_future()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_day date := (to_jsonb(new) ->> tg_argv[0])::date;
begin
  -- UNE CORRECTION QUI NE TOUCHE PAS LA DATE RESTE POSSIBLE. Elle l'etait
  -- deja sous la fenetre, et pour la meme raison : sans cela, une ligne
  -- deja fautive deviendrait immodifiable.
  if tg_op = 'UPDATE'
     and v_day is not distinct from (to_jsonb(old) ->> tg_argv[0])::date then
    return new;
  end if;

  if v_day > current_date then
    raise exception
      'date future : le % n''a pas encore eu lieu',
      to_char(v_day, 'DD/MM/YYYY')
      using errcode = '22023';
  end if;

  return new;
end;
$fn$;

comment on function app.enforce_not_in_future() is
  'Declencheur generique : refuse une ecriture datee de demain ou plus '
  'tard. La colonne de date est passee en argument. Le passe n''est pas '
  'borne (ADR-015).';

-- `proacl` nul vaut EXECUTE TO PUBLIC : une fonction de declencheur
-- sans revocation serait appelable directement.
revoke all on function app.enforce_not_in_future()
  from public, anon, authenticated;


-- ---------------------------------------------------------------------
-- Les six tables datees
-- ---------------------------------------------------------------------
drop trigger if exists egg_collections_backfill_window on public.egg_collections;
drop trigger if exists livestock_events_backfill_window on public.livestock_events;
drop trigger if exists inventory_movements_backfill_window on public.inventory_movements;
drop trigger if exists expenses_backfill_window on public.expenses;
drop trigger if exists sales_backfill_window on public.sales;
drop trigger if exists payments_backfill_window on public.payments;

create trigger egg_collections_future_date
  before insert or update on public.egg_collections
  for each row execute function app.enforce_not_in_future('collection_date');

create trigger livestock_events_future_date
  before insert or update on public.livestock_events
  for each row execute function app.enforce_not_in_future('occurred_on');

create trigger inventory_movements_future_date
  before insert or update on public.inventory_movements
  for each row execute function app.enforce_not_in_future('occurred_on');

create trigger expenses_future_date
  before insert or update on public.expenses
  for each row execute function app.enforce_not_in_future('incurred_on');

create trigger sales_future_date
  before insert or update on public.sales
  for each row execute function app.enforce_not_in_future('occurred_on');

create trigger payments_future_date
  before insert or update on public.payments
  for each row execute function app.enforce_not_in_future('paid_on');

drop function if exists app.enforce_backfill_window();
drop function if exists app.assert_within_backfill_window(uuid, date);


-- ---------------------------------------------------------------------
-- Le reglage disparait
--
-- `set_operational_settings` perd un argument : PostgreSQL ne sait pas
-- le faire par `create or replace`. On la remplace.
-- ---------------------------------------------------------------------
drop function if exists public.set_operational_settings(integer, integer);

create or replace function public.set_operational_settings(
  p_receivable_due_days integer default null
)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_user uuid := (select auth.uid());
  v_org  uuid;
  v_row  public.organizations%rowtype;
begin
  if v_user is null then
    raise exception 'authentification requise'
      using errcode = '42501';
  end if;

  select om.organization_id
    into v_org
  from public.organization_members om
  where om.user_id = v_user
    and om.status = 'active'
    and om.role = 'farm_manager'
  order by om.created_at
  limit 1;

  if v_org is null then
    raise exception 'reserve au responsable de l''organisation'
      using errcode = '42501';
  end if;

  update public.organizations o
     set receivable_due_days = coalesce(
           p_receivable_due_days, o.receivable_due_days)
   where o.id = v_org
  returning * into v_row;

  return jsonb_build_object(
    'receivable_due_days', v_row.receivable_due_days
  );
end;
$fn$;

comment on function public.set_operational_settings(integer) is
  'Reglages d''exploitation de l''organisation de l''appelant. Reserve au '
  'responsable. Un argument omis laisse la valeur en place.';

revoke all on function public.set_operational_settings(integer)
  from public, anon;
grant execute on function public.set_operational_settings(integer)
  to authenticated;


create or replace function public.current_user_context()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_user_id uuid := (select auth.uid());
  v_membership record;
  v_org_name text;
  v_org_currency text;
  v_due_days integer;
  v_farm_ids uuid[] := array[]::uuid[];
begin
  if v_user_id is null then
    return jsonb_build_object('authenticated', false);
  end if;

  select om.organization_id, om.role, om.status, om.created_at
  into v_membership
  from public.organization_members om
  where om.user_id = v_user_id and om.status = 'active'
  order by om.created_at
  limit 1;

  if v_membership.organization_id is not null then
    select o.name, o.default_currency, o.receivable_due_days
    into v_org_name, v_org_currency, v_due_days
    from public.organizations o
    where o.id = v_membership.organization_id;

    v_farm_ids := app.current_user_farm_ids();
  end if;

  return jsonb_build_object(
    'authenticated', true,
    'user_id', v_user_id,
    'email', (select p.email from public.profiles p where p.id = v_user_id),
    'full_name', (select p.full_name from public.profiles p where p.id = v_user_id),
    'is_platform_admin', app.is_platform_admin(),
    'organization_id', v_membership.organization_id,
    'organization_name', v_org_name,
    'organization_currency', v_org_currency,
    'receivable_due_days', v_due_days,
    'role', v_membership.role,
    'status', v_membership.status,
    'member_since', v_membership.created_at,
    'farm_ids', to_jsonb(coalesce(v_farm_ids, array[]::uuid[]))
  );
end;
$fn$;

-- La colonne en dernier : les deux fonctions qui la lisaient ne la lisent
-- plus.
alter table public.organizations
  drop constraint if exists organizations_backfill_days_range;

alter table public.organizations
  drop column if exists backfill_days;
