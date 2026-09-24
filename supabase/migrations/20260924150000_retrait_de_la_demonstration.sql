-- =====================================================================
-- La demonstration est retiree (ADR-031, qui remplace l'ADR-025)
--
-- Premier temps : tout part, sauf la colonne `organizations.is_demo`.
-- L'application deja publiee la lit encore ; sans organisation marquee,
-- elle ne trouve plus de demonstration et n'en montre aucune. La colonne
-- partira par une migration suivante, une fois l'application republiee.
--
-- N'EFFACE QUE LA DEMO : identifiants constants, et verification de la
-- marque avant toute suppression.
-- =====================================================================

-- La tache de nuit, avant tout : elle ne doit plus rien ecrire.
do $do$
begin
  if exists (select 1 from pg_extension where extname = 'pg_cron') then
    perform cron.unschedule(j.jobid)
    from cron.job j
    where j.jobname = 'wousson-demo-daily';
  end if;
end;
$do$;


-- ---------------------------------------------------------------------
-- La lecture
-- ---------------------------------------------------------------------
drop policy if exists organizations_demo_select on public.organizations;
drop policy if exists profiles_demo_select on public.profiles;

do $do$
declare
  v_table text;
begin
  foreach v_table in array array[
    'farms', 'livestock_events', 'egg_collections', 'inventory_items',
    'inventory_movements', 'mortality_causes', 'expenses', 'sales',
    'payments', 'period_closures'
  ] loop
    execute format('drop policy if exists %I on public.%I',
                   v_table || '_demo_select', v_table);
  end loop;
end;
$do$;


-- ---------------------------------------------------------------------
-- Les donnees
-- ---------------------------------------------------------------------
drop trigger if exists organizations_guard_demo_mark on public.organizations;

do $do$
declare
  v_org  constant uuid := 'de300000-0000-4000-8000-000000000001';
  v_farm record;
begin
  if not exists (
    select 1 from public.organizations where id = v_org and is_demo
  ) then
    -- Deja retiree, ou jamais posee : rien a effacer.
    return;
  end if;

  for v_farm in
    select id from public.farms where organization_id = v_org
  loop
    perform app.purge_farm_contents(v_farm.id);
  end loop;

  delete from public.organizations where id = v_org and is_demo;
end;
$do$;

-- Les personnages : `app.demo_personas` part avec eux, en cascade.
delete from auth.users
where id in ('de300000-0000-4000-8000-00000000a001',
             'de300000-0000-4000-8000-00000000a002')
  and email like '%@demonstration.wousson.invalid';


-- ---------------------------------------------------------------------
-- Les gardes et les fonctions
-- ---------------------------------------------------------------------
drop trigger if exists organization_members_not_demo on public.organization_members;
drop trigger if exists invitations_not_demo on public.invitations;
drop trigger if exists farm_members_not_demo on public.farm_members;
drop trigger if exists subscriptions_not_demo on public.subscriptions;

drop function if exists app.demo_fill(date);
drop function if exists app.demo_day(date, date);
drop function if exists app.demo_stock(uuid, date);
drop function if exists app.demo_op(date, text);
drop function if exists app.demo_rand(date, text);
drop function if exists app.guard_not_demo();
drop function if exists app.guard_demo_mark();
drop function if exists app.is_demo_persona(uuid);
drop function if exists app.is_demo_org(uuid);
drop table if exists app.demo_personas;

-- Seule la demonstration se servait de pg_cron. Une tache posee depuis le
-- tableau de bord le garderait en place.
do $do$
begin
  if exists (select 1 from pg_extension where extname = 'pg_cron')
     and not exists (select 1 from cron.job) then
    drop extension pg_cron;
  end if;
end;
$do$;
