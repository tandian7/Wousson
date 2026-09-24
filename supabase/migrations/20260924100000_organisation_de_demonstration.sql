-- =====================================================================
-- L'organisation de demonstration (ADR-025)
--
-- Une seule organisation, lisible par tout compte authentifie, modifiable
-- par aucun. Une tache de nuit y ajoute la journee de la veille.
-- =====================================================================

create extension if not exists pg_cron with schema pg_catalog;
create extension if not exists "uuid-ossp" with schema extensions;


-- ---------------------------------------------------------------------
-- La marque
-- ---------------------------------------------------------------------
alter table public.organizations
  add column is_demo boolean not null default false;

comment on column public.organizations.is_demo is
  'Organisation de demonstration (ADR-025). Une au plus, posee par migration.';

create unique index organizations_one_demo
  on public.organizations ((true))
  where is_demo;

create or replace function app.is_demo_org(p_organization_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $fn$
  select exists (
    select 1 from public.organizations o
    where o.id = p_organization_id and o.is_demo
  );
$fn$;

-- LA MARQUE NE SE POSE QUE PAR MIGRATION. Le responsable peut modifier son
-- organisation (`organizations_update`) : sans cette garde, il pourrait
-- ouvrir ses propres donnees a tous les comptes.
create or replace function app.guard_demo_mark()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_migration boolean :=
    current_user = 'postgres'
    and coalesce(current_setting('wousson.demo_marking', true), '') = 'on';
begin
  if tg_op = 'INSERT' and new.is_demo and not v_migration then
    raise exception 'la démonstration ne se crée pas ainsi'
      using errcode = '42501';
  end if;

  if tg_op = 'UPDATE' and new.is_demo is distinct from old.is_demo
     and not v_migration then
    raise exception 'la démonstration ne se désigne pas ainsi'
      using errcode = '42501';
  end if;

  if tg_op = 'DELETE' and old.is_demo and not v_migration then
    raise exception 'la démonstration ne se supprime pas'
      using errcode = '42501';
  end if;

  return coalesce(new, old);
end;
$fn$;

create trigger organizations_guard_demo_mark
  before insert or update or delete on public.organizations
  for each row execute function app.guard_demo_mark();

-- PERSONNE N'EST MEMBRE DE LA DEMO. Aucune policy d'ecriture ne s'y ouvre,
-- a condition que personne n'y entre : ni par invitation, ni par
-- rattachement, ni par abonnement qu'on lui poserait.
create or replace function app.guard_not_demo()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  if app.is_demo_org(new.organization_id) then
    raise exception 'la démonstration n’a ni membre ni abonnement'
      using errcode = '42501';
  end if;
  return new;
end;
$fn$;

create trigger organization_members_not_demo
  before insert or update on public.organization_members
  for each row execute function app.guard_not_demo();

create trigger invitations_not_demo
  before insert or update on public.invitations
  for each row execute function app.guard_not_demo();

create trigger farm_members_not_demo
  before insert on public.farm_members
  for each row execute function app.guard_not_demo();

create trigger subscriptions_not_demo
  before insert or update on public.subscriptions
  for each row execute function app.guard_not_demo();


-- ---------------------------------------------------------------------
-- Les personnages
--
-- Des comptes Auth sans mot de passe, en adresse `.invalid`, bannis : ils
-- signent les saisies et ne se connectent jamais.
-- ---------------------------------------------------------------------
create table app.demo_personas (
  user_id uuid primary key references auth.users (id) on delete cascade
);

create or replace function app.is_demo_persona(p_user_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $fn$
  select exists (select 1 from app.demo_personas p where p.user_id = p_user_id);
$fn$;

insert into auth.users (
  id, instance_id, aud, role, email, encrypted_password,
  email_confirmed_at, banned_until, raw_app_meta_data, raw_user_meta_data,
  created_at, updated_at
)
values
  ('de300000-0000-4000-8000-00000000a001',
   '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
   'responsable@demonstration.wousson.invalid', '',
   now(), '2999-12-31', '{"provider":"email","providers":["email"]}',
   '{"full_name":"Mamadou Diallo"}', now(), now()),
  ('de300000-0000-4000-8000-00000000a002',
   '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
   'gestionnaire@demonstration.wousson.invalid', '',
   now(), '2999-12-31', '{"provider":"email","providers":["email"]}',
   '{"full_name":"Aïssatou Camara"}', now(), now());

insert into app.demo_personas (user_id) values
  ('de300000-0000-4000-8000-00000000a001'),
  ('de300000-0000-4000-8000-00000000a002');


-- ---------------------------------------------------------------------
-- L'organisation, sa ferme, ses aliments
-- ---------------------------------------------------------------------
select set_config('wousson.demo_marking', 'on', false);

insert into public.organizations (id, name, slug, is_demo, created_by)
values ('de300000-0000-4000-8000-000000000001', 'Ferme de démonstration',
        'demonstration', true, 'de300000-0000-4000-8000-00000000a001');

select set_config('wousson.demo_marking', 'off', false);

insert into public.farms (id, organization_id, name, location, created_by)
values ('de300000-0000-4000-8000-000000000002',
        'de300000-0000-4000-8000-000000000001', 'Ferme de Kindia', 'Kindia',
        'de300000-0000-4000-8000-00000000a001');

insert into public.inventory_items
  (id, organization_id, farm_id, name, category, unit, reorder_threshold,
   daily_ration_per_hen, livestock_category, created_by)
values
  ('de300000-0000-4000-8000-000000000003',
   'de300000-0000-4000-8000-000000000001',
   'de300000-0000-4000-8000-000000000002',
   'Aliment ponte', 'feed', 'kg', 1000, 0.12, 'layer',
   'de300000-0000-4000-8000-00000000a001'),
  ('de300000-0000-4000-8000-000000000004',
   'de300000-0000-4000-8000-000000000001',
   'de300000-0000-4000-8000-000000000002',
   'Aliment démarrage', 'feed', 'kg', 200, 0.045, 'chick',
   'de300000-0000-4000-8000-00000000a001');


-- ---------------------------------------------------------------------
-- La lecture
--
-- Une policy de plus par table d'exploitation, en lecture seule. Les
-- policies existantes ne changent pas ; PostgreSQL les combine par `or`.
-- ---------------------------------------------------------------------
create policy organizations_demo_select on public.organizations
  for select to authenticated using (is_demo);

do $do$
declare
  v_table text;
begin
  foreach v_table in array array[
    'farms', 'livestock_events', 'egg_collections', 'inventory_items',
    'inventory_movements', 'mortality_causes', 'expenses', 'sales',
    'payments', 'period_closures'
  ] loop
    execute format(
      'create policy %1$I on public.%2$I for select to authenticated '
      'using (app.is_demo_org(organization_id))',
      v_table || '_demo_select', v_table);
  end loop;
end;
$do$;

create policy profiles_demo_select on public.profiles
  for select to authenticated using (app.is_demo_persona(id));


-- LE PILOTAGE L'IGNORE (ADR-026). La console de l'equipe ne compte pas la
-- demonstration parmi les clients.
CREATE OR REPLACE FUNCTION public.platform_organizations()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_result jsonb;
begin
  if not app.is_platform_admin() then
    raise exception 'réservé à l’équipe plateforme' using errcode = '42501';
  end if;

  select coalesce(jsonb_agg(entry order by entry ->> 'name'), '[]'::jsonb)
  into v_result
  from (
    select jsonb_build_object(
             'id', o.id,
             'name', o.name,
             'slug', o.slug,
             'created_at', o.created_at,
             'legal_name', o.legal_name,
             'legal_form', o.legal_form,
             'tax_id', o.tax_id,
             'trade_register', o.trade_register,
             'tax_regime', o.tax_regime,
             'address', o.address,
             'phone', o.phone,
             'contact_email', o.contact_email,
             'farms', (
               select coalesce(
                 jsonb_agg(
                   jsonb_build_object(
                     'id', f.id, 'name', f.name, 'is_active', f.is_active
                   ) order by f.name
                 ), '[]'::jsonb)
               from public.farms f
               where f.organization_id = o.id
             ),
             'members', (
               select coalesce(
                 jsonb_agg(
                   jsonb_build_object(
                     'user_id', m.user_id,
                     'email', pr.email,
                     'full_name', pr.full_name,
                     'role', m.role,
                     'status', m.status,
                     'joined_at', m.created_at
                   ) order by m.created_at
                 ), '[]'::jsonb)
               from public.organization_members m
               left join public.profiles pr on pr.id = m.user_id
               where m.organization_id = o.id
             ),
             'pending_invitations', (
               select count(*)
               from public.invitations i
               where i.organization_id = o.id
                 and i.status = 'pending'
                 and i.expires_at > now()
             )
           ) as entry
    from public.organizations o
    where not o.is_demo
  ) rows;

  return v_result;
end;
$function$;


-- ---------------------------------------------------------------------
-- Les donnees
--
-- Chaque jour de la demo est tire d'une graine derivee de sa date : la
-- meme journee donne toujours les memes chiffres, et chaque ligne porte un
-- `operation_id` derive de sa date et de son type. Deux executions, ou une
-- relance, butent sur `unique (organization_id, operation_id)`.
-- ---------------------------------------------------------------------

-- Un tirage dans [0, 1), fixe pour un jour et une cle.
create or replace function app.demo_rand(p_day date, p_key text)
returns numeric
language sql
immutable
set search_path = ''
as $fn$
  select ('x' || substr(md5(p_day::text || ':' || p_key), 1, 8))::bit(32)::bigint
         / 4294967296.0;
$fn$;

create or replace function app.demo_op(p_day date, p_key text)
returns uuid
language sql
immutable
set search_path = ''
as $fn$
  select extensions.uuid_generate_v5(
    'de300000-0000-4000-8000-0000000000ff'::uuid,
    p_day::text || ':' || p_key);
$fn$;

-- Stock d'un article au soir du jour donne.
create or replace function app.demo_stock(p_item uuid, p_day date)
returns numeric
language sql
stable
set search_path = ''
as $fn$
  select coalesce(sum(
    case when m.movement_type in ('purchase', 'adjustment_in', 'transfer_in')
         then m.quantity else -m.quantity end), 0)
  from public.inventory_movements m
  where m.item_id = p_item and m.occurred_on <= p_day;
$fn$;

-- Une journee de la ferme de demonstration.
create or replace function app.demo_day(p_day date, p_start date)
returns void
language plpgsql
set search_path = ''
as $fn$
declare
  v_org     constant uuid := 'de300000-0000-4000-8000-000000000001';
  v_farm    constant uuid := 'de300000-0000-4000-8000-000000000002';
  v_layfeed constant uuid := 'de300000-0000-4000-8000-000000000003';
  v_chkfeed constant uuid := 'de300000-0000-4000-8000-000000000004';
  v_boss    constant uuid := 'de300000-0000-4000-8000-00000000a001';
  v_hand    constant uuid := 'de300000-0000-4000-8000-00000000a002';
  -- Un cycle de poussins : arrivee, mise en ponte a 18 semaines, reforme
  -- des plus vieilles pondeuses le lendemain.
  v_cycle   constant integer := 140;

  v_i       integer := p_day - p_start;
  v_c       integer := (p_day - p_start) % v_cycle;
  v_layers  integer;
  v_chicks  integer;
  v_qty     numeric;
  v_n       integer;
  v_rate    numeric;
  v_total   integer;
  v_price   numeric;
  v_cost    numeric;
  v_mvt     uuid;
  v_sale    uuid;
  v_cause   text;
  v_item    record;
  v_first   integer;
begin
  -- LA CLOTURE DU MOIS PRECEDENT, avant toute ecriture du nouveau.
  if v_i > 0 and extract(day from p_day) = 1 then
    insert into public.period_closures
      (organization_id, farm_id, period_month, closed_at, closed_by, note)
    values (v_org, v_farm, (p_day - interval '1 month')::date,
            p_day + time '08:00', v_boss, null)
    on conflict (organization_id, farm_id, period_month) do nothing;
  end if;

  -- LE CHEPTEL. Le premier jour, les pondeuses deja la.
  if v_i = 0 then
    insert into public.livestock_events
      (organization_id, farm_id, category, event_type, quantity, occurred_on,
       is_initial, breed, hatch_date, operation_id, created_by)
    values (v_org, v_farm, 'layer', 'arrival', 1180, p_day, true,
            'ISA Brown', p_day - 154, app.demo_op(p_day, 'layers-initial'),
            v_boss)
    on conflict (organization_id, operation_id) do nothing;
  end if;

  if v_c = 0 then
    insert into public.livestock_events
      (organization_id, farm_id, category, event_type, quantity, occurred_on,
       breed, hatch_date, operation_id, created_by)
    values (v_org, v_farm, 'chick', 'arrival', 500, p_day,
            'ISA Brown', p_day, app.demo_op(p_day, 'chicks-arrival'), v_boss)
    on conflict (organization_id, operation_id) do nothing;
  end if;

  if v_c = 126 then
    v_chicks := public.farm_population_at(v_farm, p_day, 'chick');
    if v_chicks > 0 then
      insert into public.livestock_events
        (organization_id, farm_id, category, event_type, quantity, occurred_on,
         transfer_group_id, operation_id, created_by)
      values
        (v_org, v_farm, 'chick', 'laying_start_out', v_chicks, p_day,
         app.demo_op(p_day, 'laying-group'), app.demo_op(p_day, 'laying-out'),
         v_hand),
        (v_org, v_farm, 'layer', 'laying_start_in', v_chicks, p_day,
         app.demo_op(p_day, 'laying-group'), app.demo_op(p_day, 'laying-in'),
         v_hand)
      on conflict (organization_id, operation_id) do nothing;
    end if;
  end if;

  if v_c = 127 then
    v_layers := public.farm_population_at(v_farm, p_day, 'layer');
    v_n := greatest(v_layers - 1180, 0);
    if v_n > 0 then
      insert into public.livestock_events
        (organization_id, farm_id, category, event_type, quantity, occurred_on,
         notes, operation_id, created_by)
      values (v_org, v_farm, 'layer', 'culling', v_n, p_day,
              'Réforme des plus vieilles pondeuses',
              app.demo_op(p_day, 'culling'), v_boss)
      on conflict (organization_id, operation_id) do nothing;

      insert into public.sales
        (organization_id, farm_id, sale_type, quantity, unit, unit_price, currency, status, occurred_on, customer_name,
         operation_id, created_by)
      values (v_org, v_farm, 'cull_hens', v_n, 'poule', 35000,
              'GNF', 'confirmed', p_day, 'Boucherie Soumah',
              app.demo_op(p_day, 'cull-sale'), v_boss)
      on conflict (organization_id, operation_id) do nothing
      returning id into v_sale;

      if v_sale is not null then
        insert into public.payments
          (organization_id, sale_id, amount, currency, method, paid_on,
           operation_id, created_by)
        values (v_org, v_sale, v_n * 35000, 'GNF', 'cash', p_day,
                app.demo_op(p_day, 'cull-payment'), v_boss)
        on conflict (organization_id, operation_id) do nothing;
      end if;
    end if;
  end if;

  -- LA MORTALITE, avec sa cause.
  v_layers := public.farm_population_at(v_farm, p_day, 'layer');
  if app.demo_rand(p_day, 'layer-death') < 0.35 and v_layers > 0 then
    select c.label into v_cause
    from public.mortality_causes c
    where c.organization_id = v_org and c.is_active
    order by c.position
    offset floor(app.demo_rand(p_day, 'layer-cause') * 3)::integer limit 1;

    insert into public.livestock_events
      (organization_id, farm_id, category, event_type, quantity, occurred_on,
       notes, operation_id, created_by)
    values (v_org, v_farm, 'layer', 'mortality',
            least(1 + floor(app.demo_rand(p_day, 'layer-dead') * 2)::integer,
                  v_layers),
            p_day, v_cause, app.demo_op(p_day, 'layer-mortality'), v_hand)
    on conflict (organization_id, operation_id) do nothing;
  end if;

  v_chicks := public.farm_population_at(v_farm, p_day, 'chick');
  if app.demo_rand(p_day, 'chick-death') < 0.5 and v_chicks > 0 then
    select c.label into v_cause
    from public.mortality_causes c
    where c.organization_id = v_org and c.is_active
    order by c.position
    offset floor(app.demo_rand(p_day, 'chick-cause') * 2)::integer limit 1;

    insert into public.livestock_events
      (organization_id, farm_id, category, event_type, quantity, occurred_on,
       notes, operation_id, created_by)
    values (v_org, v_farm, 'chick', 'mortality',
            least(1 + floor(app.demo_rand(p_day, 'chick-dead') * 3)::integer,
                  v_chicks),
            p_day, v_cause, app.demo_op(p_day, 'chick-mortality'), v_hand)
    on conflict (organization_id, operation_id) do nothing;
  end if;

  -- LA COLLECTE, en alveoles de 30 et oeufs a l'unite.
  v_layers := public.farm_population_at(v_farm, p_day, 'layer');
  v_rate := least(0.93, greatest(0.70,
    0.82
    + 0.05 * sin(2 * pi() * v_i / 45)
    + (app.demo_rand(p_day, 'laying') - 0.5) * 0.06));
  v_total := round(v_layers * v_rate);

  if v_total > 0 then
    insert into public.egg_collections
      (organization_id, farm_id, collection_date, trays, units, broken, dirty,
       collected_at, operation_id, created_by)
    values (v_org, v_farm, p_day, v_total / 30, v_total % 30,
            round(v_total * 0.004 + app.demo_rand(p_day, 'broken') * 3),
            round(v_total * 0.008),
            p_day + time '10:30'
              + make_interval(mins => floor(app.demo_rand(p_day, 'hour') * 120)::integer),
            app.demo_op(p_day, 'collection'), v_hand)
    on conflict (organization_id, operation_id) do nothing;
  end if;

  -- L'ALIMENT : un achat quand le stock descend sous une semaine, puis la
  -- sortie du jour a la ration de chaque article.
  for v_item in
    select i.id, i.livestock_category, i.daily_ration_per_hen
    from public.inventory_items i
    where i.id in (v_layfeed, v_chkfeed)
  loop
    v_n := public.farm_population_at(v_farm, p_day, v_item.livestock_category);
    v_qty := round(v_n * v_item.daily_ration_per_hen, 1);

    if v_qty > 0 and app.demo_stock(v_item.id, p_day - 1) < v_qty * 7 then
      v_price := round(
        (case when v_item.livestock_category = 'layer' then 5200 else 6100 end)
        * (1 + 0.05 * sin(2 * pi() * v_i / 180)) / 50) * 50;
      v_cost := case when v_item.livestock_category = 'layer'
                     then 5000 else 1000 end;

      insert into public.inventory_movements
        (organization_id, farm_id, item_id, movement_type, quantity,
         occurred_on, unit_cost, currency, notes, operation_id, created_by)
      values (v_org, v_farm, v_item.id, 'purchase', v_cost, p_day, v_price,
              'GNF', 'Provenderie de Kindia',
              app.demo_op(p_day, 'purchase-' || v_item.livestock_category),
              v_boss)
      on conflict (organization_id, operation_id) do nothing
      returning id into v_mvt;

      if v_mvt is not null then
        insert into public.expenses
          (organization_id, farm_id, category, amount, currency, status,
           incurred_on, supplier, description, inventory_movement_id,
           livestock_category, operation_id, created_by)
        values (v_org, v_farm, 'feed', v_cost * v_price, 'GNF', 'confirmed',
                p_day, 'Provenderie de Kindia',
                'Achat d’aliment', v_mvt, v_item.livestock_category,
                app.demo_op(p_day, 'feed-expense-' || v_item.livestock_category),
                v_boss)
        on conflict (organization_id, operation_id) do nothing;
      end if;
    end if;

    if v_qty > 0 then
      insert into public.inventory_movements
        (organization_id, farm_id, item_id, movement_type, quantity,
         occurred_on, source, operation_id, created_by)
      values (v_org, v_farm, v_item.id, 'consumption', v_qty, p_day,
              'auto_feed_ratio',
              app.demo_op(p_day, 'consumption-' || v_item.livestock_category),
              v_hand)
      on conflict (organization_id, operation_id) do nothing;
    end if;
  end loop;

  -- LES AUTRES DEPENSES, au rythme d'une ferme.
  if extract(day from p_day) = 5 then
    insert into public.expenses
      (organization_id, farm_id, category, amount, currency, status,
       incurred_on, supplier, description, operation_id, created_by)
    values (v_org, v_farm, 'energy',
            round((420000 + app.demo_rand(p_day, 'energy') * 80000) / 1000) * 1000,
            'GNF', 'confirmed', p_day, 'EDG', 'Électricité et gasoil',
            app.demo_op(p_day, 'energy'), v_boss)
    on conflict (organization_id, operation_id) do nothing;
  end if;

  if extract(day from p_day) = 15 then
    insert into public.expenses
      (organization_id, farm_id, category, amount, currency, status,
       incurred_on, description, operation_id, created_by)
    values (v_org, v_farm, 'transport', 200000, 'GNF', 'confirmed', p_day,
            'Livraisons au marché', app.demo_op(p_day, 'transport'), v_boss)
    on conflict (organization_id, operation_id) do nothing;
  end if;

  if extract(day from p_day) = 28 then
    insert into public.expenses
      (organization_id, farm_id, category, amount, currency, status,
       incurred_on, description, operation_id, created_by)
    values (v_org, v_farm, 'staff', 1800000, 'GNF', 'confirmed', p_day,
            'Salaires du mois', app.demo_op(p_day, 'staff'), v_boss)
    on conflict (organization_id, operation_id) do nothing;
  end if;

  if v_c in (1, 7, 21, 42, 70) then
    insert into public.expenses
      (organization_id, farm_id, category, amount, currency, status,
       incurred_on, supplier, description, livestock_category, operation_id,
       created_by)
    values (v_org, v_farm, 'health', 180000, 'GNF', 'confirmed', p_day,
            'Cabinet vétérinaire de Kindia', 'Vaccination des poussins',
            'chick', app.demo_op(p_day, 'chick-vaccine'), v_boss)
    on conflict (organization_id, operation_id) do nothing;
  end if;

  if v_i % 60 = 15 then
    insert into public.expenses
      (organization_id, farm_id, category, amount, currency, status,
       incurred_on, supplier, description, livestock_category, operation_id,
       created_by)
    values (v_org, v_farm, 'health', 250000, 'GNF', 'confirmed', p_day,
            'Cabinet vétérinaire de Kindia', 'Vitamines des pondeuses',
            'layer', app.demo_op(p_day, 'layer-vitamins'), v_boss)
    on conflict (organization_id, operation_id) do nothing;
  end if;

  -- LES VENTES D'OEUFS, lundi, mercredi et vendredi : ce qui a ete ramasse
  -- depuis la vente precedente. Le grossiste regle comptant, la revendeuse
  -- une semaine plus tard, et parfois jamais.
  if extract(isodow from p_day) in (1, 3, 5) then
    select coalesce(sum(c.total_eggs - c.broken), 0) / 30 into v_n
    from public.egg_collections c
    where c.farm_id = v_farm
      and c.collection_date between
            p_day - case when extract(isodow from p_day) = 1 then 2 else 1 end
            and p_day;
    v_n := floor(v_n * 0.97);
    v_price := round(42000 * (1 + 0.04 * sin(2 * pi() * v_i / 90)) / 500) * 500;

    if v_n >= 3 then
      v_first := floor(v_n * 0.6);

      v_sale := null;
      insert into public.sales
        (organization_id, farm_id, sale_type, quantity, unit, unit_price, currency, status, occurred_on, customer_name,
         operation_id, created_by)
      values (v_org, v_farm, 'eggs', v_first, 'alveole', v_price, 'GNF', 'confirmed', p_day,
              'Grossiste du marché de Madina',
              app.demo_op(p_day, 'sale-wholesale'), v_boss)
      on conflict (organization_id, operation_id) do nothing
      returning id into v_sale;

      if v_sale is not null then
        insert into public.payments
          (organization_id, sale_id, amount, currency, method, paid_on,
           operation_id, created_by)
        values (v_org, v_sale, v_first * v_price, 'GNF', 'orange_money', p_day,
                app.demo_op(p_day, 'payment-wholesale'), v_boss)
        on conflict (organization_id, operation_id) do nothing;
      end if;

      insert into public.sales
        (organization_id, farm_id, sale_type, quantity, unit, unit_price, currency, status, occurred_on, customer_name,
         operation_id, created_by)
      values (v_org, v_farm, 'eggs', v_n - v_first, 'alveole', v_price, 'GNF', 'confirmed', p_day,
              'Mme Bah, revendeuse',
              app.demo_op(p_day, 'sale-retail'), v_boss)
      on conflict (organization_id, operation_id) do nothing;
    end if;
  end if;

  -- Le reglement de la revendeuse, une semaine apres.
  select s.id, s.total_amount into v_sale, v_cost
  from public.sales s
  where s.organization_id = v_org
    and s.operation_id = app.demo_op(p_day - 7, 'sale-retail');

  if v_sale is not null and app.demo_rand(p_day - 7, 'unpaid') >= 0.1 then
    insert into public.payments
      (organization_id, sale_id, amount, currency, method, paid_on,
       operation_id, created_by)
    values (v_org, v_sale, v_cost, 'GNF', 'cash', p_day,
            app.demo_op(p_day, 'payment-retail'), v_boss)
    on conflict (organization_id, operation_id) do nothing;
  end if;
end;
$fn$;

-- Comble tous les jours manquants jusqu'a la veille. Une nuit manquee se
-- rattrape d'elle-meme a la suivante.
create or replace function app.demo_fill(p_until date default current_date - 1)
returns integer
language plpgsql
set search_path = ''
as $fn$
declare
  v_org   constant uuid := 'de300000-0000-4000-8000-000000000001';
  v_farm  constant uuid := 'de300000-0000-4000-8000-000000000002';
  v_start date;
  v_from  date;
  v_day   date;
  v_count integer := 0;
begin
  -- N'ECRIT QUE DANS LA DEMO. La tache tourne en `postgres`, qui passe
  -- outre RLS : c'est cette verification qui tient lieu de policy.
  if not app.is_demo_org(v_org) then
    raise exception 'organisation de démonstration introuvable';
  end if;

  -- Deux executions simultanees attendent leur tour plutot que de calculer
  -- deux fois la meme journee.
  perform pg_advisory_xact_lock(hashtext('wousson-demo-fill'));

  select min(e.occurred_on) into v_start
  from public.livestock_events e
  where e.farm_id = v_farm and e.is_initial;

  v_start := coalesce(
    v_start,
    (date_trunc('month', current_date) - interval '3 months')::date);

  select max(c.collection_date) + 1 into v_from
  from public.egg_collections c
  where c.farm_id = v_farm;

  v_from := coalesce(v_from, v_start);

  v_day := v_from;
  while v_day <= p_until loop
    perform app.demo_day(v_day, v_start);
    v_count := v_count + 1;
    v_day := v_day + 1;
  end loop;

  return v_count;
end;
$fn$;

-- Citees dans les policies de lecture : `authenticated` les evalue.
revoke all on function app.is_demo_org(uuid) from public, anon;
grant execute on function app.is_demo_org(uuid) to authenticated;
revoke all on function app.is_demo_persona(uuid) from public, anon;
grant execute on function app.is_demo_persona(uuid) to authenticated;

revoke all on function app.demo_rand(date, text) from public, anon, authenticated;
revoke all on function app.demo_op(date, text) from public, anon, authenticated;
revoke all on function app.demo_stock(uuid, date) from public, anon, authenticated;
revoke all on function app.demo_day(date, date) from public, anon, authenticated;
revoke all on function app.demo_fill(date) from public, anon, authenticated;
revoke all on function app.guard_demo_mark() from public, anon, authenticated;
revoke all on function app.guard_not_demo() from public, anon, authenticated;

select app.demo_fill();

-- Chaque nuit a 00 h 15, heure de Conakry (UTC).
select cron.schedule(
  'wousson-demo-daily',
  '15 0 * * *',
  $cron$select app.demo_fill()$cron$
);
