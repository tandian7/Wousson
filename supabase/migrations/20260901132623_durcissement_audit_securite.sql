-- =====================================================================
-- Durcissement issu de l'audit de securite du 1er septembre 2026
--
-- Quatre constats, une seule migration parce qu'ils partagent la meme
-- nature : des droits trop larges, ou un controle place trop tard.
--
--   M-4    `notifications` et `notification_preferences` sans FORCE RLS
--   ATK-2  fonctions `app.*` executables par PUBLIC
--   L-1    `remove_member` divulgue l'existence d'un identifiant
--   Chaine une invitation rattache un compte plateforme a un client
-- =====================================================================


-- ---------------------------------------------------------------------
-- M-4 : les deux dernieres tables sans FORCE
--
-- Toutes les autres tables du schema forcent RLS. Sans `force`, le
-- PROPRIETAIRE de la table contourne les politiques -- et une fonction
-- `security definer` s'execute precisement avec ses droits. Ces deux
-- tables portent des donnees nominatives : ce qu'une personne a demande a
-- recevoir, et ce qu'on lui a signale.
--
-- `refresh_notifications` continue de fonctionner : elle filtre elle-meme
-- sur `auth.uid()` et n'a jamais compte sur l'absence de FORCE.
-- ---------------------------------------------------------------------
alter table public.notifications             force row level security;
alter table public.notification_preferences  force row level security;


