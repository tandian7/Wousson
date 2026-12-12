-- Les refus du stock et des ventes commencent par une majuscule
--
-- Un message levé par une fonction PostgreSQL s'affiche tel quel chez le
-- client (`user_message.dart`). Recette du 12 décembre 2026 : « stock
-- d’œufs insuffisant : 2167 œufs disponibles… », phrase sans majuscule.
--
-- Les fonctions du stock d'œufs, du stock d'aliment et des ventes sont
-- recréées à l'identique de leur dernière version, seule l'initiale de
-- leurs messages change. `app.guard_feed_purchase_columns`, réécrite par
-- 20261212160000, n'est pas reprise ici.

-- app.guard_egg_stock (dernière version : 20261121100000_le_stock_d_oeufs.sql)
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
      'Stock d’œufs insuffisant : % œufs disponibles le %, la vente en demande %',
      greatest(v_low.low_count, 0), to_char(v_low.low_day, 'DD/MM/YYYY'), v_eggs
      using errcode = '23514',
            hint = 'enregistrer d’abord la collecte du jour, ou vendre au plus le stock disponible';
  end if;

  return new;
end;
$fn$;

-- app.guard_stock_not_negative (dernière version : 20261013100000_le_stock_ne_passe_pas_sous_zero.sql)
create or replace function app.guard_stock_not_negative()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_disponible numeric;
begin
  -- Une entree ne peut pas vider un stock.
  if new.movement_type in ('purchase', 'adjustment_in', 'transfer_in') then
    return new;
  end if;

  perform 1
  from public.inventory_items i
  where i.id = new.item_id
  for no key update;

  -- Meme regle de signe que la vue `inventory_levels`.
  select coalesce(sum(
           case
             when m.movement_type in ('purchase', 'adjustment_in', 'transfer_in')
               then m.quantity
             else -m.quantity
           end
         ), 0)
    into v_disponible
  from public.inventory_movements m
  where m.item_id = new.item_id;

  if new.quantity > v_disponible then
    raise exception
      'Stock insuffisant : % disponible, % demandé',
      trim_scale(greatest(v_disponible, 0)), trim_scale(new.quantity)
      using errcode = '23514',
            hint = 'enregistrer d’abord une entrée, ou sortir au plus le stock disponible';
  end if;

  return new;
end;
$fn$;

-- app.guard_sale_covers_payments (dernière version : 20260921100001_les_messages_du_serveur_parlent_francais.sql)
create or replace function app.guard_sale_covers_payments()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_regle numeric(16, 2);
begin
  select coalesce(sum(p.amount), 0)
    into v_regle
  from public.payments p
  where p.sale_id = new.id
    and p.status = 'confirmed';

  if v_regle = 0 then
    return null;
  end if;

  if new.status <> 'confirmed' then
    raise exception
      'Cette vente porte % déjà encaissé : contre-passer les règlements '
      'avant de la sortir des comptes',
      v_regle
      using errcode = '23514';
  end if;

  if new.total_amount < v_regle then
    raise exception
      'Cette vente tomberait à % alors que % a déjà été encaissé',
      new.total_amount, v_regle
      using errcode = '23514',
            hint = 'contre-passer un reglement avant de baisser le montant';
  end if;

  return null;
end;
$function$
;

-- app.guard_payment_within_sale_total (dernière version : 20260921100001_les_messages_du_serveur_parlent_francais.sql)
create or replace function app.guard_payment_within_sale_total()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_total numeric(16, 2);
  v_autres numeric(16, 2);
begin
  -- UN PAIEMENT QUI NE COMPTE PAS NE PEUT PAS DEPASSER. Brouillon,
  -- annule, contre-passe : `sale_balances` les ignore, cette regle aussi.
  -- Le passage de `draft` a `confirmed` repasse ici, et c'est la que le
  -- controle mord.
  if new.status <> 'confirmed' then
    return new;
  end if;

  select s.total_amount
    into v_total
  from public.sales s
  where s.id = new.sale_id
  for no key update;

  -- Vente absente : la cle etrangere `payments_sale_fkey` tranchera, et
  -- son message est plus clair que le notre.
  if v_total is null then
    return new;
  end if;

  -- `p.id <> new.id` : sur une modification, la ligne en cours de
  -- reecriture ne doit pas se compter deux fois. Sur une insertion, la
  -- ligne n'existe pas encore et l'exclusion ne retire rien.
  select coalesce(sum(p.amount), 0)
    into v_autres
  from public.payments p
  where p.sale_id = new.sale_id
    and p.status = 'confirmed'
    and p.id <> new.id;

  if v_autres + new.amount > v_total then
    raise exception
      'Ce règlement porterait le total encaissé à % pour une vente de %',
      v_autres + new.amount, v_total
      using errcode = '23514',
            hint = 'saisir au plus le solde restant, ou contre-passer un '
                   'reglement precedent';
  end if;

  return new;
