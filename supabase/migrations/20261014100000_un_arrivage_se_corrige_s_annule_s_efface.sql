-- =====================================================================
-- Un arrivage se corrige, s'annule ou s'efface (ADR-037)
--
-- Apres chaque geste, l'effectif de la categorie est recalcule a chaque
-- date portant un evenement : s'il passe sous zero, le geste est refuse.
-- =====================================================================

-- ---------------------------------------------------------------------
-- 1. L'annulation
-- ---------------------------------------------------------------------

alter table public.livestock_events
  add column cancelled_at timestamptz,
  add column cancelled_by uuid references auth.users (id) on delete set null;

-- La mise en place porte l'age du cheptel : elle se corrige, elle ne
-- s'annule pas.
alter table public.livestock_events
  add constraint livestock_events_only_arrival_cancelled
  check (cancelled_at is null or (event_type = 'arrival' and not is_initial));

comment on column public.livestock_events.cancelled_at is
  'Arrivage annule : la ligne reste affichee, barree, et ne compte plus.';


-- ---------------------------------------------------------------------
-- 2. Ce qui compte ignore l'annule
-- ---------------------------------------------------------------------

create or replace view public.farm_populations
with (security_invoker = true)
as
select
  e.organization_id,
  e.farm_id,
  e.category,
  sum(
    case e.event_type
      when 'arrival'          then  e.quantity
      when 'transfer_in'      then  e.quantity
      when 'laying_start_in'  then  e.quantity
      when 'mortality'        then -e.quantity
      when 'culling'          then -e.quantity
      when 'transfer_out'     then -e.quantity
      when 'laying_start_out' then -e.quantity
    end
  )::integer as current_count,
  max(e.occurred_on) as last_event_on,
  min(e.hatch_date) filter (where e.event_type = 'arrival') as hatch_date
from public.livestock_events e
where e.cancelled_at is null
group by e.organization_id, e.farm_id, e.category;

create or replace view public.farm_totals
with (security_invoker = true)
as
select
  e.organization_id,
  e.farm_id,
  sum(
    case e.event_type
      when 'arrival'          then  e.quantity
      when 'transfer_in'      then  e.quantity
      when 'laying_start_in'  then  e.quantity
      when 'mortality'        then -e.quantity
      when 'culling'          then -e.quantity
      when 'transfer_out'     then -e.quantity
      when 'laying_start_out' then -e.quantity
    end
  )::integer as current_count,
  max(e.occurred_on) as last_event_on
from public.livestock_events e
where e.cancelled_at is null
group by e.organization_id, e.farm_id;

create or replace function public.farm_population_at(
  p_farm_id  uuid,
  p_on_date  date,
  p_category public.livestock_category default null
)
returns integer
language sql
stable
set search_path = ''
as $fn$
  select coalesce(sum(
    case e.event_type
      when 'arrival'          then  e.quantity
      when 'transfer_in'      then  e.quantity
      when 'laying_start_in'  then  e.quantity
      when 'mortality'        then -e.quantity
      when 'culling'          then -e.quantity
      when 'transfer_out'     then -e.quantity
      when 'laying_start_out' then -e.quantity
    end
  ), 0)::integer
  from public.livestock_events e
  where e.farm_id = p_farm_id
    and e.occurred_on <= p_on_date
    and e.cancelled_at is null
    and (p_category is null or e.category = p_category);
$fn$;

