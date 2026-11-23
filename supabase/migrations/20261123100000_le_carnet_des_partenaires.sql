-- =====================================================================
-- Le carnet des partenaires (ADR-049)
-- =====================================================================


-- ---------------------------------------------------------------------
-- La fiche
-- ---------------------------------------------------------------------
create table public.contacts (
  id              uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations (id) on delete cascade,

  name            text not null check (length(btrim(name)) between 1 and 120),
  -- Format international : `+` puis 7 à 15 chiffres. Le lien WhatsApp l'exige.
  phone           text check (phone ~ '^\+[1-9][0-9]{6,14}$'),
  locality        text check (length(locality) <= 120),
  notes           text check (length(notes) <= 2000),

  is_customer     boolean not null default true,
  is_supplier     boolean not null default false,

  archived_at     timestamptz,

  operation_id    uuid not null,
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now(),
  created_by      uuid references auth.users (id),
  updated_by      uuid references auth.users (id),
  version         integer not null default 1,

  constraint contacts_has_role check (is_customer or is_supplier),
  constraint contacts_id_organization_key unique (id, organization_id),
  constraint contacts_operation_unique unique (organization_id, operation_id)
);

create index contacts_organization_idx on public.contacts (organization_id, name);

comment on table public.contacts is
  'Clients et fournisseurs, à l’organisation (ADR-049). Aucun chiffre stocké : historique et reste dû se calculent.';

alter table public.contacts enable row level security;
alter table public.contacts force row level security;

grant select, insert, update, delete on public.contacts to authenticated;

create policy contacts_select on public.contacts
  for select to authenticated
  using (
    app.has_org_role(
      organization_id,
      array['farm_manager', 'farm_operator']::public.org_role[]
    )
  );

create policy contacts_insert on public.contacts
  for insert to authenticated
  with check (
    app.has_duty(organization_id, 'sales')
    or app.has_duty(organization_id, 'expenses')
  );

-- Le responsable n'a pas forcément de bloc : il lui faut l'écriture pour
-- archiver. Le déclencheur réserve l'archivage au responsable.
create policy contacts_update on public.contacts
  for update to authenticated
  using (
    app.has_duty(organization_id, 'sales')
    or app.has_duty(organization_id, 'expenses')
    or app.has_org_role(organization_id, array['farm_manager']::public.org_role[])
  )
  with check (
    app.has_duty(organization_id, 'sales')
    or app.has_duty(organization_id, 'expenses')
    or app.has_org_role(organization_id, array['farm_manager']::public.org_role[])
  );

-- Une fiche rattachée est retenue par les clés étrangères : seule une
-- fiche jamais servie s'efface.
create policy contacts_delete on public.contacts
  for delete to authenticated
  using (
    app.has_org_role(organization_id, array['farm_manager']::public.org_role[])
  );

create or replace function app.guard_contact_archive()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  if new.archived_at is distinct from old.archived_at
     and (select auth.uid()) is not null
     and not app.has_org_role(
       new.organization_id, array['farm_manager']::public.org_role[]) then
    raise exception 'seul le responsable archive une fiche'
      using errcode = '42501';
  end if;
  new.updated_by := coalesce((select auth.uid()), new.updated_by);
  return new;
end;
$fn$;

revoke all on function app.guard_contact_archive() from public, anon, authenticated;

create trigger contacts_bump_version
  before update on public.contacts
  for each row execute function app.bump_version();

create trigger contacts_guard_archive
  before update on public.contacts
  for each row execute function app.guard_contact_archive();

create trigger contacts_subscription
  before insert or update on public.contacts
  for each row execute function app.require_active_subscription();

create trigger contacts_audit
  after insert or update or delete on public.contacts
  for each row
  when (auth.uid() is not null and not app.is_platform_admin())
  execute function app.record_audit();


-- ---------------------------------------------------------------------
-- Le rattachement
-- ---------------------------------------------------------------------
alter table public.sales
  add column contact_id uuid,
  add constraint sales_contact_fkey
    foreign key (contact_id, organization_id)
    references public.contacts (id, organization_id) on delete restrict;

alter table public.expenses
  add column contact_id uuid,
  add constraint expenses_contact_fkey
    foreign key (contact_id, organization_id)
    references public.contacts (id, organization_id) on delete restrict;

create index sales_contact_idx on public.sales (contact_id) where contact_id is not null;
create index expenses_contact_idx on public.expenses (contact_id) where contact_id is not null;

-- Seul le changement de fiche se journalise : les ventes n'ont pas d'audit
-- par ailleurs, et ce geste traverse les mois clos.
create trigger sales_audit_contact
  after update of contact_id on public.sales
  for each row
  when (old.contact_id is distinct from new.contact_id
        and auth.uid() is not null and not app.is_platform_admin())
  execute function app.record_audit();

