-- =====================================================================
-- Une alerte se supprime (ADR-041)
--
-- La ligne reste en base, masquée : c'est elle qui empêche
-- `refresh_notifications` de reproduire aussitôt la même alerte (une
-- collecte manquante se dédoublonne sur son jour). Supprimer vaut lecture.
-- =====================================================================

alter table public.notifications
  add column dismissed_at timestamptz;

comment on column public.notifications.dismissed_at is
  'Supprimée par son destinataire : la ligne ne lui est plus rendue, et sert encore de garde contre un doublon.';

drop policy notifications_select_own on public.notifications;

create policy notifications_select_own
  on public.notifications
  for select
  to authenticated
  using (user_id = (select auth.uid()) and dismissed_at is null);


-- Pas de « tout supprimer » par défaut : contrairement au marquage lu,
-- une liste vide ou absente est refusée.
create or replace function public.dismiss_notifications(p_ids uuid[])
returns integer
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_user  uuid := (select auth.uid());
  v_count integer;
begin
  if v_user is null then
    raise exception 'authentification requise' using errcode = '42501';
  end if;

  if p_ids is null or cardinality(p_ids) = 0 then
    raise exception 'aucune alerte désignée' using errcode = '22023';
  end if;

  update public.notifications n
     set dismissed_at = now(),
         read_at = coalesce(n.read_at, now())
   where n.user_id = v_user
     and n.dismissed_at is null
     and n.id = any (p_ids);

  get diagnostics v_count = row_count;
  return v_count;
end;
$fn$;

comment on function public.dismiss_notifications(uuid[]) is
  'Supprime de la boîte de l’appelant les alertes désignées, lues ou non. Retourne le nombre supprimé ; rejouée, elle ne supprime rien.';

revoke all on function public.dismiss_notifications(uuid[]) from public, anon;
grant execute on function public.dismiss_notifications(uuid[]) to authenticated;


-- ---------------------------------------------------------------------
-- Une alerte supprimée ne revient pas le jour même
--
-- Supprimer vaut lecture, et une alerte lue se reproduit dès que sa
-- condition tient encore : sans cette garde, un stock bas signalé lundi
-- et supprimé mercredi reviendrait à l'instant, daté de mercredi. Elle
-- revient le lendemain, si le stock est toujours bas.
--
-- La fonction est réécrite en entier ; seuls changent `v_midnight` et la
-- garde des deux alertes d'état.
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

  -- Ni membre actif, ni perimetre : rien a signaler. L'equipe plateforme
  -- passe par ici sans rien recevoir, et c'est la frontiere de l'ADR-004.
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

  -- --- Rupture de stock ------------------------------------------------
  -- Un article sans seuil n'alerte pas : `reorder_threshold` a `null`
  -- signifie explicitement « ne me previens pas pour celui-la ».
  if app.notification_enabled(v_user, v_org, 'inventory_low', 'in_app', v_role)
  then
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
      'Il reste ' || trim(to_char(coalesce(l.current_quantity, 0), 'FM999999990.###'))
        || ' ' || i.unit || ' sur un seuil de '
        || trim(to_char(i.reorder_threshold, 'FM999999990.###'))
        || ' ' || i.unit || ' a ' || f.name || '.'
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

  -- --- Creance en retard -----------------------------------------------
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
      'Creance en retard : ' || coalesce(b.customer_name, 'client sans nom'),
      trim(to_char(b.outstanding_amount, 'FM999999999990.00')) || ' '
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
  -- SEPT JOURS EN ARRIERE, PAS UN SEUL. Un agent qui revient apres trois
  -- jours d'absence doit voir les trois trous, pas seulement celui d'hier.
  --
  -- LE JOUR EN COURS EST EXCLU. La collecte se fait quand l'agent ramasse,
  -- sans contrainte d'horaire : signaler l'absence a onze heures du matin
  -- reprocherait un retard qui n'en est pas un.
  --
  -- UNE FERME SANS PONDEUSE NE PRODUIT PAS D'OEUFS. Le filtre porte sur
  -- la categorie `layer` et non sur le total : une ferme qui n'eleve que
  -- des poussins reclamerait sinon une collecte tous les jours, pour des
  -- oeufs qu'aucune bete ne peut pondre (ADR-021).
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
      'Collecte non saisie a ' || f.name,
      'Aucune collecte n a ete enregistree pour la journee du '
        || to_char(jour::date, 'DD/MM/YYYY') || '.'
    from public.farms f
    join public.farm_populations p
      on p.farm_id = f.id
     and p.category = 'layer'
     and p.current_count > 0
    cross join lateral generate_series(v_today - 7, v_today - 1,
                                       interval '1 day') as jour
    where f.organization_id = v_org
      and f.id = any (v_farms)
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
  'Produit les alertes manquantes pour l''appelant seul, et retourne le '
  'nombre creees. Idempotente : rejouee, elle ne cree rien.';
