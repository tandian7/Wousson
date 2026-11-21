-- =====================================================================
-- Le stock d'œufs (ADR-046)
--
-- L'essai du 21 novembre 2026 a pu saisir la vente de 5 000 alvéoles
-- contre 58 ramassées. Aucun stock d'œufs n'existait : la vente ne
-- connaissait pas la collecte.
--
-- PAS DE TABLE, UN CALCUL (ADR-003). Le stock d'un jour est ce qui a été
-- ramassé de vendable jusqu'à ce jour (œufs cassés et sales retirés), moins
-- ce qui a été vendu jusqu'à ce jour. Une alvéole vaut 30 œufs ; une vente
-- à l'unité compte ses œufs un par un. Une vente d'œufs dans une autre
-- unité (au kilo, au carton) ne se convertit pas : elle n'est pas comptée,
-- plutôt que comptée faux.
--
-- LA VENTE EST REFUSÉE SI ELLE REND LE STOCK NÉGATIF, À SA DATE OU À UNE
-- DATE ULTÉRIEURE : vendre le 10 ce qui a déjà été vendu le 12 laisserait
-- le 12 sans œufs. Un historique déjà négatif ne bloque pas tout : seule
-- une vente qui l'aggrave sous zéro est refusée, comme pour le cheptel
-- (ADR-037). Corriger ou supprimer une collecte n'est jamais refusé.
-- =====================================================================

create or replace function app.eggs_in_sale(p_quantity numeric, p_unit text)
returns integer
language sql
immutable
set search_path = ''
as $fn$
  select case app.canonical_unit(p_unit)
           when 'alveole' then round(p_quantity * 30)::integer
           when 'alveoles' then round(p_quantity * 30)::integer
           when 'unite' then round(p_quantity)::integer
           when 'oeuf' then round(p_quantity)::integer
           when 'oeufs' then round(p_quantity)::integer
           when 'œuf' then round(p_quantity)::integer
           when 'œufs' then round(p_quantity)::integer
           else 0
         end;
$fn$;

comment on function app.eggs_in_sale(numeric, text) is
  'Œufs que représente une vente : 30 par alvéole, un par unité. Zéro '
  'dans toute autre unité, qui ne se convertit pas.';

revoke all on function app.eggs_in_sale(numeric, text) from public, anon, authenticated;


-- Le stock d'œufs vendables d'une ferme à la fin d'un jour.
--
-- SECURITY DEFINER, ET C'EST VOULU : la garde de vente doit voir toute la
-- collecte de la ferme, y compris celle d'un membre dont le vendeur ne lit
-- pas l'historique. La porte publique, plus bas, vérifie l'accès.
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
      select sum(c.total_eggs - c.broken - c.dirty)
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


-- Le point bas du stock à partir d'un jour : le stock ne baisse qu'aux
-- dates qui portent une vente, on prend le minimum sur celles-là.
create or replace function app.egg_stock_low_point(
  p_farm_id      uuid,
  p_from         date,
  p_exclude_sale uuid default null,
  out low_day    date,
  out low_count  integer
)
language sql
stable
security definer
set search_path = ''
as $fn$
  select d.jour, app.egg_stock_at(p_farm_id, d.jour, p_exclude_sale)
  from (
    select p_from as jour
    union
    select distinct s.occurred_on
      from public.sales s
     where s.farm_id = p_farm_id
       and s.sale_type = 'eggs'
       and s.status = 'confirmed'
       and s.occurred_on >= p_from
  ) d
  order by 2, 1
  limit 1;
$fn$;

revoke all on function app.egg_stock_low_point(uuid, date, uuid)
  from public, anon, authenticated;


create or replace function app.guard_egg_stock()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_eggs integer;
  v_low  record;
begin
  -- Comme les autres gardes de saisie : une écriture système (import,
  -- jeu d'essai, console) passe ; seule la saisie d'un membre est gardée.
  if (select auth.uid()) is null
     or new.sale_type <> 'eggs' or new.status <> 'confirmed' then
    return new;
  end if;

  v_eggs := app.eggs_in_sale(new.quantity, new.unit);
  if v_eggs = 0 then
    return new;
  end if;

  -- Une correction qui ne change ni la quantité, ni la date, ni la ferme,
  -- ni le statut n'a rien à vérifier.
  if tg_op = 'UPDATE'
     and old.status = 'confirmed'
     and old.sale_type = 'eggs'
     and old.farm_id = new.farm_id
     and old.occurred_on = new.occurred_on
     and app.eggs_in_sale(old.quantity, old.unit) >= v_eggs then
    return new;
  end if;

  select * into v_low
  from app.egg_stock_low_point(
    new.farm_id, new.occurred_on,
    case when tg_op = 'UPDATE' then old.id end);

  if v_low.low_count - v_eggs < least(v_low.low_count, 0) then
    raise exception
      'stock d’œufs insuffisant : % œufs disponibles le %, la vente en demande %',
      greatest(v_low.low_count, 0), to_char(v_low.low_day, 'DD/MM/YYYY'), v_eggs
      using errcode = '23514',
            hint = 'enregistrer d’abord la collecte du jour, ou vendre au plus le stock disponible';
  end if;

  return new;
end;
$fn$;

revoke all on function app.guard_egg_stock() from public, anon, authenticated;

create trigger sales_egg_stock
  before insert or update on public.sales
  for each row execute function app.guard_egg_stock();


-- ---------------------------------------------------------------------
-- La porte de l'application : le stock d'un jour, pour une ferme lisible
-- ---------------------------------------------------------------------

create or replace function public.egg_stock(p_farm_id uuid, p_on_date date)
returns integer
language plpgsql
stable
security definer
set search_path = ''
as $fn$
begin
  if not app.has_farm_access(p_farm_id) then
    raise exception 'ferme inaccessible' using errcode = '42501';
  end if;
  return (select low_count from app.egg_stock_low_point(p_farm_id, p_on_date));
end;
$fn$;

comment on function public.egg_stock(uuid, date) is
  'Œufs vendables d''une ferme à une date, sans entamer ce qui est déjà '
  'vendu après (point bas à partir de cette date). ADR-046.';

revoke all on function public.egg_stock(uuid, date) from public, anon;
grant execute on function public.egg_stock(uuid, date) to authenticated;
