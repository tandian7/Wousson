-- =====================================================================
-- Notifications
--
-- TROIS ALERTES, ET AUCUNE INVENTEE. Rupture de stock, creance en retard,
-- collecte du jour non saisie : les trois conditions se lisent deja dans
-- les donnees, aucune n'exige de nouvelle saisie.
--
-- CALCULEES A LA DEMANDE, JAMAIS PAR UNE TACHE PLANIFIEE. La pile n'a pas
-- d'ordonnanceur, et le seul canal en service est l'application. Une
-- notification que personne n'ouvre l'application pour lire n'a pas de
-- lecteur : la produire d'avance ne servirait a rien. `refresh_notifications`
-- est donc appelee par le client, et n'ecrit que pour l'appelant.
--
-- IDEMPOTENTE, DEUX FOIS PLUTOT QU'UNE (question 2 des neuf). La cle
-- unique interdit deux lignes pour le meme sujet le meme jour ; et tant
-- qu'une alerte n'est pas lue, la meme condition n'en cree pas d'autre.
-- Sans la seconde regle, un stock bas pendant trois semaines produirait
-- vingt-et-une lignes identiques.
--
-- LES LIGNES NE S'ECRIVENT PAS DEPUIS LE CLIENT. `authenticated` ne recoit
-- que `select` sur les deux tables : tout le reste passe par des fonctions
-- `security definer`, qui savent pour qui elles ecrivent.
-- =====================================================================


-- ---------------------------------------------------------------------
-- Vocabulaire
-- ---------------------------------------------------------------------
create type public.notification_kind as enum (
  'inventory_low',
  'receivable_overdue',
  'collection_missing'
);

comment on type public.notification_kind is
  'Ce qui declenche une alerte. Chaque valeur correspond a une condition '
  'lisible dans les donnees existantes, jamais a une saisie supplementaire.';

create type public.notification_channel as enum (
  'in_app',
  'email',
  'sms'
);

comment on type public.notification_channel is
  'Par ou l''alerte part. Seul in_app est en service : email et sms '
  'attendent un fournisseur d''envoi, et sont enregistrables des '
  'maintenant pour ne pas avoir a migrer les preferences ensuite.';


-- ---------------------------------------------------------------------
-- Au bout de combien de jours une creance est en retard
--
-- IL N'Y A PAS DE DATE D'ECHEANCE SUR UNE VENTE, et il n'en faut pas :
-- sur un marche de Conakry, une alveole se vend sans terme ecrit. Le
-- delai est une pratique d'exploitation, donc un reglage d'organisation.
-- ---------------------------------------------------------------------
alter table public.organizations
  add column if not exists receivable_due_days integer not null
    default 30
    check (receivable_due_days between 1 and 365);

comment on column public.organizations.receivable_due_days is
  'Nombre de jours apres la vente au-dela duquel un solde impaye est '
  'signale en retard.';


-- ---------------------------------------------------------------------
-- Preferences
--
-- UNE LIGNE N'EXISTE QUE SI ELLE A ETE CHOISIE. L'absence vaut le defaut
-- du role, calcule par `app.notification_default`. Semer trois lignes par
-- membre a la creation aurait fige les defauts au jour de l'inscription :
-- ajouter une alerte plus tard ne serait parvenu a personne.
-- ---------------------------------------------------------------------
create table public.notification_preferences (
  organization_id uuid not null
    references public.organizations (id) on delete cascade,
  user_id         uuid not null
    references auth.users (id) on delete cascade,
  kind            public.notification_kind not null,
  channel         public.notification_channel not null,
  enabled         boolean not null,
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now(),

  primary key (user_id, organization_id, kind, channel)
);

comment on table public.notification_preferences is
  'Ce dont un membre veut etre prevenu, et par quel canal. Une ligne '
  'absente vaut le defaut de son role.';

alter table public.notification_preferences enable row level security;

create index notification_preferences_org_idx
  on public.notification_preferences (organization_id, user_id);


-- ---------------------------------------------------------------------
-- Notifications
--
-- `subject_id` EST TOUJOURS RENSEIGNE, et c'est ce qui rend la cle unique
-- utilisable : l'article pour un stock, la vente pour une creance, la
-- ferme pour une collecte manquante. Une colonne nullable dans une
-- contrainte d'unicite laisserait passer les doublons, `null` n'etant
-- jamais egal a `null`.
-- ---------------------------------------------------------------------
create table public.notifications (
  id              uuid primary key default gen_random_uuid(),
  organization_id uuid not null
    references public.organizations (id) on delete cascade,
  farm_id         uuid not null
    references public.farms (id) on delete cascade,
  user_id         uuid not null
    references auth.users (id) on delete cascade,

  kind            public.notification_kind not null,
  subject_id      uuid not null,

  -- Le jour que l'alerte decrit : la journee sans collecte, ou le jour ou
  -- la condition a ete constatee.
  occurred_on     date not null,

  title           text not null check (length(btrim(title)) between 1 and 120),
  body            text not null check (length(btrim(body)) between 1 and 500),

  created_at      timestamptz not null default now(),
  read_at         timestamptz,

  constraint notifications_once
    unique (user_id, kind, subject_id, occurred_on)
);

