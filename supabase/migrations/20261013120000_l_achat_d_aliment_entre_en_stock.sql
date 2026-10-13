-- =====================================================================
-- L'achat d'aliment entre en stock par la depense (ADR-036)
--
-- Aucune ligne existante n'est reecrite. Les colonnes nouvelles sont
-- nulles sur l'historique, et les contraintes de justification sont
-- `not valid` : elles jugent les lignes nouvelles, pas les anciennes.
-- =====================================================================


-- ---------------------------------------------------------------------
-- 1. Le mouvement : origine, correction, stock initial, destination
-- ---------------------------------------------------------------------

alter table public.inventory_movements
  add column expense_id           uuid,
  add column corrects_movement_id uuid references public.inventory_movements (id),
  add column is_opening           boolean not null default false,
  add column destination          text;

alter table public.inventory_movements
  -- DIFFEREE. La depense et son entree se designent l'une l'autre : la
  -- suppression d'une ferme efface les depenses puis les mouvements, et ne
  -- doit etre jugee qu'une fois les deux partis.
  add constraint inventory_movements_expense_fkey
    foreign key (expense_id, organization_id)
    references public.expenses (id, organization_id)
    deferrable initially deferred,

  add constraint inventory_movements_opening_is_entry
    check (not is_opening or movement_type = 'adjustment_in'),

  -- Commune s'ecrit `shared` : nul veut dire « non precise », et la
  -- lecture retombe alors sur la categorie de l'article (ADR-021).
  add constraint inventory_movements_destination_known
    check (
      destination is null
      or (movement_type = 'consumption'
          and destination in ('layer', 'chick', 'shared'))
    ),

  add constraint inventory_movements_one_link
    check (corrects_movement_id is null or reverses_movement_id is null),

  add constraint inventory_movements_expense_types
    check (
      expense_id is null
      or movement_type in ('purchase', 'adjustment_in', 'adjustment_out')
    ),

  -- Corrections, pertes et transferts se justifient. Stock initial, achat
  -- et consommation n'en ont pas besoin.
  add constraint inventory_movements_justified
    check (
      is_opening
      or movement_type in ('purchase', 'consumption')
      or nullif(btrim(notes), '') is not null
    ) not valid;

-- Une seule entree initiale par depense.
create unique index inventory_movements_one_entry_per_expense
  on public.inventory_movements (expense_id)
  where expense_id is not null
    and corrects_movement_id is null
    and reverses_movement_id is null;

-- Une seule annulation par mouvement.
create unique index inventory_movements_one_reversal
  on public.inventory_movements (reverses_movement_id)
  where reverses_movement_id is not null;

-- Un seul stock initial par article, meme annule.
create unique index inventory_movements_one_opening
  on public.inventory_movements (item_id)
  where is_opening;

create index inventory_movements_corrects_idx
  on public.inventory_movements (corrects_movement_id)
  where corrects_movement_id is not null;

create index inventory_movements_expense_idx
  on public.inventory_movements (expense_id)
  where expense_id is not null;

comment on column public.inventory_movements.expense_id is
  'Depense d''aliment a l''origine du mouvement. Origine « Depense » si pose, « Manuel » sinon.';
comment on column public.inventory_movements.corrects_movement_id is
  'Mouvement dont celui-ci corrige la quantite, par difference avec son effet net.';
comment on column public.inventory_movements.is_opening is
  'Stock initial. Un seul par article, et seulement avant tout autre mouvement.';
comment on column public.inventory_movements.destination is
  'Destination d''une consommation : layer, chick ou shared. Nul : celle de l''article.';


-- ---------------------------------------------------------------------
-- 2. La depense : ce qui a ete achete, et comment c'etait conditionne
-- ---------------------------------------------------------------------

alter table public.expenses
  add column purchase_item_id    uuid,
  add column purchase_quantity   numeric(14, 3) check (purchase_quantity > 0),
  add column package_count       numeric(14, 3) check (package_count > 0),
  add column package_size        numeric(14, 3) check (package_size > 0),
  add column package_unit        text check (length(btrim(package_unit)) between 1 and 20),
  add column package_container   text check (package_container in ('bag', 'can')),
  add column conversion_factor   numeric(14, 6) check (conversion_factor > 0),
  add column cancellation_reason text;