create trigger expenses_audit_contact
  after update of contact_id on public.expenses
  for each row
  when (old.contact_id is distinct from new.contact_id
        and auth.uid() is not null and not app.is_platform_admin())
  execute function app.record_audit();


-- ---------------------------------------------------------------------
-- Rattacher traverse la clôture
--
-- Une modification qui ne touche que `contact_id` et les colonnes de suivi
-- ne change aucun montant. `total_amount`, colonne générée, vaut NULL dans
-- NEW à ce stade : il se déduit de la quantité et du prix, comparés, eux.
-- Le numéro de pièce compte aussi parmi elles
-- quand il vient d'être attribué : une vente ancienne sans numéro en reçoit
-- un à sa première modification.
-- ---------------------------------------------------------------------
create or replace function app.enforce_period_open()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_new jsonb := to_jsonb(new);
  v_old jsonb;
  v_suivi text[] := array['contact_id', 'updated_at', 'updated_by', 'version',
                           'total_amount'];
begin
  if tg_op = 'UPDATE' then
    v_old := to_jsonb(old);
    if v_old ->> 'document_number' is null then
      v_suivi := array_append(v_suivi, 'document_number');
    end if;
    if (v_new - v_suivi) = (v_old - v_suivi) then
      return new;
    end if;
  end if;

  perform app.assert_period_open(
    (v_new ->> 'farm_id')::uuid,
    (v_new ->> tg_argv[0])::date
  );

  if tg_op = 'UPDATE' then
    perform app.assert_period_open(
      (v_old ->> 'farm_id')::uuid,
      (v_old ->> tg_argv[0])::date
    );
  end if;

  return new;
end;
$fn$;


-- ---------------------------------------------------------------------
-- Créances : la fiche s'ajoute en fin de vue
-- ---------------------------------------------------------------------
create or replace view public.sale_balances
with (security_invoker = true)
as
select
  s.organization_id,
  s.farm_id,
  s.id as sale_id,
  s.occurred_on,
  s.customer_name,
  s.currency,
  s.total_amount,
  coalesce(p.paid_amount, 0) as paid_amount,
  s.total_amount - coalesce(p.paid_amount, 0) as outstanding_amount,
  s.contact_id
from public.sales s
left join lateral (
  select sum(pay.amount) as paid_amount
  from public.payments pay
  where pay.sale_id = s.id
    and pay.status = 'confirmed'
) p on true
where s.status = 'confirmed';


-- ---------------------------------------------------------------------
-- Une vente et son règlement, dans une transaction
-- ---------------------------------------------------------------------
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
      raise exception 'cette fiche n’appartient pas à votre organisation'
        using errcode = '42501';
    end if;

    v_name := v_contact.name;
    v_phone := v_contact.phone;

    if not v_contact.is_customer then
      update public.contacts set is_customer = true where id = v_contact.id;
    end if;
  end if;

  if v_paid < 0 then
    raise exception 'un règlement n’est jamais négatif' using errcode = '22023';
  end if;

  if p_contact_id is null and coalesce(p_quantity * p_unit_price, 0) > v_paid then
    raise exception 'une vente à crédit nomme son client : choisissez ou créez sa fiche'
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

revoke all on function public.record_sale(
  uuid, public.sale_type, numeric, text, numeric, date, uuid, uuid, text,
  text, integer, numeric, text) from public, anon;
grant execute on function public.record_sale(
  uuid, public.sale_type, numeric, text, numeric, date, uuid, uuid, text,
  text, integer, numeric, text) to authenticated;


-- ---------------------------------------------------------------------
-- La fiche reprend les ventes de son nom
--
-- Seulement les ventes encore sans fiche, des fermes que l'appelant voit.
-- ---------------------------------------------------------------------
create or replace function public.attach_sales_by_name(
  p_contact_id uuid,
  p_name       text
)
returns integer
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_org   uuid;
  v_count integer;
begin
  select c.organization_id into v_org
  from public.contacts c where c.id = p_contact_id;

  if v_org is null or not app.has_duty(v_org, 'sales') then
    raise exception 'ce geste n’appartient pas à votre rôle' using errcode = '42501';
  end if;

  update public.sales s
     set contact_id = p_contact_id,
         updated_by = (select auth.uid())
   where s.organization_id = v_org
     and s.contact_id is null
     and app.has_farm_access(s.farm_id)
     and lower(regexp_replace(btrim(s.customer_name), '\s+', ' ', 'g'))
       = lower(regexp_replace(btrim(p_name), '\s+', ' ', 'g'));

  get diagnostics v_count = row_count;
  return v_count;
end;
$fn$;

revoke all on function public.attach_sales_by_name(uuid, text) from public, anon;
grant execute on function public.attach_sales_by_name(uuid, text) to authenticated;


-- ---------------------------------------------------------------------
-- Fusionner deux fiches : définitif
-- ---------------------------------------------------------------------
create or replace function public.merge_contacts(
  p_keep_id   uuid,
  p_absorb_id uuid
)
returns void
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_keep   public.contacts%rowtype;
  v_absorb public.contacts%rowtype;