-- ---------------------------------------------------------------------
-- ATK-2 : moindre privilege sur le schema `app`
--
-- `proacl` etait nul sur la plupart de ces fonctions, ce qui signifie
-- `EXECUTE TO PUBLIC` par defaut -- l'inverse de ce que l'absence de
-- `grant` explicite laisse croire. Deux d'entre elles acceptent
-- l'identifiant d'AUTRUI et repondent :
--
--   app.notification_enabled(user, org, ...)      preference d'un autre
--   app.organization_has_active_subscription(org) abonnement d'un client
--
-- Le risque reste theorique tant que PostgREST n'expose pas `app` --
-- verifie, il ne rend que `public` et `graphql_public`. Mais le droit ne
-- doit pas dependre d'un reglage de passerelle.
--
-- ON NE PEUT PAS REVOQUER EN BLOC, et la raison merite d'etre notee :
-- une expression de policy s'evalue avec les droits de L'APPELANT. Cinq de
-- ces fonctions sont citees dans les 49 policies -- les revoquer toutes
-- casse RLS pour tout le monde, ce qu'une premiere tentative a montre
-- immediatement (`permission denied for function is_org_member`).
--
-- On garde donc exactement celles-la, et rien d'autre. Aucune ne
-- repond sur un tiers : elles portent sur l'APPELANT (`auth.uid()`) ou
-- sur une serie de dates.
--
-- Tout le reste part, y compris les deux fonctions relevees par l'audit,
-- qui acceptent l'identifiant d'autrui. Elles restent appelees par des
-- fonctions `security definer`, lesquelles s'executent avec les droits du
-- proprietaire et ne passent pas par ces ACL.
do $bloc$
declare
  f record;
  -- Liste etablie par analyse, non par essais : toute fonction `app.*`
  -- citee dans une policy, dans le corps d'une fonction `public`
  -- SECURITY INVOKER, ou dans une vue `security_invoker` s'evalue avec
  -- les droits de l'appelant et lui reste donc necessaire.
  --
  -- `period_series` est la sixieme, et elle n'est dans aucune policy :
  -- les six agregats de periode l'appellent, et ils sont invoker. Une
  -- premiere version l'avait oubliee -- `permission denied for function
  -- period_series` a l'execution de `production_by_period`.
  gardees text[] := array[
    'has_farm_access',
    'has_org_role',
    'is_org_member',
    'is_platform_admin',
    'period_series',
    'shares_organization_with'
  ];
begin
  for f in
    select p.oid::regprocedure::text as sig, p.proname
    from pg_proc p
    join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'app'
      and not (p.proname = any (gardees))
  loop
    execute format(
      'revoke all on function %s from public, anon, authenticated', f.sig);
  end loop;

  -- Les cinq restantes : droit explicite plutot qu'implicite. Un
  -- `proacl` nul signifie EXECUTE TO PUBLIC -- exactement l'inverse de ce
  -- que l'absence de `grant` laisse croire, et c'est ce malentendu qui a
  -- produit ce constat.
  foreach f.proname in array gardees loop
    execute format(
      'revoke all on function app.%I from public, anon', f.proname);
    execute format(
      'grant execute on function app.%I to authenticated', f.proname);
  end loop;
end;
$bloc$;

-- L'USAGE DU SCHEMA RESTE, il le faut : sans lui, les cinq fonctions
-- ci-dessus deviennent inappelables et RLS s'effondre. `anon`, lui, ne
-- l'a jamais eu et ne l'aura pas.
revoke usage on schema app from public, anon;

comment on schema app is
  'Fonctions internes : policies, declencheurs, garde-fous. Seules les cinq fonctions citees dans les policies sont executables par authenticated, et elles ne repondent que sur l appelant. Le reste n est atteignable que depuis une fonction security definer.';


-- ---------------------------------------------------------------------
-- L-1 : l'autorisation avant la recherche
--
-- `remove_member` cherchait le membre AVANT de verifier l'appelant. Un
-- appelant non autorise distinguait donc un identifiant existant
-- (« reserve au responsable ») d'un identifiant inconnu (« membre
-- introuvable ») : un oracle d'enumeration.
--
-- L'ordre s'inverse. Un appelant qui n'est responsable d'aucune
-- organisation active recoit desormais le meme refus, quel que soit
-- l'identifiant passe.
--
-- LES GARDES METIER SONT CONSERVES, tous : on ne se retire pas soi-meme,
-- on ne retire pas le dernier responsable actif, et la trace d'audit
-- precede la suppression.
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
  v_actor_org uuid;
  v_member public.organization_members%rowtype;
  v_managers integer;
  v_name text;
begin
  if v_actor is null then
    raise exception 'authentification requise' using errcode = '42501';
  end if;

  -- L'ORGANISATION DE L'APPELANT D'ABORD. C'est elle qui borne tout ce
  -- qui suit : sans elle, rien n'est cherche, donc rien n'est revele.
  select om.organization_id
    into v_actor_org
  from public.organization_members om
  where om.user_id = v_actor
    and om.status = 'active'
    and om.role = 'farm_manager'
  order by om.created_at
  limit 1;

  if v_actor_org is null then
    raise exception 'reserve au responsable de l''organisation'
      using errcode = '42501';
  end if;

  -- La recherche est BORNEE a cette organisation. Un identifiant d'un
  -- autre client rend « membre introuvable » exactement comme un
  -- identifiant qui n'existe nulle part : les deux cas sont
  -- indistinguables de l'exterieur.
  select * into v_member
  from public.organization_members
  where user_id = p_user_id
    and organization_id = v_actor_org;

  if not found then
    raise exception 'membre introuvable' using errcode = '22023';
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

  -- LA TRACE PRECEDE LA SUPPRESSION. Ecrite apres, elle porterait sur des
  -- lignes qui n'existent plus, et « qui a retire Mamadou » n'aurait plus
  -- de reponse.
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
   where user_id = p_user_id and organization_id = v_member.organization_id;

  delete from public.organization_members
   where user_id = p_user_id and organization_id = v_member.organization_id;

  return jsonb_build_object(
    'user_id', p_user_id,
    'organization_id', v_member.organization_id
  );
end;
$fn$;

comment on function public.remove_member(uuid) is
  'Retire un membre de l organisation de l appelant. L autorisation precede la recherche : un appelant non autorise ne peut pas distinguer un identifiant existant d un identifiant inconnu.';

revoke all on function public.remove_member(uuid) from public, anon;
grant execute on function public.remove_member(uuid) to authenticated;


-- ---------------------------------------------------------------------
-- Chaine d'attaque : une invitation ne rattache pas un compte plateforme
--
-- L'AUDIT A REPRODUIT CECI. Un responsable, de n'importe quelle
-- organisation, cree une invitation visant l'adresse d'un administrateur
-- plateforme ; celui-ci clique le lien en etant connecte ; son contexte
-- devient :
--
--   is_platform_admin=true  organization_id=<attaquant>  role=field_agent
--
-- L'attaquant ne gagne aucun droit -- verifie -- mais il impose une
-- appartenance, rend le profil de sa victime lisible, et deplace le
-- contexte d'un compte privilegie vers sa propre organisation.
--
-- DEUX GARDES, A DEUX ENDROITS DIFFERENTS, et c'est voulu :
--
--   * a la CREATION, pour que l'invitation n'existe jamais et qu'aucun
--     courriel ne parte vers la victime ;
--   * a l'ACCEPTATION, parce qu'une invitation creee avant cette
--     migration pourrait encore trainer avec un jeton valide.
--
-- L'ADR-004 en est la raison de fond : l'administrateur Wousson
-- n'appartient a aucune organisation. Ce n'est pas une preference, c'est
-- la frontiere qui separe les deux mondes du produit.
-- ---------------------------------------------------------------------
create or replace function app.guard_invitation_not_platform_admin()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  if exists (
    select 1
    from app.platform_admins pa
    join auth.users u on u.id = pa.user_id
    where lower(btrim(u.email)) = new.email
  ) then
    -- MESSAGE VOLONTAIREMENT NEUTRE. Dire « c'est un administrateur
    -- plateforme » donnerait un oracle : il suffirait d'inviter une
    -- adresse pour savoir si elle en est un.
    raise exception 'cette adresse ne peut pas etre invitee'
      using errcode = '42501';
  end if;

  return new;
end;
$fn$;

comment on function app.guard_invitation_not_platform_admin() is
  'Interdit d inviter un compte de l equipe plateforme dans une organisation cliente. ADR-004 : il n appartient a aucune organisation.';

create trigger invitations_not_platform_admin
  before insert or update of email on public.invitations
  for each row execute function app.guard_invitation_not_platform_admin();


-- Second garde : a l'acceptation, pour les jetons deja emis.
create or replace function app.guard_membership_not_platform_admin()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  if exists (select 1 from app.platform_admins pa where pa.user_id = new.user_id) then
    raise exception
      'un compte de l''equipe Wousson n''appartient a aucune organisation'
      using errcode = '42501';
  end if;

  return new;
end;
$fn$;

comment on function app.guard_membership_not_platform_admin() is
  'Empeche qu un compte plateforme devienne membre d une organisation cliente, par quelque chemin que ce soit.';

create trigger organization_members_not_platform_admin
  before insert or update of user_id on public.organization_members
  for each row execute function app.guard_membership_not_platform_admin();


-- CES DEUX FONCTIONS SONT NEES APRES LE BLOC DE REVOCATION plus haut :
-- elles heritent donc de l'ACL par defaut, `EXECUTE TO PUBLIC`. Un
-- declencheur s'execute par le moteur, jamais par un appel client : rien
-- n'a besoin de ce droit.
revoke all on function app.guard_invitation_not_platform_admin()
  from public, anon, authenticated;
revoke all on function app.guard_membership_not_platform_admin()
  from public, anon, authenticated;
