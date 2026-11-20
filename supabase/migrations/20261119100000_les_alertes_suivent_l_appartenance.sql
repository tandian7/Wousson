-- =====================================================================
-- Les alertes suivent l'appartenance, et disent ce qui est vrai
--
-- Retours de l'essai du 18 novembre 2026 :
--
-- 1. Un compte retiré d'une organisation, puis revenu avec la sienne,
--    lisait encore les alertes de l'ancienne : la lecture ne vérifiait que
--    `user_id`. Une alerte porte le nom d'une ferme et d'un client ; elle
--    ne survit pas au départ de son destinataire.
-- 2. « Collecte non saisie » était réclamée pour des jours où la ferme
--    n'avait encore aucune pondeuse : le filtre portait sur l'effectif
--    d'aujourd'hui, pas sur celui du jour réclamé.
-- 3. Un stock réapprovisionné gardait son alerte « Stock bas », avec
--    l'ancien chiffre. Une alerte dont la condition ne tient plus
--    disparaît ; celle qui tient encore porte le chiffre du moment.
-- 4. Les textes n'avaient pas d'accents.
-- =====================================================================


-- ---------------------------------------------------------------------
-- 1. Lecture : destinataire, membre actif, ferme dans son périmètre
-- ---------------------------------------------------------------------

drop policy notifications_select_own on public.notifications;

create policy notifications_select_own
  on public.notifications
  for select
  to authenticated
  using (
    user_id = (select auth.uid())
    and dismissed_at is null
    and app.is_org_member(organization_id)
    and app.has_farm_access(farm_id)
  );


-- Le départ efface la boîte de cette organisation. La policy suffirait à
-- la masquer ; l'effacer évite qu'un retour la fasse réapparaître.
create or replace function app.forget_member_notifications()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  delete from public.notifications n
   where n.user_id = old.user_id
     and n.organization_id = old.organization_id;
  return old;
end;
$fn$;

revoke all on function app.forget_member_notifications()
  from public, anon, authenticated;

create trigger organization_members_forget_notifications
  after delete on public.organization_members
  for each row execute function app.forget_member_notifications();

-- Les alertes déjà orphelines : leur destinataire n'appartient plus à
-- l'organisation qu'elles décrivent.
delete from public.notifications n
 where not exists (
   select 1 from public.organization_members om
    where om.user_id = n.user_id
      and om.organization_id = n.organization_id
 );


-- ---------------------------------------------------------------------
-- 2. Un nombre écrit à la française : 1 250,5
-- ---------------------------------------------------------------------

create or replace function app.french_number(p_value numeric)
returns text
language sql
immutable
set search_path = ''
as $fn$
  select case when p_value < 0 then '-' else '' end
    || regexp_replace(
         trunc(abs(round(p_value, 3)))::text,
         '(\d)(?=(\d{3})+$)', '\1' || chr(8239), 'g')
    || coalesce(
         ',' || nullif(
           substr(trim_scale(abs(round(p_value, 3)) - trunc(abs(round(p_value, 3))))::text, 3),
           ''),
         '');
$fn$;

comment on function app.french_number(numeric) is
  'Nombre lisible en français : espace fine entre les milliers, virgule '
  'décimale, jamais de zéro ni de point final.';

revoke all on function app.french_number(numeric) from public, anon, authenticated;


-- ---------------------------------------------------------------------
-- 3. La production des alertes
--
-- Réécrite en entier. Changent : les textes, la règle de la collecte
-- (pondeuses présentes CE jour-là) et le nettoyage, en tête, des alertes
-- devenues fausses.
-- ---------------------------------------------------------------------

create or replace function public.refresh_notifications()
returns integer
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_user     uuid := (select auth.uid());
  v_org      uuid;
  v_role     public.org_role;
  v_today    date;
  v_midnight timestamptz;
  v_due      integer;
  v_farms    uuid[];
  v_created  integer := 0;
  v_batch    integer;