begin
  select * into v_keep from public.contacts where id = p_keep_id for update;
  select * into v_absorb from public.contacts where id = p_absorb_id for update;

  if v_keep.id is null or v_absorb.id is null
     or v_keep.organization_id <> v_absorb.organization_id
     or not app.has_org_role(
       v_keep.organization_id, array['farm_manager']::public.org_role[]) then
    raise exception 'seul le responsable fusionne deux fiches de son organisation'
      using errcode = '42501';
  end if;

  if v_keep.id = v_absorb.id then
    raise exception 'une fiche ne se fusionne pas avec elle-même' using errcode = '22023';
  end if;

  update public.sales set contact_id = v_keep.id where contact_id = v_absorb.id;
  update public.expenses set contact_id = v_keep.id where contact_id = v_absorb.id;

  update public.contacts
     set is_customer = v_keep.is_customer or v_absorb.is_customer,
         is_supplier = v_keep.is_supplier or v_absorb.is_supplier,
         phone       = coalesce(v_keep.phone, v_absorb.phone),
         locality    = coalesce(v_keep.locality, v_absorb.locality),
         notes       = nullif(concat_ws(E'\n', v_keep.notes, v_absorb.notes), '')
   where id = v_keep.id;

  delete from public.contacts where id = v_absorb.id;
end;
$fn$;

revoke all on function public.merge_contacts(uuid, uuid) from public, anon;
grant execute on function public.merge_contacts(uuid, uuid) to authenticated;


-- ---------------------------------------------------------------------
-- Ce que montre une fiche
--
-- `security invoker` : chaque ligne passe par la RLS de l'appelant, donc
-- seulement les fermes qu'il voit. Le reste dû vient de `sale_balances`,
-- le même calcul que l'écran Créances.
-- ---------------------------------------------------------------------
create or replace function public.contact_summary(p_contact_id uuid)
returns table (
  farm_id       uuid,
  farm_name     text,
  currency      public.currency_code,
  total_bought  numeric,
  outstanding   numeric,
  last_sale_on  date,
  egg_trays     numeric,
  egg_amount    numeric
)
language sql
stable
security invoker
set search_path = ''
as $fn$
  select
    b.farm_id,
    f.name,
    b.currency,
    sum(b.total_amount),
    sum(b.outstanding_amount),
    max(b.occurred_on),
    sum(s.quantity) filter (where s.sale_type = 'eggs'),
    sum(b.total_amount) filter (where s.sale_type = 'eggs')
  from public.sale_balances b
  join public.sales s on s.id = b.sale_id
  join public.farms f on f.id = b.farm_id
  where b.contact_id = p_contact_id
  group by b.farm_id, f.name, b.currency
  order by f.name;
$fn$;

revoke all on function public.contact_summary(uuid) from public, anon;
grant execute on function public.contact_summary(uuid) to authenticated;

-- Aliment entré en stock par les dépenses de ce fournisseur (ADR-036).
create or replace function public.supplier_feed_prices(p_contact_id uuid)
returns table (
  item_id        uuid,
  item_name      text,
  unit           text,
  currency       public.currency_code,
  average_price  numeric,
  last_price     numeric,
  last_bought_on date
)
language sql
stable
security invoker
set search_path = ''
as $fn$
  select
    i.id,
    i.name,
    i.unit,
    e.currency,
    round(sum(e.amount) / nullif(sum(e.purchase_quantity), 0), 2),
    (array_agg(round(e.amount / e.purchase_quantity, 2)
               order by e.incurred_on desc, e.created_at desc))[1],
    max(e.incurred_on)
  from public.expenses e
  join public.inventory_items i on i.id = e.purchase_item_id
  where e.contact_id = p_contact_id
    and e.status = 'confirmed'
    and e.purchase_quantity is not null
  group by i.id, i.name, i.unit, e.currency
  order by i.name;
$fn$;

revoke all on function public.supplier_feed_prices(uuid) from public, anon;
grant execute on function public.supplier_feed_prices(uuid) to authenticated;

-- Noms écrits sur des ventes encore sans fiche : ce que le carnet propose
-- de créer d'un geste.
create or replace function public.unlinked_customer_names()
returns table (name text, sale_count bigint, outstanding numeric)
language sql
stable
security invoker
set search_path = ''
as $fn$
  select
    min(btrim(b.customer_name)),
    count(*),
    sum(b.outstanding_amount)
  from public.sale_balances b
  where b.contact_id is null
    and nullif(btrim(b.customer_name), '') is not null
  group by lower(regexp_replace(btrim(b.customer_name), '\s+', ' ', 'g'))
  order by sum(b.outstanding_amount) desc, min(btrim(b.customer_name));
$fn$;

revoke all on function public.unlinked_customer_names() from public, anon;
grant execute on function public.unlinked_customer_names() to authenticated;
