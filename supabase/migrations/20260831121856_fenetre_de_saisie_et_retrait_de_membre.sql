-- =====================================================================
-- Trois changements, tous pour le responsable :
--
--   1. la fenetre de saisie retroactive devient un reglage d'organisation ;
--   2. il peut retirer un membre de son organisation ;
--   3. il peut purger les invitations revoquees ou expirees.
-- =====================================================================


-- ---------------------------------------------------------------------
-- 1. Jusqu'ou la collecte peut remonter
--
-- ECRIT EN DUR DANS L'APPLICATION JUSQU'ICI : sept jours, puis quatre-
-- vingt-douze. Ce n'est pas une constante de produit mais une decision
-- d'exploitation. Une ferme qui arrive avec un an de cahier n'a pas le
-- meme besoin qu'une ferme en regime de croisiere, ou la fenetre large
-- devient une invitation a saisir de memoire.
--
-- BORNEE DES DEUX COTES. En dessous d'une semaine, un oubli du lundi ne
-- se rattrape plus le lundi suivant. Au-dela de deux ans, la date se
-- choisit dans un calendrier qu'on fait defiler vingt-quatre fois.
-- ---------------------------------------------------------------------
alter table public.organizations
  add column if not exists collection_backfill_days integer not null
    default 92
    check (collection_backfill_days between 7 and 730);

comment on column public.organizations.collection_backfill_days is
  'Nombre de jours dont la saisie d''une collecte peut remonter. Applique par l''interface, borne ici.';


-- Le contexte le porte : l'application le lit au demarrage, comme la
-- devise, plutot que d'interroger `organizations` a chaque ouverture de
-- la feuille de collecte.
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
    select o.name, o.default_currency, o.collection_backfill_days
    into v_org_name, v_org_currency, v_backfill_days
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
    'collection_backfill_days', v_backfill_days,
    'role', v_membership.role,
    'status', v_membership.status,
    'member_since', v_membership.created_at,
    'farm_ids', to_jsonb(coalesce(v_farm_ids, array[]::uuid[]))
  );
end;
$fn$;


-- ---------------------------------------------------------------------
-- 2. Retirer un membre
--
-- CE N'EST PAS SUPPRIMER UNE PERSONNE. Seule l'APPARTENANCE part :
-- `profiles` reste, donc « collecte saisie par Mamadou » demeure lisible
-- apres son depart. C'est exactement ce que `docs/roles-access.md` exige,
-- et c'est ce qui rend ce retrait acceptable la ou une suppression de
-- compte ne le serait pas.
--
-- A DISTINGUER DE LA DESACTIVATION. Desactiver garde le membre dans la
-- liste, marque comme tel : c'est le geste courant, et il se defait.
-- Retirer le fait disparaitre de l'organisation ; il faudra une nouvelle
-- invitation pour revenir.
--
-- DEUX REFUS, ET ILS COMPTENT :
--   * on ne se retire pas soi-meme -- un responsable seul se fermerait
--     la porte de son propre client ;
--   * on ne retire pas le dernier responsable actif -- l'organisation
--     n'aurait plus personne pour inviter, et c'est irreparable de
--     l'interieur.
-- ---------------------------------------------------------------------
create or replace function public.remove_member(p_user_id uuid)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_actor uuid := (select auth.uid());
  v_member public.organization_members%rowtype;
  v_managers integer;
  v_name text;
begin
  select * into v_member
  from public.organization_members
  where user_id = p_user_id;

  if not found then
    raise exception 'membre introuvable' using errcode = '22023';
  end if;

  -- L'appelant doit etre responsable DE CETTE organisation. Le controle
  -- est ici parce que la fonction contourne RLS : sans lui, elle
  -- retirerait un membre de n'importe quel client.
  if not app.has_org_role(
    v_member.organization_id,
    array['farm_manager']::public.org_role[]
  ) then
    raise exception 'reserve au responsable de l''organisation'
      using errcode = '42501';
  end if;

  if p_user_id = v_actor then
    raise exception 'vous ne pouvez pas vous retirer vous-meme'
      using errcode = '22023';
  end if;

  if v_member.role = 'farm_manager' and v_member.status = 'active' then
    select count(*) into v_managers
    from public.organization_members
    where organization_id = v_member.organization_id
      and role = 'farm_manager'
      and status = 'active';

    if v_managers <= 1 then
      raise exception
        'dernier responsable actif : nommez-en un autre avant de le retirer'
        using errcode = '22023';
    end if;
  end if;

  select full_name into v_name from public.profiles where id = p_user_id;

  -- LA TRACE D'ABORD, tant que l'appartenance existe encore.
  insert into public.audit_log (
    actor_user_id, organization_id, action, entity_type, entity_id,
    before_data
  )
  values (
    v_actor, v_member.organization_id, 'delete', 'organization_member',
    p_user_id,
    to_jsonb(v_member) || jsonb_build_object('full_name', v_name)
  );

  delete from public.farm_members
  where user_id = p_user_id
    and organization_id = v_member.organization_id;

  delete from public.organization_members
  where user_id = p_user_id
    and organization_id = v_member.organization_id;

  return jsonb_build_object(
    'user_id', p_user_id,
    'full_name', v_name,
    'organization_id', v_member.organization_id
  );
end;
$fn$;

comment on function public.remove_member(uuid) is
  'Retire un membre de son organisation. Le profil et ses saisies restent. Responsable uniquement.';

revoke all on function public.remove_member(uuid) from public;
grant execute on function public.remove_member(uuid) to authenticated;


-- ---------------------------------------------------------------------
-- 3. Purger les invitations revoquees ou expirees
--
-- ELLES N'ONT PLUS D'EFFET, elles encombrent. Une invitation revoquee ne
-- peut plus etre acceptee : la garder n'apporte rien a personne, et la
-- liste des utilisateurs finit par contenir plus de tentatives mortes que
-- de membres.
--
-- LES ACCEPTEES NE PARTENT PAS. Elles disent comment un membre est
-- entre ; c'est la meme exigence de tracabilite que partout ailleurs.
-- ---------------------------------------------------------------------
create or replace function public.purge_closed_invitations()
returns integer
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_org uuid;
  v_deleted integer;
begin
  select organization_id into v_org
  from public.organization_members
  where user_id = (select auth.uid())
    and role = 'farm_manager'
    and status = 'active'
  limit 1;

  if v_org is null then
    raise exception 'reserve au responsable de l''organisation'
      using errcode = '42501';
  end if;

  with removed as (
    delete from public.invitations
    where organization_id = v_org
      and status in ('revoked', 'expired')
    returning 1
  )
  select count(*) into v_deleted from removed;

  return v_deleted;
end;
$fn$;

comment on function public.purge_closed_invitations() is
  'Supprime les invitations revoquees ou expirees de son organisation. Les acceptees restent. Responsable uniquement.';

revoke all on function public.purge_closed_invitations() from public;
grant execute on function public.purge_closed_invitations() to authenticated;
