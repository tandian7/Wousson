-- =====================================================================
-- Garde-fous sur les changements d'appartenance
--
-- La policy `organization_members_update` autorise un farm_manager a
-- modifier n'importe quel membre de son organisation. C'est le bon
-- perimetre, mais il manque deux invariants que RLS ne peut pas exprimer,
-- parce qu'ils portent sur la TRANSITION et non sur la ligne :
--
--   1. Nul ne reduit son propre acces. Sans cette regle, un responsable
--      peut se suspendre ou se retrograder lui-meme, par erreur ou par
--      manipulation, et perdre l'acces qu'il etait seul a detenir.
--
--   2. Une organisation garde toujours un responsable actif. Sans cette
--      regle, le dernier farm_manager peut etre suspendu par un autre
--      responsable partant : plus personne ne peut alors inviter, gerer
--      les comptes, ni rattacher une ferme. L'organisation devient un
--      cul-de-sac, exactement ce que `provision_organization` evite a la
--      creation. La reparation exigerait une intervention manuelle en
--      base, donc une entorse a la tracabilite par migration.
--
-- Ces deux regles sont des invariants d'INTEGRITE, au sens de l'ordre de
-- priorite de CLAUDE.md. Elles ne remplacent pas RLS : elles s'ajoutent a
-- lui. RLS dit qui peut ecrire ; ces triggers disent ce qui reste vrai
-- apres l'ecriture.
--
-- Elles s'appliquent a tous les chemins d'ecriture, y compris aux
-- fonctions `security definer` : un garde-fou qu'on peut contourner en
-- passant par une fonction n'en est pas un.
-- =====================================================================


-- ---------------------------------------------------------------------
-- 1. Nul ne reduit son propre acces
--
-- La regle porte sur le SENS du changement, pas sur le chemin emprunte.
-- C'est ce qui la rend robuste : elle n'a besoin d'aucune liste
-- d'exceptions, donc rien a tenir a jour quand un nouveau chemin
-- d'ecriture apparait.
--
-- Concretement, `accept_invitation` fait un `on conflict do update set
-- status = 'active'` sur la ligne de l'appelant lui-meme. Cette branche
-- n'est atteignable que si une appartenance apparait entre l'emission de
-- l'invitation et son acceptation, `create_invitation` refusant deja
-- toute adresse deja membre. Elle reste neanmoins legitime, et le
-- garde-fou la laisse passer sans cas particulier : une reactivation est
-- un elargissement d'acces, jamais une reduction.
--
-- La reactivation ordinaire d'un membre suspendu ne passe pas par la :
-- elle se fait depuis l'ecran Utilisateurs, par un autre responsable.
--
-- Un changement de role sur sa propre ligne est refuse dans les deux
-- sens : s'auto-promouvoir serait une elevation de privilege, et
-- s'auto-retrograder recree le cul-de-sac. Une passation se fait donc a
-- deux : le responsable promeut son successeur, le successeur le
-- retrograde.
-- ---------------------------------------------------------------------
create or replace function app.guard_member_self_demotion()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_actor uuid := (select auth.uid());
begin
  -- Aucun acteur identifie : migration, tache de maintenance ou outil
  -- serveur. Ces chemins sont deja traçables par ailleurs.
  if v_actor is null or new.user_id <> v_actor then
    return new;
  end if;

  if new.role is distinct from old.role then
    raise exception
      'vous ne pouvez pas modifier votre propre role'
      using errcode = '42501',
            hint = 'un autre responsable de l''organisation doit le faire';
  end if;

  if old.status = 'active' and new.status <> 'active' then
    raise exception
      'vous ne pouvez pas retirer votre propre acces'
      using errcode = '42501',
            hint = 'un autre responsable de l''organisation doit le faire';
  end if;

  return new;
end;
$fn$;

comment on function app.guard_member_self_demotion() is
  'Interdit a un membre de reduire son propre acces. La regle porte sur le '
  'sens du changement, ce qui laisse passer les reactivations par invitation.';

create trigger organization_members_guard_self_demotion
  before update on public.organization_members
  for each row execute function app.guard_member_self_demotion();


-- ---------------------------------------------------------------------
-- 2. Une organisation garde un responsable actif
--
-- Verifie APRES l'ecriture : c'est l'etat resultant qui doit etre valide,
-- pas l'intention. Le declenchement est conditionne en amont par un
-- `when`, pour que le cas courant (une mise a jour qui ne touche ni le
-- role ni le statut) ne paie aucun cout.
--
-- La lecture passe par `security definer` afin de compter les membres
-- reels et non ceux que l'appelant a le droit de voir : un compte filtre
-- par RLS pourrait tomber a zero a tort et bloquer une operation
-- legitime.
-- ---------------------------------------------------------------------
create or replace function app.guard_last_active_manager()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  if not exists (
    select 1
    from public.organization_members om
    where om.organization_id = new.organization_id
      and om.role = 'farm_manager'
      and om.status = 'active'
  ) then
    raise exception
      'cette organisation doit conserver au moins un responsable actif'
      using errcode = '23514',
            hint = 'promouvoir un autre membre responsable avant de retirer celui-ci';
  end if;

  return null;
end;
$fn$;

comment on function app.guard_last_active_manager() is
  'Empeche une organisation de se retrouver sans responsable actif, etat '
  'depuis lequel plus aucune administration n''est possible.';

create trigger organization_members_guard_last_manager
  after update on public.organization_members
  for each row
  when (
    old.role = 'farm_manager'
    and old.status = 'active'
    and not (new.role = 'farm_manager' and new.status = 'active')
  )
  execute function app.guard_last_active_manager();
