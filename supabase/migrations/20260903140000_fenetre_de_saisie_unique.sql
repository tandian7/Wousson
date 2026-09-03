-- =====================================================================
-- Une seule fenetre de saisie, et c'est le serveur qui la tient
--
-- TROIS FENETRES COEXISTAIENT, dont une seule etait reglable :
--   * collecte, mortalite, sortie d'aliment  -> `collection_backfill_days`
--   * depense, vente, encaissement, stock    -> 365 jours, en dur
--   * arrivage initial                       -> 730 jours, en dur
--
-- Rien ne justifiait l'ecart. Une ferme qui arrive avec deux ans de
-- cahier saisit son cheptel, sa production ET ses depenses : lui ouvrir
-- l'une en fermant les autres produit une comptabilite qui commence
-- douze mois apres le poulailler.
--
-- LE PLAFOND PASSE DE DEUX A DIX ANS. Deux ans suffisaient a une reprise
-- recente ; ils ne suffisent pas a une exploitation qui tient un cahier
-- depuis 2018 et veut le porter en entier.
--
-- ET LA REGLE DEVIENT SERVEUR. Elle etait « appliquee par l'interface,
-- bornee ici » : un appel direct a l'API posait une vente en 2016 sans
-- que rien ne l'arrete, et l'annee 2016 apparaissait pour toujours dans
-- le selecteur de periode. C'est la priorite 1 du projet.
-- =====================================================================


-- ---------------------------------------------------------------------
-- Le reglage cesse de ne parler que de la collecte
-- ---------------------------------------------------------------------
alter table public.organizations
  rename column collection_backfill_days to backfill_days;

alter table public.organizations
  drop constraint if exists organizations_collection_backfill_days_check;

alter table public.organizations
  add constraint organizations_backfill_days_range
    check (backfill_days between 7 and 3650);

comment on column public.organizations.backfill_days is
  'Nombre de jours dont une saisie peut remonter, aujourd''hui compris. '
  'Vaut pour toute ecriture datee : collecte, cheptel, stock, depense, '
  'vente, encaissement. Tenu par declencheur, pas seulement par l''ecran.';


-- ---------------------------------------------------------------------
-- La regle, en un seul endroit
--
-- `- 1` : la fenetre COMPTE aujourd'hui. Sept jours signifie « cette
-- journee et les six precedentes », pas huit dates ouvertes. Meme regle
-- que dans `backfillEarliestDay` cote Flutter, et c'est voulu : l'ecran
-- ne doit jamais proposer une date que le serveur refusera.
-- ---------------------------------------------------------------------
create or replace function app.assert_within_backfill_window(
  p_organization_id uuid,
  p_day             date
)
returns void
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_days     integer;
  v_earliest date;
begin
  select o.backfill_days into v_days
  from public.organizations o
  where o.id = p_organization_id;

  -- L'organisation n'existe pas : ce n'est pas a cette fonction de le
  -- dire. La cle etrangere s'en charge, avec un message plus juste.
  if v_days is null then
    return;
  end if;

  v_earliest := current_date - (v_days - 1);

  if p_day < v_earliest then
    raise exception
      'saisie hors fenetre : le % precede le %, plus ancienne date ouverte '
      'a cette organisation',
      to_char(p_day, 'DD/MM/YYYY'), to_char(v_earliest, 'DD/MM/YYYY')
      using errcode = '22023';
  end if;
end;
$fn$;

comment on function app.assert_within_backfill_window(uuid, date) is
  'Refuse une date anterieure a la fenetre de saisie de l''organisation. '
  'La fenetre compte aujourd''hui.';

revoke all on function app.assert_within_backfill_window(uuid, date)
  from public, anon, authenticated;


-- Un seul declencheur pour six tables : la colonne de date se passe en
-- argument. Ecrire six fonctions identiques a un nom de colonne pres,
-- c'est six endroits ou la regle peut diverger.
create or replace function app.enforce_backfill_window()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_day date := (to_jsonb(new) ->> tg_argv[0])::date;
begin
  -- UNE CORRECTION QUI NE TOUCHE PAS LA DATE RESTE POSSIBLE. Sans cela,
  -- un encaissement sur une vente ancienne deviendrait immodifiable le
  -- jour ou elle sort de la fenetre -- et c'est justement ce jour-la
  -- qu'on a besoin de la solder.
  if tg_op = 'UPDATE'
     and v_day is not distinct from (to_jsonb(old) ->> tg_argv[0])::date then
    return new;
  end if;

  perform app.assert_within_backfill_window(new.organization_id, v_day);
  return new;