alter table public.expenses
  add constraint expenses_purchase_item_fkey
    foreign key (purchase_item_id, organization_id)
    references public.inventory_items (id, organization_id) on delete restrict,

  add constraint expenses_purchase_complete
    check (
      (purchase_item_id is null) = (purchase_quantity is null)
      and (purchase_item_id is null) = (package_count is null)
      and (purchase_item_id is null) = (package_unit is null)
      and (purchase_item_id is null) = (conversion_factor is null)
    ),

  add constraint expenses_purchase_is_feed
    check (purchase_item_id is null or category = 'feed'),

  -- 10 sacs x 50 kg : un contenant a une contenance, et inversement.
  add constraint expenses_package_container_has_size
    check ((package_container is null) = (package_size is null));

comment on column public.expenses.purchase_quantity is
  'Quantite recue, en unite de stock de l''article : package_count x package_size x conversion_factor.';


-- ---------------------------------------------------------------------
-- 3. Conversions
--
-- Seule la masse passe d'une unite a l'autre. Litre, sac, unite ne se
-- convertissent qu'en eux-memes : il n'existe ni densite ni poids au sac.
-- ---------------------------------------------------------------------

create or replace function app.canonical_unit(p_unit text)
returns text
language sql
immutable
set search_path = ''
as $fn$
  select case lower(btrim(p_unit))
    when 'kilo' then 'kg'
    when 'kilos' then 'kg'
    when 'kgs' then 'kg'
    when 'kilogramme' then 'kg'
    when 'kilogrammes' then 'kg'
    when 't' then 'tonne'
    when 'tonnes' then 'tonne'
    when 'l' then 'litre'
    when 'litres' then 'litre'
    when 'sacs' then 'sac'
    when 'unites' then 'unite'
    when 'unité' then 'unite'
    when 'unités' then 'unite'
    else lower(btrim(p_unit))
  end;
$fn$;

create or replace function app.unit_factor(p_from text, p_to text)
returns numeric
language sql
immutable
set search_path = ''
as $fn$
  select case
    when app.canonical_unit(p_from) = app.canonical_unit(p_to) then 1
    when app.canonical_unit(p_from) = 'tonne'
     and app.canonical_unit(p_to) = 'kg' then 1000
    when app.canonical_unit(p_from) = 'kg'
     and app.canonical_unit(p_to) = 'tonne' then 0.001
  end;
$fn$;

comment on function app.unit_factor(text, text) is
  'Facteur de p_from vers p_to. Nul si la conversion n''a pas de sens.';

revoke all on function app.canonical_unit(text) from public, anon, authenticated;
revoke all on function app.unit_factor(text, text) from public, anon, authenticated;


-- ---------------------------------------------------------------------
-- 4. Effet net d'un mouvement, dans son propre sens
--
-- L'original, plus ses corrections dans le meme sens, moins celles en
-- sens contraire, moins son annulation. 150 kg sortis puis corriges a
-- 100 valent 100.
-- ---------------------------------------------------------------------

create or replace function app.is_entry(p_type public.inventory_movement_type)
returns boolean
language sql
immutable
set search_path = ''
as $fn$
  select p_type in ('purchase', 'adjustment_in', 'transfer_in');
$fn$;

create or replace function app.movement_net_effect(p_movement_id uuid)
returns numeric
language sql
stable
set search_path = ''
as $fn$
  select o.quantity + coalesce(sum(
           case when app.is_entry(l.movement_type) = app.is_entry(o.movement_type)
             then l.quantity else -l.quantity end
         ), 0)
  from public.inventory_movements o
  left join public.inventory_movements l
    on l.corrects_movement_id = o.id or l.reverses_movement_id = o.id
  where o.id = p_movement_id
  group by o.id, o.quantity, o.movement_type;
$fn$;

revoke all on function app.is_entry(public.inventory_movement_type) from public, anon, authenticated;
revoke all on function app.movement_net_effect(uuid) from public, anon, authenticated;