end;
$function$
;

-- public.record_sale (dernière version : 20261123100000_le_carnet_des_partenaires.sql)
create or replace function public.record_sale(
  p_farm_id        uuid,
  p_sale_type      public.sale_type,
  p_quantity       numeric,
  p_unit           text,
  p_unit_price     numeric,
  p_occurred_on    date,
  p_operation_id   uuid,
  p_contact_id     uuid default null,
  p_customer_name  text default null,
  p_customer_phone text default null,
  p_culled_count   integer default null,
  p_paid_amount    numeric default 0,
  p_payment_method text default 'cash'
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_user     uuid := (select auth.uid());
  v_org      uuid := app.require_farm_duty(p_farm_id, 'sales');
  v_existing public.sales%rowtype;
  v_contact  public.contacts%rowtype;
  v_currency public.currency_code;
  v_name     text := nullif(btrim(p_customer_name), '');
  v_phone    text := nullif(btrim(p_customer_phone), '');
  v_paid     numeric := coalesce(p_paid_amount, 0);
  v_sale     uuid;
  v_payment  uuid;
begin
  select * into v_existing
  from public.sales s
  where s.organization_id = v_org and s.operation_id = p_operation_id;

  if found then
    return jsonb_build_object(
      'sale_id', v_existing.id,
      'payment_id', (select p.id from public.payments p
                      where p.sale_id = v_existing.id
                      order by p.created_at limit 1));
  end if;

  if p_contact_id is not null then
    select * into v_contact
    from public.contacts c
    where c.id = p_contact_id and c.organization_id = v_org;

    if not found then
      raise exception 'Cette fiche n’appartient pas à votre organisation'
        using errcode = '42501';
    end if;

    v_name := v_contact.name;
    v_phone := v_contact.phone;

    if not v_contact.is_customer then
      update public.contacts set is_customer = true where id = v_contact.id;
    end if;
  end if;

  if v_paid < 0 then
    raise exception 'Un règlement n’est jamais négatif' using errcode = '22023';
  end if;

  if p_contact_id is null and coalesce(p_quantity * p_unit_price, 0) > v_paid then
    raise exception 'Une vente à crédit nomme son client : choisissez ou créez sa fiche'
      using errcode = '23514';
  end if;

  select o.default_currency into v_currency
  from public.organizations o where o.id = v_org;

  insert into public.sales
    (organization_id, farm_id, sale_type, quantity, unit, unit_price,
     currency, status, occurred_on, customer_name, customer_phone,
     contact_id, culled_count, operation_id, created_by, updated_by)
  values
    (v_org, p_farm_id, p_sale_type, p_quantity, p_unit, p_unit_price,
     v_currency, 'confirmed', p_occurred_on, v_name, v_phone,
     p_contact_id,
     case when p_sale_type = 'cull_hens' then p_culled_count end,
     p_operation_id, v_user, v_user)
  returning id into v_sale;

  if v_paid > 0 then
    insert into public.payments
      (organization_id, sale_id, amount, currency, method, paid_on,
       operation_id, created_by, updated_by)
    values
      (v_org, v_sale, v_paid, v_currency, p_payment_method, p_occurred_on,
       gen_random_uuid(), v_user, v_user)
    returning id into v_payment;
  end if;

  return jsonb_build_object('sale_id', v_sale, 'payment_id', v_payment);
end;
$fn$;

-- app.guard_movement_links (dernière version : 20261013120000_l_achat_d_aliment_entre_en_stock.sql)
create or replace function app.guard_movement_links()
returns trigger
language plpgsql
set search_path = ''
as $fn$
begin
  if current_user not in ('authenticated', 'anon') then
    return new;
  end if;

  if new.expense_id is not null
     or new.corrects_movement_id is not null
     or new.reverses_movement_id is not null then
    raise exception 'Une correction ou une annulation passe par la fiche du mouvement'
      using errcode = '42501';
  end if;

  if new.movement_type = 'purchase' and exists (
    select 1 from public.inventory_items i
     where i.id = new.item_id and i.category = 'feed'
  ) then
    raise exception 'Un achat d’aliment s’enregistre dans Dépenses'
      using errcode = '42501',
            hint = 'la dépense fait entrer l’aliment en stock';
  end if;

  return new;
end;
$fn$;

-- app.guard_stock_opening (dernière version : 20261013120000_l_achat_d_aliment_entre_en_stock.sql)
create or replace function app.guard_stock_opening()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  if not new.is_opening then
    return new;
  end if;

  -- Meme verrou que la garde de stock : deux stocks initiaux simultanes
  -- se suivent, et le second voit le premier.
  perform 1 from public.inventory_items i
   where i.id = new.item_id
   for no key update;

  if exists (
    select 1 from public.inventory_movements m where m.item_id = new.item_id
  ) then
    raise exception 'Cet article a déjà un stock : enregistrer une correction en hausse'
      using errcode = '23505';
  end if;

  return new;
end;
$fn$;

-- app.guard_item_name (dernière version : 20261013120000_l_achat_d_aliment_entre_en_stock.sql)
create or replace function app.guard_item_name()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  if exists (
    select 1 from public.inventory_items i
     where i.farm_id = new.farm_id
       and i.id <> new.id
       and lower(regexp_replace(btrim(i.name), '\s+', ' ', 'g'))
         = lower(regexp_replace(btrim(new.name), '\s+', ' ', 'g'))
  ) then
    raise exception 'Un article porte déjà ce nom dans cette ferme'
      using errcode = '23505';
  end if;
  return new;
end;
$fn$;

-- app.require_reason (dernière version : 20261013120000_l_achat_d_aliment_entre_en_stock.sql)
create or replace function app.require_reason(p_reason text)
returns text
language plpgsql
immutable
set search_path = ''
as $fn$
begin
  if nullif(btrim(p_reason), '') is null then
    raise exception 'Une justification est obligatoire' using errcode = '22023';
  end if;
  return btrim(p_reason);
end;
$fn$;

-- app.feed_purchase_quantity (dernière version : 20261013120000_l_achat_d_aliment_entre_en_stock.sql)
create or replace function app.feed_purchase_quantity(
  p_item_unit text,
  p_count     numeric,
  p_size      numeric,
  p_unit      text,
  out quantity numeric,
  out factor   numeric
)
language plpgsql
immutable
set search_path = ''
as $fn$
begin
  if p_count is null or p_count <= 0 or (p_size is not null and p_size <= 0) then
    raise exception 'La quantité achetée doit être positive' using errcode = '22023';
  end if;

  factor := app.unit_factor(p_unit, p_item_unit);
  if factor is null then
    raise exception 'Conversion impossible : % ne se convertit pas en %', p_unit, p_item_unit
      using errcode = '22023';
  end if;

  quantity := round(p_count * coalesce(p_size, 1) * factor, 3);
  if quantity <= 0 then
    raise exception 'La quantité achetée doit être positive' using errcode = '22023';
  end if;
end;
$fn$;

-- public.record_feed_purchase (dernière version : 20261013120000_l_achat_d_aliment_entre_en_stock.sql)
create or replace function public.record_feed_purchase(
  p_farm_id            uuid,
  p_item_id            uuid,
  p_amount             numeric,
  p_incurred_on        date,
  p_package_count      numeric,
  p_package_unit       text,
  p_operation_id       uuid,
  p_package_size       numeric default null,
  p_package_container  text default null,
  p_livestock_category public.livestock_category default null,
  p_supplier           text default null,
  p_description        text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_user     uuid := (select auth.uid());
  v_org      uuid := app.require_farm_duty(p_farm_id, 'expenses');
  v_item     public.inventory_items%rowtype;
  v_existing public.expenses%rowtype;
  v_currency public.currency_code;
  v_quantity numeric;
  v_factor   numeric;
  v_expense  uuid;
  v_movement uuid;
begin
  select * into v_existing
  from public.expenses e
  where e.organization_id = v_org and e.operation_id = p_operation_id;

  if found then
    return jsonb_build_object(
      'expense_id', v_existing.id,
      'movement_id', v_existing.inventory_movement_id);
  end if;

  if p_amount is null or p_amount <= 0 then
    raise exception 'Une dépense porte un montant strictement positif'
      using errcode = '22023';
  end if;

  select * into v_item
  from public.inventory_items i
  where i.id = p_item_id and i.farm_id = p_farm_id;

  if not found or v_item.category <> 'feed' then
    raise exception 'Choisir un article d’aliment de cette ferme' using errcode = '22023';
  end if;

  select q.quantity, q.factor into v_quantity, v_factor
  from app.feed_purchase_quantity(
    v_item.unit, p_package_count, p_package_size, p_package_unit) q;

  select o.default_currency into v_currency
  from public.organizations o where o.id = v_org;

  insert into public.expenses
    (organization_id, farm_id, category, amount, currency, status,
     incurred_on, supplier, description, livestock_category,
     purchase_item_id, purchase_quantity, package_count, package_size,
     package_unit, package_container, conversion_factor,
     operation_id, created_by, updated_by)
  values
    (v_org, p_farm_id, 'feed', p_amount, v_currency, 'confirmed',
     p_incurred_on, nullif(btrim(p_supplier), ''), nullif(btrim(p_description), ''),
     p_livestock_category,
     p_item_id, v_quantity, p_package_count, p_package_size,
     app.canonical_unit(p_package_unit), p_package_container, v_factor,
     p_operation_id, v_user, v_user)
  returning id into v_expense;

  insert into public.inventory_movements
    (organization_id, farm_id, item_id, movement_type, quantity, occurred_on,
     unit_cost, currency, expense_id, operation_id, created_by)
  values
    (v_org, p_farm_id, p_item_id, 'purchase', v_quantity, p_incurred_on,
     round(p_amount / v_quantity, 4), v_currency, v_expense,
     gen_random_uuid(), v_user)
  returning id into v_movement;

  update public.expenses
     set inventory_movement_id = v_movement
   where id = v_expense;

  return jsonb_build_object('expense_id', v_expense, 'movement_id', v_movement);
end;
$fn$;

-- public.correct_feed_purchase (dernière version : 20261013120000_l_achat_d_aliment_entre_en_stock.sql)
create or replace function public.correct_feed_purchase(
  p_expense_id         uuid,
  p_amount             numeric,
  p_incurred_on        date,
  p_package_count      numeric,
  p_package_unit       text,
  p_reason             text,
  p_operation_id       uuid,
  p_package_size       numeric default null,
  p_package_container  text default null,
  p_livestock_category public.livestock_category default null,
  p_supplier           text default null,
  p_description        text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_user     uuid := (select auth.uid());
  v_expense  public.expenses%rowtype;
  v_unit     text;
  v_reason   text := app.require_reason(p_reason);
  v_quantity numeric;
  v_factor   numeric;
  v_net      numeric;
  v_delta    numeric;
  v_movement uuid;
begin
  select * into v_expense
  from public.expenses e where e.id = p_expense_id
  for update;

  if not found then
    raise exception 'Dépense introuvable' using errcode = '42501';
  end if;
  perform app.require_farm_duty(v_expense.farm_id, 'expenses');

  select m.id into v_movement
  from public.inventory_movements m
  where m.organization_id = v_expense.organization_id
    and m.operation_id = p_operation_id;
  if found then
    return jsonb_build_object('expense_id', v_expense.id, 'movement_id', v_movement);
  end if;

  if v_expense.inventory_movement_id is null then
    raise exception 'Cette dépense n’a pas fait entrer d’aliment en stock' using errcode = '22023';
  end if;
  if v_expense.status <> 'confirmed' then
    raise exception 'Une dépense annulée ne se corrige plus' using errcode = '22023';
  end if;
  if p_amount is null or p_amount <= 0 then
    raise exception 'Une dépense porte un montant strictement positif' using errcode = '22023';
  end if;

  select i.unit into v_unit
  from public.inventory_items i where i.id = v_expense.purchase_item_id;

  select q.quantity, q.factor into v_quantity, v_factor
  from app.feed_purchase_quantity(v_unit, p_package_count, p_package_size, p_package_unit) q;

  v_net := app.movement_net_effect(v_expense.inventory_movement_id);
  v_delta := v_quantity - v_net;
  v_movement := null;

  if v_delta <> 0 then
    insert into public.inventory_movements
      (organization_id, farm_id, item_id, movement_type, quantity, occurred_on,
       expense_id, corrects_movement_id, notes, operation_id, created_by)
    values
      (v_expense.organization_id, v_expense.farm_id, v_expense.purchase_item_id,
       case when v_delta > 0 then 'adjustment_in' else 'adjustment_out' end
         ::public.inventory_movement_type,
       abs(v_delta), current_date,
       v_expense.id, v_expense.inventory_movement_id, v_reason,
       p_operation_id, v_user)
    returning id into v_movement;
  end if;

  update public.expenses
     set amount = p_amount,
         incurred_on = p_incurred_on,
         supplier = nullif(btrim(p_supplier), ''),
         description = nullif(btrim(p_description), ''),
         livestock_category = p_livestock_category,
         purchase_quantity = v_quantity,
         package_count = p_package_count,
         package_size = p_package_size,
         package_unit = app.canonical_unit(p_package_unit),
         package_container = p_package_container,
         conversion_factor = v_factor,
         updated_by = v_user,
         updated_at = now()
   where id = v_expense.id;

  return jsonb_build_object('expense_id', v_expense.id, 'movement_id', v_movement);
end;
$fn$;

-- public.cancel_feed_purchase (dernière version : 20261013120000_l_achat_d_aliment_entre_en_stock.sql)
create or replace function public.cancel_feed_purchase(
  p_expense_id   uuid,
  p_reason       text,
  p_operation_id uuid
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_user     uuid := (select auth.uid());
  v_expense  public.expenses%rowtype;
  v_reason   text := app.require_reason(p_reason);
  v_net      numeric;
  v_movement uuid;
begin
  select * into v_expense
  from public.expenses e where e.id = p_expense_id
  for update;

  if not found then
    raise exception 'Dépense introuvable' using errcode = '42501';
  end if;
  perform app.require_farm_duty(v_expense.farm_id, 'expenses');

  select m.id into v_movement
  from public.inventory_movements m
  where m.organization_id = v_expense.organization_id
    and m.operation_id = p_operation_id;
  if found then
    return jsonb_build_object('expense_id', v_expense.id, 'movement_id', v_movement);
  end if;

  if v_expense.inventory_movement_id is null then
    raise exception 'Cette dépense n’a pas fait entrer d’aliment en stock' using errcode = '22023';
  end if;
  if v_expense.status <> 'confirmed' then
    raise exception 'Cette dépense est déjà annulée' using errcode = '22023';
  end if;

  v_net := app.movement_net_effect(v_expense.inventory_movement_id);

  if v_net > 0 then
    insert into public.inventory_movements
      (organization_id, farm_id, item_id, movement_type, quantity, occurred_on,
       expense_id, reverses_movement_id, notes, operation_id, created_by)
    values
      (v_expense.organization_id, v_expense.farm_id, v_expense.purchase_item_id,
       'adjustment_out', v_net, current_date,
       v_expense.id, v_expense.inventory_movement_id, v_reason,
       p_operation_id, v_user)
    returning id into v_movement;
  end if;

  update public.expenses
     set status = 'cancelled',
         cancellation_reason = v_reason,
         updated_by = v_user,
         updated_at = now()
   where id = v_expense.id;

  return jsonb_build_object('expense_id', v_expense.id, 'movement_id', v_movement);
end;
$fn$;

-- app.lock_manual_movement (dernière version : 20261013120000_l_achat_d_aliment_entre_en_stock.sql)
create or replace function app.lock_manual_movement(p_movement_id uuid)
returns public.inventory_movements
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_original public.inventory_movements%rowtype;
begin
  select * into v_original
  from public.inventory_movements m where m.id = p_movement_id
  for update;

  if not found then
    raise exception 'Mouvement introuvable' using errcode = '42501';
  end if;
  perform app.require_farm_duty(v_original.farm_id, 'inventory');

  if v_original.expense_id is not null then
    raise exception 'Ce mouvement vient d’une dépense : le corriger ou l’annuler depuis Dépenses'
      using errcode = '22023';
  end if;
  if v_original.corrects_movement_id is not null or v_original.reverses_movement_id is not null then
    raise exception 'Corriger le mouvement d’origine, pas sa correction' using errcode = '22023';
  end if;

  return v_original;
end;
$fn$;

-- public.correct_stock_movement (dernière version : 20261013120000_l_achat_d_aliment_entre_en_stock.sql)
create or replace function public.correct_stock_movement(
  p_movement_id  uuid,
  p_quantity     numeric,
  p_reason       text,
  p_operation_id uuid
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_user     uuid := (select auth.uid());
  v_reason   text := app.require_reason(p_reason);
  v_original public.inventory_movements%rowtype;
  v_existing uuid;
  v_delta    numeric;
  v_entry    boolean;
  v_movement uuid;
begin
  v_original := app.lock_manual_movement(p_movement_id);

  select m.id into v_existing
  from public.inventory_movements m
  where m.organization_id = v_original.organization_id
    and m.operation_id = p_operation_id;
  if found then
    return jsonb_build_object('movement_id', v_existing);
  end if;

  if exists (
    select 1 from public.inventory_movements r where r.reverses_movement_id = v_original.id
  ) then
    raise exception 'Ce mouvement est annulé : il ne se corrige plus' using errcode = '22023';
  end if;
  if p_quantity is null or p_quantity <= 0 then
    raise exception 'La quantité corrigée doit être positive : pour l’effacer, annuler le mouvement'
      using errcode = '22023';
  end if;

  v_delta := round(p_quantity, 3) - app.movement_net_effect(v_original.id);
  if v_delta = 0 then
    return jsonb_build_object('movement_id', null);
  end if;

  -- Plus d'entree, ou moins de sortie, fait entrer.
  v_entry := (v_delta > 0) = app.is_entry(v_original.movement_type);

  insert into public.inventory_movements
    (organization_id, farm_id, item_id, movement_type, quantity, occurred_on,
     corrects_movement_id, notes, operation_id, created_by)
  values
    (v_original.organization_id, v_original.farm_id, v_original.item_id,
     case when v_entry then 'adjustment_in' else 'adjustment_out' end
       ::public.inventory_movement_type,
     abs(v_delta), current_date, v_original.id, v_reason, p_operation_id, v_user)
  returning id into v_movement;

  return jsonb_build_object('movement_id', v_movement);
end;
$fn$;

-- public.cancel_stock_movement (dernière version : 20261013120000_l_achat_d_aliment_entre_en_stock.sql)
create or replace function public.cancel_stock_movement(
  p_movement_id  uuid,
  p_reason       text,
  p_operation_id uuid
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_user     uuid := (select auth.uid());
  v_reason   text := app.require_reason(p_reason);
  v_original public.inventory_movements%rowtype;
  v_existing uuid;
  v_net      numeric;
  v_movement uuid;
begin
  v_original := app.lock_manual_movement(p_movement_id);

  select m.id into v_existing
  from public.inventory_movements m
  where m.organization_id = v_original.organization_id
    and m.operation_id = p_operation_id;
  if found then
    return jsonb_build_object('movement_id', v_existing);
  end if;

  if exists (
    select 1 from public.inventory_movements r where r.reverses_movement_id = v_original.id
  ) then
    raise exception 'Ce mouvement est déjà annulé' using errcode = '22023';
  end if;

  v_net := app.movement_net_effect(v_original.id);

  insert into public.inventory_movements
    (organization_id, farm_id, item_id, movement_type, quantity, occurred_on,
     reverses_movement_id, notes, operation_id, created_by)
  values
    (v_original.organization_id, v_original.farm_id, v_original.item_id,
     case when app.is_entry(v_original.movement_type) then 'adjustment_out' else 'adjustment_in' end
       ::public.inventory_movement_type,
     v_net, current_date, v_original.id, v_reason, p_operation_id, v_user)
  returning id into v_movement;

  return jsonb_build_object('movement_id', v_movement);
end;
$fn$;