end;
$fn$;

comment on function app.enforce_backfill_window() is
  'Declencheur generique : refuse une ecriture datee hors de la fenetre '
  'de saisie. La colonne de date est passee en argument.';

-- `proacl` nul vaut EXECUTE TO PUBLIC : une fonction de declencheur
-- sans revocation serait appelable directement.
revoke all on function app.enforce_backfill_window()
  from public, anon, authenticated;


create trigger egg_collections_backfill_window
  before insert or update on public.egg_collections
  for each row execute function app.enforce_backfill_window('collection_date');

create trigger livestock_events_backfill_window
  before insert or update on public.livestock_events
  for each row execute function app.enforce_backfill_window('occurred_on');

create trigger inventory_movements_backfill_window
  before insert or update on public.inventory_movements
  for each row execute function app.enforce_backfill_window('occurred_on');

create trigger expenses_backfill_window
  before insert or update on public.expenses
  for each row execute function app.enforce_backfill_window('incurred_on');

create trigger sales_backfill_window
  before insert or update on public.sales
  for each row execute function app.enforce_backfill_window('occurred_on');

create trigger payments_backfill_window
  before insert or update on public.payments
  for each row execute function app.enforce_backfill_window('paid_on');


-- ---------------------------------------------------------------------
-- Les deux fonctions qui portaient l'ancien nom
--
-- `set_operational_settings` change le nom d'un argument : PostgreSQL
-- refuse de le faire par `create or replace`. On la remplace.
-- ---------------------------------------------------------------------
drop function if exists public.set_operational_settings(integer, integer);

create or replace function public.set_operational_settings(
  p_backfill_days       integer default null,
  p_receivable_due_days integer default null
)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_user uuid := (select auth.uid());
  v_org  uuid;
  v_row  public.organizations%rowtype;
begin
  if v_user is null then
    raise exception 'authentification requise'
      using errcode = '42501';
  end if;

  select om.organization_id
    into v_org
  from public.organization_members om
  where om.user_id = v_user
    and om.status = 'active'
    and om.role = 'farm_manager'
  order by om.created_at
  limit 1;

  if v_org is null then
    raise exception 'reserve au responsable de l''organisation'
      using errcode = '42501';
  end if;

  update public.organizations o
     set backfill_days = coalesce(p_backfill_days, o.backfill_days),
         receivable_due_days = coalesce(
           p_receivable_due_days, o.receivable_due_days)
   where o.id = v_org
  returning * into v_row;

  return jsonb_build_object(
    'backfill_days', v_row.backfill_days,
    'receivable_due_days', v_row.receivable_due_days
  );
end;
$fn$;

comment on function public.set_operational_settings(integer, integer) is
  'Reglages d''exploitation de l''organisation de l''appelant. Reserve au '
  'responsable. Un argument omis laisse la valeur en place.';

revoke all on function public.set_operational_settings(integer, integer)
  from public, anon;
grant execute on function public.set_operational_settings(integer, integer)
  to authenticated;


create or replace function public.current_user_context()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_user_id uuid := (select auth.uid());
  v_membership record;
  v_org_name text;
  v_org_currency text;
  v_backfill_days integer;
  v_due_days integer;
  v_farm_ids uuid[] := array[]::uuid[];
begin
  if v_user_id is null then
    return jsonb_build_object('authenticated', false);
  end if;

  select om.organization_id, om.role, om.status, om.created_at
  into v_membership
  from public.organization_members om
  where om.user_id = v_user_id and om.status = 'active'
  order by om.created_at
  limit 1;

  if v_membership.organization_id is not null then
    select o.name, o.default_currency, o.backfill_days, o.receivable_due_days
    into v_org_name, v_org_currency, v_backfill_days, v_due_days
    from public.organizations o
    where o.id = v_membership.organization_id;

    v_farm_ids := app.current_user_farm_ids();
  end if;

  return jsonb_build_object(
    'authenticated', true,
    'user_id', v_user_id,
    'email', (select p.email from public.profiles p where p.id = v_user_id),
    'full_name', (select p.full_name from public.profiles p where p.id = v_user_id),
    'is_platform_admin', app.is_platform_admin(),
    'organization_id', v_membership.organization_id,
    'organization_name', v_org_name,
    'organization_currency', v_org_currency,
    'backfill_days', v_backfill_days,
    'receivable_due_days', v_due_days,
    'role', v_membership.role,
    'status', v_membership.status,
    'member_since', v_membership.created_at,
    'farm_ids', to_jsonb(coalesce(v_farm_ids, array[]::uuid[]))
  );
end;
$fn$;