-- ---------------------------------------------------------------------
-- 5. Ce qu'un client ne pose pas lui-meme
--
-- `current_user` vaut `authenticated` pour un appel de l'API, et le
-- proprietaire dans une fonction `security definer`. C'est ce qui separe
-- l'ecriture directe du chemin qui garantit la transaction.
-- ---------------------------------------------------------------------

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
    raise exception 'une correction ou une annulation passe par la fiche du mouvement'
      using errcode = '42501';
  end if;

  if new.movement_type = 'purchase' and exists (
    select 1 from public.inventory_items i
     where i.id = new.item_id and i.category = 'feed'
  ) then
    raise exception 'un achat d’aliment s’enregistre dans Dépenses'
      using errcode = '42501',
            hint = 'la dépense fait entrer l’aliment en stock';
  end if;

  return new;
end;
$fn$;

revoke all on function app.guard_movement_links() from public, anon, authenticated;

create trigger inventory_movements_links
  before insert on public.inventory_movements
  for each row execute function app.guard_movement_links();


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
    raise exception 'cet article a déjà un stock : enregistrer une correction en hausse'
      using errcode = '23505';
  end if;

  return new;
end;
$fn$;

revoke all on function app.guard_stock_opening() from public, anon, authenticated;

create trigger inventory_movements_opening
  before insert on public.inventory_movements
  for each row execute function app.guard_stock_opening();


create or replace function app.guard_feed_purchase_columns()
returns trigger
language plpgsql
set search_path = ''
as $fn$
begin
  if current_user not in ('authenticated', 'anon') then
    return new;
  end if;

  if tg_op = 'INSERT' then
    if new.purchase_item_id is not null or new.inventory_movement_id is not null then
      raise exception 'un achat d’aliment s’enregistre par la feuille Dépense'
        using errcode = '42501';
    end if;
    return new;
  end if;

  if old.inventory_movement_id is not null then
    raise exception 'cette dépense a fait entrer de l’aliment en stock : la corriger ou l’annuler depuis sa feuille'
      using errcode = '42501';
  end if;

  -- Une ancienne depense ne devient pas un achat parce qu'on la reprend.
  if new.purchase_item_id is not null or new.inventory_movement_id is not null then
    raise exception 'une dépense existante ne devient pas un achat d’aliment'
      using errcode = '42501';
  end if;

  return new;
end;
$fn$;

revoke all on function app.guard_feed_purchase_columns() from public, anon, authenticated;

create trigger expenses_feed_purchase_columns
  before insert or update on public.expenses
  for each row execute function app.guard_feed_purchase_columns();

-- Le prix d'avant reste lisible apres une correction.
create trigger expenses_audit_feed_purchase
  after update on public.expenses
  for each row
  when (old.inventory_movement_id is not null and auth.uid() is not null)
  execute function app.record_audit();


-- ---------------------------------------------------------------------
-- 6. Un nom d'article par ferme, a la casse et aux espaces pres
-- ---------------------------------------------------------------------

-- L'expression en clair : un index ne doit rien exiger de l'appelant.
create unique index inventory_items_unique_normalized_name
  on public.inventory_items (farm_id, lower(regexp_replace(btrim(name), '\s+', ' ', 'g')));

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
    raise exception 'un article porte déjà ce nom dans cette ferme'
      using errcode = '23505';
  end if;
  return new;
end;
$fn$;

revoke all on function app.guard_item_name() from public, anon, authenticated;

create trigger inventory_items_name
  before insert or update of name on public.inventory_items
  for each row execute function app.guard_item_name();


-- ---------------------------------------------------------------------
-- 7. Le perimetre d'un appel
-- ---------------------------------------------------------------------

create or replace function app.require_farm_duty(
  p_farm_id uuid,
  p_duty    public.member_duty
)
returns uuid
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_org uuid;
begin
  if (select auth.uid()) is null then
    raise exception 'authentification requise' using errcode = '42501';
  end if;

  select f.organization_id into v_org
  from public.farms f
  where f.id = p_farm_id;

  if v_org is null or not (p_farm_id = any (app.current_user_farm_ids())) then
    raise exception 'ferme hors de votre périmètre' using errcode = '42501';
  end if;

  if not app.has_duty(v_org, p_duty) then
    raise exception 'ce geste n’appartient pas à votre rôle' using errcode = '42501';
  end if;

  return v_org;
end;
$fn$;

revoke all on function app.require_farm_duty(uuid, public.member_duty)
  from public, anon, authenticated;