create or replace function public.livestock_by_period(
  p_farm_id  uuid,
  p_grain    public.period_grain,
  p_from     date,
  p_to       date,
  p_category public.livestock_category default null
)
returns table (
  period_start          date,
  period_end            date,
  arrivals              bigint,
  mortalities           bigint,
  cullings              bigint,
  transfers_in          bigint,
  transfers_out         bigint,
  laying_starts         bigint,
  closing_count         integer,
  mortality_rate_percent numeric
)
language sql
stable
set search_path = ''
as $fn$
  select
    s.period_start,
    s.period_end,
    coalesce(sum(e.quantity) filter (where e.event_type = 'arrival'), 0)::bigint,
    coalesce(sum(e.quantity) filter (where e.event_type = 'mortality'), 0)::bigint,
    coalesce(sum(e.quantity) filter (where e.event_type = 'culling'), 0)::bigint,
    coalesce(sum(e.quantity) filter (where e.event_type = 'transfer_in'), 0)::bigint,
    coalesce(sum(e.quantity) filter (where e.event_type = 'transfer_out'), 0)::bigint,
    coalesce(sum(e.quantity) filter (
      where e.event_type = case
        when p_category = 'chick' then 'laying_start_out'::public.flock_event_type
        else 'laying_start_in'::public.flock_event_type
      end
    ), 0)::bigint,
    public.farm_population_at(
      p_farm_id, least(s.period_end, p_to), p_category) as closing_count,
    round(
      (coalesce(sum(e.quantity) filter (where e.event_type = 'mortality'), 0)::numeric * 100)
        / nullif(
            public.farm_population_at(
              p_farm_id, s.period_start - 1, p_category)
            + coalesce(sum(e.quantity) filter (
                where e.event_type in ('arrival', 'transfer_in', 'laying_start_in')
              ), 0),
            0
          ),
      2
    ) as mortality_rate_percent
  from app.period_series(p_grain, p_from, p_to) s
  left join public.livestock_events e
    on e.farm_id = p_farm_id
   and e.occurred_on between s.period_start and s.period_end
   and e.occurred_on between p_from and p_to
   and e.cancelled_at is null
   and (p_category is null or e.category = p_category)
  group by s.period_start, s.period_end
  order by s.period_start;
$fn$;