begin
  if v_user is null then
    raise exception 'authentification requise'
      using errcode = '42501';
  end if;

  select om.organization_id, om.role
    into v_org, v_role
  from public.organization_members om
  where om.user_id = v_user
    and om.status = 'active'
  order by om.created_at
  limit 1;

  if v_org is null then
    return 0;
  end if;

  select (now() at time zone o.timezone)::date,
         date_trunc('day', now() at time zone o.timezone)
           at time zone o.timezone,
         o.receivable_due_days
    into v_today, v_midnight, v_due
  from public.organizations o
  where o.id = v_org;

  v_farms := app.current_user_farm_ids();

  if cardinality(v_farms) = 0 then
    return 0;
  end if;

  -- --- Ce qui n'est plus vrai s'efface ----------------------------------
  --
  -- Seules les alertes visibles : une alerte supprimée par son
  -- destinataire reste, elle sert de garde contre un doublon (ADR-041).
  delete from public.notifications n
   where n.user_id = v_user
     and n.dismissed_at is null
     and (
       (n.kind = 'inventory_low' and not exists (
          select 1
            from public.inventory_items i
            left join public.inventory_levels l
              on l.item_id = i.id and l.farm_id = i.farm_id
           where i.id = n.subject_id
             and i.is_active
             and i.reorder_threshold is not null
             and coalesce(l.current_quantity, 0) <= i.reorder_threshold))
       or (n.kind = 'receivable_overdue' and not exists (
          select 1 from public.sale_balances b
           where b.sale_id = n.subject_id
             and b.outstanding_amount > 0))
       or (n.kind = 'collection_missing' and (
          exists (
            select 1 from public.egg_collections c
             where c.farm_id = n.subject_id
               and c.collection_date = n.occurred_on)
          or public.farm_population_at(n.subject_id, n.occurred_on, 'layer') <= 0))
     );

  -- --- Rupture de stock ------------------------------------------------
  if app.notification_enabled(v_user, v_org, 'inventory_low', 'in_app', v_role)
  then
    -- Celle qui tient encore porte le chiffre d'aujourd'hui.
    update public.notifications n
       set body = 'Il reste ' || app.french_number(coalesce(l.current_quantity, 0))
                  || ' ' || i.unit || ' sur un seuil de '
                  || app.french_number(i.reorder_threshold)
                  || ' ' || i.unit || ' à ' || f.name || '.'
      from public.inventory_items i
      join public.farms f on f.id = i.farm_id
      left join public.inventory_levels l
        on l.item_id = i.id and l.farm_id = i.farm_id
     where n.user_id = v_user
       and n.kind = 'inventory_low'
       and n.dismissed_at is null
       and n.subject_id = i.id;

    insert into public.notifications
      (organization_id, farm_id, user_id, kind, subject_id, occurred_on,
       title, body)
    select
      i.organization_id,
      i.farm_id,
      v_user,
      'inventory_low',
      i.id,
      v_today,
      'Stock bas : ' || i.name,
      'Il reste ' || app.french_number(coalesce(l.current_quantity, 0))
        || ' ' || i.unit || ' sur un seuil de '
        || app.french_number(i.reorder_threshold)
        || ' ' || i.unit || ' à ' || f.name || '.'
    from public.inventory_items i
    join public.farms f on f.id = i.farm_id
    left join public.inventory_levels l
      on l.item_id = i.id and l.farm_id = i.farm_id
    where i.organization_id = v_org
      and i.farm_id = any (v_farms)
      and i.is_active
      and i.reorder_threshold is not null
      and coalesce(l.current_quantity, 0) <= i.reorder_threshold
      and not exists (
        select 1
        from public.notifications n
        where n.user_id = v_user
          and n.kind = 'inventory_low'
          and n.subject_id = i.id
          and (n.read_at is null or n.dismissed_at >= v_midnight)
      )
    on conflict on constraint notifications_once do nothing;

    get diagnostics v_batch = row_count;
    v_created := v_created + v_batch;
  end if;

  -- --- Créance en retard -----------------------------------------------
  if app.notification_enabled(v_user, v_org, 'receivable_overdue', 'in_app',
                              v_role)
  then
    insert into public.notifications
      (organization_id, farm_id, user_id, kind, subject_id, occurred_on,
       title, body)
    select
      b.organization_id,
      b.farm_id,
      v_user,
      'receivable_overdue',
      b.sale_id,
      v_today,
      'Créance en retard : ' || coalesce(b.customer_name, 'client sans nom'),
      app.french_number(b.outstanding_amount) || ' '
        || b.currency::text || ' restent dus depuis la vente du '
        || to_char(b.occurred_on, 'DD/MM/YYYY') || '.'
    from public.sale_balances b
    where b.organization_id = v_org
      and b.farm_id = any (v_farms)
      and b.outstanding_amount > 0
      and b.occurred_on <= v_today - v_due
      and not exists (
        select 1
        from public.notifications n
        where n.user_id = v_user
          and n.kind = 'receivable_overdue'
          and n.subject_id = b.sale_id
          and (n.read_at is null or n.dismissed_at >= v_midnight)
      )
    on conflict on constraint notifications_once do nothing;

    get diagnostics v_batch = row_count;
    v_created := v_created + v_batch;
  end if;

  -- --- Collecte non saisie ---------------------------------------------
  --
  -- Sept jours en arrière, le jour en cours exclu : la collecte se fait
  -- quand on ramasse. Un jour n'est réclamé que si la ferme comptait des
  -- pondeuses CE jour-là : avant la mise en place, aucune bête ne pondait.
  if app.notification_enabled(v_user, v_org, 'collection_missing', 'in_app',
                              v_role)
  then
    insert into public.notifications
      (organization_id, farm_id, user_id, kind, subject_id, occurred_on,
       title, body)
    select
      f.organization_id,
      f.id,
      v_user,
      'collection_missing',
      f.id,
      jour::date,
      'Collecte non saisie à ' || f.name,
      'Aucune collecte n’a été enregistrée pour la journée du '
        || to_char(jour::date, 'DD/MM/YYYY') || '.'
    from public.farms f
    cross join lateral generate_series(v_today - 7, v_today - 1,
                                       interval '1 day') as jour
    where f.organization_id = v_org
      and f.id = any (v_farms)
      and public.farm_population_at(f.id, jour::date, 'layer') > 0
      and not exists (
        select 1
        from public.egg_collections c
        where c.farm_id = f.id
          and c.collection_date = jour::date
      )
      and not exists (
        select 1
        from public.notifications n
        where n.user_id = v_user
          and n.kind = 'collection_missing'
          and n.subject_id = f.id
          and n.occurred_on = jour::date
      )
    on conflict on constraint notifications_once do nothing;

    get diagnostics v_batch = row_count;
    v_created := v_created + v_batch;
  end if;

  return v_created;
end;
$fn$;

comment on function public.refresh_notifications() is
  'Efface les alertes de l''appelant qui ne sont plus vraies, met à jour '
  'le chiffre de celles qui tiennent, et produit celles qui manquent. '
  'Retourne le nombre créées. Idempotente.';


-- ---------------------------------------------------------------------
-- 4. Les alertes déjà écrites prennent leurs accents
-- ---------------------------------------------------------------------

update public.notifications
   set title = regexp_replace(title, '^Collecte non saisie a ', 'Collecte non saisie à '),
       body  = replace(body,
                 'Aucune collecte n a ete enregistree pour la journee du ',
                 'Aucune collecte n’a été enregistrée pour la journée du ')
 where kind = 'collection_missing';

update public.notifications
   set title = regexp_replace(title, '^Creance en retard : ', 'Créance en retard : ')
 where kind = 'receivable_overdue';

update public.notifications
   set body = regexp_replace(body, '^(Il reste .* sur un seuil de \S+ \S+) a ', '\1 à ')
 where kind = 'inventory_low';