create or replace function app.require_reason(p_reason text)
returns text
language plpgsql
immutable
set search_path = ''
as $fn$
begin
  if nullif(btrim(p_reason), '') is null then
    raise exception 'une justification est obligatoire' using errcode = '22023';
  end if;
  return btrim(p_reason);
end;
$fn$;

revoke all on function app.require_reason(text) from public, anon, authenticated;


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
    raise exception 'la quantité achetée doit être positive' using errcode = '22023';
  end if;

  factor := app.unit_factor(p_unit, p_item_unit);
  if factor is null then
    raise exception 'conversion impossible : % ne se convertit pas en %', p_unit, p_item_unit
      using errcode = '22023';
  end if;

  quantity := round(p_count * coalesce(p_size, 1) * factor, 3);
  if quantity <= 0 then
    raise exception 'la quantité achetée doit être positive' using errcode = '22023';
  end if;
end;
$fn$;

revoke all on function app.feed_purchase_quantity(text, numeric, numeric, text)
  from public, anon, authenticated;


-- ---------------------------------------------------------------------
-- 8. Enregistrer un achat d'aliment
--
-- La depense, l'entree et le lien dans une transaction : l'une n'existe
-- jamais sans l'autre. Rejouable par `operation_id`.
-- ---------------------------------------------------------------------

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
    raise exception 'une dépense porte un montant strictement positif'
      using errcode = '22023';
  end if;

  select * into v_item
  from public.inventory_items i
  where i.id = p_item_id and i.farm_id = p_farm_id;

  if not found or v_item.category <> 'feed' then
    raise exception 'choisir un article d’aliment de cette ferme' using errcode = '22023';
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

comment on function public.record_feed_purchase(
  uuid, uuid, numeric, date, numeric, text, uuid, numeric, text,
  public.livestock_category, text, text) is
  'Depense d''aliment confirmee et son entree de stock, dans une transaction (ADR-036).';


-- ---------------------------------------------------------------------
-- 9. Corriger un achat d'aliment
--
-- Le montant se remplace. La quantite se corrige par difference avec ce
-- que la depense a fait entrer : 500 kg corriges a 450 ecrivent -50.
-- ---------------------------------------------------------------------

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
    raise exception 'dépense introuvable' using errcode = '42501';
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
    raise exception 'cette dépense n’a pas fait entrer d’aliment en stock' using errcode = '22023';
  end if;
  if v_expense.status <> 'confirmed' then
    raise exception 'une dépense annulée ne se corrige plus' using errcode = '22023';
  end if;
  if p_amount is null or p_amount <= 0 then
    raise exception 'une dépense porte un montant strictement positif' using errcode = '22023';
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


-- ---------------------------------------------------------------------
-- 10. Annuler un achat d'aliment
--
-- Une fois, avec sa raison, et sans retour : la depense reste au journal,
-- le stock rend ce qu'elle a fait entrer. Refuse si c'est deja consomme.
-- ---------------------------------------------------------------------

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
    raise exception 'dépense introuvable' using errcode = '42501';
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
    raise exception 'cette dépense n’a pas fait entrer d’aliment en stock' using errcode = '22023';
  end if;
  if v_expense.status <> 'confirmed' then
    raise exception 'cette dépense est déjà annulée' using errcode = '22023';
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


-- ---------------------------------------------------------------------
-- 11. Corriger et annuler un mouvement manuel
-- ---------------------------------------------------------------------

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
    raise exception 'mouvement introuvable' using errcode = '42501';
  end if;
  perform app.require_farm_duty(v_original.farm_id, 'inventory');

  if v_original.expense_id is not null then
    raise exception 'ce mouvement vient d’une dépense : le corriger ou l’annuler depuis Dépenses'
      using errcode = '22023';
  end if;
  if v_original.corrects_movement_id is not null or v_original.reverses_movement_id is not null then
    raise exception 'corriger le mouvement d’origine, pas sa correction' using errcode = '22023';
  end if;

  return v_original;
end;
$fn$;

revoke all on function app.lock_manual_movement(uuid) from public, anon, authenticated;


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
    raise exception 'ce mouvement est annulé : il ne se corrige plus' using errcode = '22023';
  end if;
  if p_quantity is null or p_quantity <= 0 then
    raise exception 'la quantité corrigée doit être positive : pour l’effacer, annuler le mouvement'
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
    raise exception 'ce mouvement est déjà annulé' using errcode = '22023';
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