comment on table public.notifications is
  'Alertes destinees a une personne. Produites par refresh_notifications, '
  'jamais ecrites depuis le client.';

alter table public.notifications enable row level security;

-- La liste s'ouvre sur les non lues, les plus recentes d'abord.
create index notifications_inbox_idx
  on public.notifications (user_id, read_at, created_at desc);


-- ---------------------------------------------------------------------
-- Qui est concerne par quoi
--
-- L'AGENT NE VOIT PAS LES CREANCES. Il ne les saisit pas et ne les
-- recouvre pas : l'en prevenir serait lui donner une inquietude sans lui
-- donner de geste. Le gestionnaire, lui, n'est pas prevenu d'une collecte
-- manquante : ce n'est pas lui qui ramasse.
-- ---------------------------------------------------------------------
create or replace function app.notification_audience(
  p_kind public.notification_kind
)
returns public.org_role[]
language sql
immutable
set search_path = ''
as $fn$
  select case p_kind
    when 'inventory_low' then
      array['farm_manager', 'farm_operator', 'field_agent']::public.org_role[]
    when 'receivable_overdue' then
      array['farm_manager', 'farm_operator']::public.org_role[]
    when 'collection_missing' then
      array['farm_manager', 'field_agent']::public.org_role[]
  end;
$fn$;

comment on function app.notification_audience(public.notification_kind) is
  'Roles concernes par une alerte. Sert de defaut et de garde-fou.';


-- Le defaut d'un role : dans l'application pour ce qui le concerne, nulle
-- part ailleurs. Aucun canal d'envoi n'existe encore.
create or replace function app.notification_default(
  p_kind    public.notification_kind,
  p_channel public.notification_channel,
  p_role    public.org_role
)
returns boolean
language sql
immutable
set search_path = ''
as $fn$
  select p_channel = 'in_app'
     and p_role = any (app.notification_audience(p_kind));
$fn$;