-- ---------------------------------------------------------------------
-- 3. La garde : jamais sous zero, a aucune date
--
-- L'effectif ne peut baisser qu'aux dates qui portent un evenement : on
-- prend le minimum sur celles-la, depuis la plus ancienne date touchee.
--
-- Un historique deja negatif (mortalite saisie avant l'arrivage) ne
-- bloque pas tout : `p_floor` est le point bas d'avant le geste, et seul
-- un geste qui l'aggrave sous zero est refuse.
-- ---------------------------------------------------------------------

create or replace function app.population_low_point(
  p_farm_id  uuid,
  p_category public.livestock_category,
  p_from     date,
  out low_day   date,
  out low_count integer
)
language sql
stable
security definer
set search_path = ''
as $fn$
  select d.jour, public.farm_population_at(p_farm_id, d.jour, p_category)
  from (
    select p_from as jour
    union
    select distinct e.occurred_on
      from public.livestock_events e
     where e.farm_id = p_farm_id
       and e.category = p_category
       and e.occurred_on >= p_from
  ) d
  order by 2, 1
  limit 1;
$fn$;

create or replace function app.assert_population_not_negative(
  p_farm_id  uuid,
  p_category public.livestock_category,
  p_from     date,
  p_floor    integer default 0
)
returns void
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_low record;
begin
  select * into v_low from app.population_low_point(p_farm_id, p_category, p_from);

  if v_low.low_count >= least(p_floor, 0) then
    return;
  end if;

  if p_category = 'chick' then
    raise exception 'l’effectif des poussins passerait à % le %',
      v_low.low_count, to_char(v_low.low_day, 'DD/MM/YYYY')
      using errcode = '23514';
  end if;

  raise exception 'l’effectif des pondeuses passerait à % le %',
    v_low.low_count, to_char(v_low.low_day, 'DD/MM/YYYY')
    using errcode = '23514';
end;
$fn$;

revoke all on function app.population_low_point(
  uuid, public.livestock_category, date) from public, anon, authenticated;
revoke all on function app.assert_population_not_negative(
  uuid, public.livestock_category, date, integer) from public, anon, authenticated;


-- Verrouille l'arrivage et verifie que l'appelant peut le reprendre :
-- les memes personnes que pour le saisir.
create or replace function app.lock_arrival(p_event_id uuid)
returns public.livestock_events
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_event public.livestock_events%rowtype;
begin
  if (select auth.uid()) is null then
    raise exception 'authentification requise' using errcode = '42501';
  end if;

  select * into v_event
  from public.livestock_events e
  where e.id = p_event_id
  for update;

  if not found
     or not (v_event.farm_id = any (app.current_user_farm_ids())) then
    raise exception 'arrivage introuvable' using errcode = 'P0002';
  end if;

  if not (
    app.has_org_role(v_event.organization_id, array['farm_manager']::public.org_role[])
    or app.has_duty(v_event.organization_id, 'collection')
  ) then
    raise exception 'ce geste n’appartient pas à votre rôle' using errcode = '42501';
  end if;

  if v_event.event_type <> 'arrival' then
    raise exception 'seul un arrivage se modifie ou s’annule' using errcode = '22023';
  end if;

  return v_event;
end;
$fn$;

revoke all on function app.lock_arrival(uuid) from public, anon, authenticated;


-- ---------------------------------------------------------------------
-- 4. Modifier
--
-- Les declencheurs d'abonnement, de date future et de cloture couvrent
-- deja `update`, sur l'ancienne date comme sur la nouvelle.
-- ---------------------------------------------------------------------

create or replace function public.correct_livestock_arrival(
  p_event_id    uuid,
  p_quantity    integer,
  p_occurred_on date,
  p_hatch_date  date,
  p_notes       text
)
returns void
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_event public.livestock_events%rowtype := app.lock_arrival(p_event_id);
  v_from  date := least(v_event.occurred_on, p_occurred_on);
  v_floor integer;
begin
  if v_event.cancelled_at is not null then
    raise exception 'cet arrivage est annulé' using errcode = '22023';
  end if;

  select l.low_count into v_floor
  from app.population_low_point(v_event.farm_id, v_event.category, v_from) l;

  update public.livestock_events
     set quantity    = p_quantity,
         occurred_on = p_occurred_on,
         hatch_date  = p_hatch_date,
         notes       = nullif(btrim(p_notes), '')
   where id = v_event.id;

  perform app.assert_population_not_negative(
    v_event.farm_id, v_event.category, v_from, v_floor);
end;
$fn$;


-- ---------------------------------------------------------------------
-- 5. Annuler
-- ---------------------------------------------------------------------

create or replace function public.cancel_livestock_arrival(p_event_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_event public.livestock_events%rowtype := app.lock_arrival(p_event_id);
begin
  if v_event.is_initial then
    raise exception 'la mise en place ne s’annule pas : corrigez-la'
      using errcode = '22023';
  end if;

  -- Rejoue : deja fait.
  if v_event.cancelled_at is not null then
    return;
  end if;

  update public.livestock_events
     set cancelled_at = now(),
         cancelled_by = (select auth.uid())
   where id = v_event.id;

  perform app.assert_population_not_negative(
    v_event.farm_id, v_event.category, v_event.occurred_on);
end;
$fn$;

revoke all on function public.correct_livestock_arrival(uuid, integer, date, date, text)
  from public, anon;
revoke all on function public.cancel_livestock_arrival(uuid) from public, anon;

grant execute on function public.correct_livestock_arrival(uuid, integer, date, date, text)
  to authenticated;
grant execute on function public.cancel_livestock_arrival(uuid) to authenticated;


-- ---------------------------------------------------------------------
-- 6. Supprimer
--
-- La policy de l'ADR-028 s'ouvre aux arrivages hors mise en place. Le
-- garde d'avant (mois clos, abonnement) et la trace d'apres sont deja la.
-- ---------------------------------------------------------------------

drop policy livestock_events_delete on public.livestock_events;
create policy livestock_events_delete on public.livestock_events
  for delete to authenticated
  using (
    (event_type = 'mortality' or (event_type = 'arrival' and not is_initial))
    and app.has_farm_access(farm_id)
    and (
      app.has_duty(organization_id, 'collection')
      or app.has_org_role(organization_id, array['farm_manager']::public.org_role[])
    )
  );

create or replace function app.guard_arrival_delete()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  perform app.assert_population_not_negative(old.farm_id, old.category, old.occurred_on);
  return old;
end;
$fn$;

revoke all on function app.guard_arrival_delete() from public, anon, authenticated;

-- Apres l'effacement : c'est l'effectif sans la ligne qui se controle.
-- La plateforme passe outre, comme dans `guard_entry_delete`.
create trigger livestock_events_arrival_delete_population
  after delete on public.livestock_events
  for each row
  when (old.event_type = 'arrival' and auth.uid() is not null and not app.is_platform_admin())
  execute function app.guard_arrival_delete();


-- ---------------------------------------------------------------------
-- 7. La trace d'une modification ou d'une annulation
-- ---------------------------------------------------------------------

create trigger livestock_events_audit_update
  after update on public.livestock_events
  for each row
  when (auth.uid() is not null and not app.is_platform_admin())
  execute function app.record_audit();