revoke all on function public.record_feed_purchase(
  uuid, uuid, numeric, date, numeric, text, uuid, numeric, text,
  public.livestock_category, text, text) from public, anon;
revoke all on function public.correct_feed_purchase(
  uuid, numeric, date, numeric, text, text, uuid, numeric, text,
  public.livestock_category, text, text) from public, anon;
revoke all on function public.cancel_feed_purchase(uuid, text, uuid) from public, anon;
revoke all on function public.correct_stock_movement(uuid, numeric, text, uuid) from public, anon;
revoke all on function public.cancel_stock_movement(uuid, text, uuid) from public, anon;

grant execute on function public.record_feed_purchase(
  uuid, uuid, numeric, date, numeric, text, uuid, numeric, text,
  public.livestock_category, text, text) to authenticated;
grant execute on function public.correct_feed_purchase(
  uuid, numeric, date, numeric, text, text, uuid, numeric, text,
  public.livestock_category, text, text) to authenticated;
grant execute on function public.cancel_feed_purchase(uuid, text, uuid) to authenticated;
grant execute on function public.correct_stock_movement(uuid, numeric, text, uuid) to authenticated;
grant execute on function public.cancel_stock_movement(uuid, text, uuid) to authenticated;


-- ---------------------------------------------------------------------
-- 12. L'aliment par periode suit l'effet net et la destination
--
-- Une correction ou une annulation compte avec son mouvement d'origine,
-- a sa date et dans sa categorie : une consommation du 10 corrigee le 13
-- reste une consommation du 10.
-- ---------------------------------------------------------------------

create or replace function public.feed_by_period(
  p_farm_id  uuid,
  p_grain    public.period_grain,
  p_from     date,
  p_to       date,
  p_category public.livestock_category default null
)
returns table (
  period_start       date,
  period_end         date,
  consumed           numeric,
  purchased          numeric,
  hen_days           bigint,
  per_hen_per_day    numeric
)
language sql
stable
set search_path = ''
as $fn$
  with lignes as (
    select
      o.movement_type as origin_type,
      o.occurred_on   as origin_on,
      coalesce(
        case o.destination
          when 'layer' then 'layer'::public.livestock_category
          when 'chick' then 'chick'::public.livestock_category
        end,
        case when o.destination is null then i.livestock_category end
      ) as category,
      -- `app.is_entry` n'est pas ouverte a l'appelant (ATK-2).
      case when (m.movement_type in ('purchase', 'adjustment_in', 'transfer_in'))
              = (o.movement_type in ('purchase', 'adjustment_in', 'transfer_in'))
        then m.quantity else -m.quantity end as signed_quantity
    from public.inventory_movements m
    join public.inventory_movements o
      on o.id = coalesce(m.corrects_movement_id, m.reverses_movement_id, m.id)
    join public.inventory_items i on i.id = o.item_id
    where m.farm_id = p_farm_id
      and i.category = 'feed'
      and o.occurred_on between p_from and p_to
  ),
  mouvements as (
    select
      s.period_start,
      s.period_end,
      coalesce(sum(l.signed_quantity) filter (
        where l.origin_type in ('consumption', 'loss')
      ), 0) as consumed,
      coalesce(sum(l.signed_quantity) filter (
        where l.origin_type = 'purchase'
      ), 0) as purchased
    from app.period_series(p_grain, p_from, p_to) s
    left join lignes l
      on l.origin_on between s.period_start and s.period_end
     and (p_category is null or l.category = p_category)
    group by s.period_start, s.period_end
  ),
  presence as (
    select
      s.period_start,
      sum(public.farm_population_at(
        p_farm_id, j::date, p_category))::bigint as hen_days
    from app.period_series(p_grain, p_from, p_to) s
    cross join lateral generate_series(
      greatest(s.period_start, p_from),
      least(s.period_end, p_to),
      interval '1 day'
    ) as j
    group by s.period_start
  )
  select
    m.period_start,
    m.period_end,
    m.consumed,
    m.purchased,
    p.hen_days,
    round(m.consumed / nullif(p.hen_days, 0), 4) as per_hen_per_day
  from mouvements m
  join presence p on p.period_start = m.period_start
  order by m.period_start;
$fn$;