-- Le reglage effectif : celui qui a ete choisi, sinon le defaut.
create or replace function app.notification_enabled(
  p_user    uuid,
  p_org     uuid,
  p_kind    public.notification_kind,
  p_channel public.notification_channel,
  p_role    public.org_role
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $fn$
  select coalesce(
    (select np.enabled
       from public.notification_preferences np
      where np.user_id = p_user
        and np.organization_id = p_org
        and np.kind = p_kind
        and np.channel = p_channel),
    app.notification_default(p_kind, p_channel, p_role)
  );
$fn$;


-- ---------------------------------------------------------------------
-- Politiques
--
-- UNE NOTIFICATION EST ADRESSEE A QUELQU'UN. `user_id = auth.uid()` est
-- la seule regle qui vaille : pas de lecture par organisation, pas de
-- lecture par le responsable. Un responsable lit les siennes, comme tout
-- le monde.
--
-- AUCUNE POLICY D'ECRITURE, ET C'EST VOULU. Ouvrir `update` laisserait un
-- membre reecrire le texte de son alerte ou en changer la date ; le
-- marquage « lu » passe par une fonction qui ne touche que `read_at`.
-- ---------------------------------------------------------------------
create policy notifications_select_own
  on public.notifications
  for select
  to authenticated
  using (user_id = (select auth.uid()));

create policy notification_preferences_select_own
  on public.notification_preferences
  for select
  to authenticated
  using (user_id = (select auth.uid()));

revoke insert, update, delete on public.notifications
  from authenticated;
revoke insert, update, delete on public.notification_preferences
  from authenticated;

grant select on public.notifications             to authenticated;
grant select on public.notification_preferences  to authenticated;


-- ---------------------------------------------------------------------
-- Production des alertes
--
-- N'ECRIT QUE POUR L'APPELANT. La fonction est `security definer` parce
-- qu'elle doit inserer dans une table sans policy d'ecriture, mais elle
-- lit `auth.uid()` en premier et ne s'en ecarte jamais : aucun parametre
-- ne designe un destinataire.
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

  select (now() at time zone o.timezone)::date, o.receivable_due_days
    into v_today, v_due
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
          and n.read_at is null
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
          and n.read_at is null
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
  -- UNE FERME SANS POULES NE PRODUIT PAS D'OEUFS. Sans ce filtre, une
  -- ferme vide reclamerait une collecte tous les jours.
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
      on p.farm_id = f.id and p.current_count > 0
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


-- ---------------------------------------------------------------------
-- Marquer comme lu
--
-- `null` MARQUE TOUT. C'est le geste courant : on ouvre la liste, on
-- regarde, on ferme. Passer la liste des identifiants un par un aurait
-- fait autant d'allers-retours que de lignes.
-- ---------------------------------------------------------------------
create or replace function public.mark_notifications_read(
  p_ids uuid[] default null
)
returns integer
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_user uuid := (select auth.uid());
  v_count integer;
begin
  if v_user is null then
    raise exception 'authentification requise'
      using errcode = '42501';
  end if;

  update public.notifications n
     set read_at = now()
   where n.user_id = v_user
     and n.read_at is null
     and (p_ids is null or n.id = any (p_ids));

  get diagnostics v_count = row_count;
  return v_count;
end;
$fn$;

comment on function public.mark_notifications_read(uuid[]) is
  'Marque lues les alertes de l''appelant. Sans argument, toutes.';


-- ---------------------------------------------------------------------
-- Reglages
--
-- LE COUPLE KIND / CHANNEL EST VERIFIE PAR LE TYPE, pas par une chaine
-- libre : une faute de frappe ne peut pas creer une preference qui ne
-- correspondra jamais a rien.
-- ---------------------------------------------------------------------
create or replace function public.set_notification_preference(
  p_kind    public.notification_kind,
  p_channel public.notification_channel,
  p_enabled boolean
)
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_user uuid := (select auth.uid());
  v_org  uuid;
  v_role public.org_role;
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
    raise exception 'aucune organisation active'
      using errcode = '42501';
  end if;

  -- UN ROLE NE S'ABONNE PAS A CE QUI NE LE REGARDE PAS. Sans ce garde,
  -- un agent pourrait activer les creances par un appel direct et lire,
  -- dans le titre de l'alerte, le nom d'un client et un montant.
  if not (v_role = any (app.notification_audience(p_kind))) then
    raise exception 'cette alerte ne concerne pas votre role'
      using errcode = '42501';
  end if;

  insert into public.notification_preferences
    (organization_id, user_id, kind, channel, enabled)
  values (v_org, v_user, p_kind, p_channel, p_enabled)
  on conflict (user_id, organization_id, kind, channel) do update
    set enabled = excluded.enabled,
        updated_at = now();
end;
$fn$;

comment on function public.set_notification_preference(
  public.notification_kind, public.notification_channel, boolean) is
  'Enregistre un reglage d''alerte pour l''appelant. Refuse une alerte '
  'etrangere a son role.';


-- Ce que l'ecran des reglages affiche : une ligne par couple, avec le
-- reglage effectif, defaut compris.
create or replace function public.my_notification_preferences()
returns table (
  kind      public.notification_kind,
  channel   public.notification_channel,
  enabled   boolean,
  concerned boolean
)
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_user uuid := (select auth.uid());
  v_org  uuid;
  v_role public.org_role;
begin
  if v_user is null then
    return;
  end if;

  select om.organization_id, om.role
    into v_org, v_role
  from public.organization_members om
  where om.user_id = v_user
    and om.status = 'active'
  order by om.created_at
  limit 1;

  if v_org is null then
    return;
  end if;

  return query
  select
    k::public.notification_kind,
    c::public.notification_channel,
    app.notification_enabled(v_user, v_org, k, c, v_role),
    v_role = any (app.notification_audience(k))
  from unnest(enum_range(null::public.notification_kind)) as k
  cross join unnest(enum_range(null::public.notification_channel)) as c;
end;
$fn$;

comment on function public.my_notification_preferences() is
  'Reglages effectifs de l''appelant, defauts compris, avec la mention '
  'des alertes qui concernent son role.';


revoke all on function public.refresh_notifications() from public, anon;
revoke all on function public.mark_notifications_read(uuid[]) from public, anon;
revoke all on function public.set_notification_preference(
  public.notification_kind, public.notification_channel, boolean)
  from public, anon;
revoke all on function public.my_notification_preferences() from public, anon;

grant execute on function public.refresh_notifications() to authenticated;
grant execute on function public.mark_notifications_read(uuid[])
  to authenticated;
grant execute on function public.set_notification_preference(
  public.notification_kind, public.notification_channel, boolean)
  to authenticated;
grant execute on function public.my_notification_preferences()
  to authenticated;
