-- =====================================================================
-- Alimentation du journal d'audit
--
-- `audit_log` existait depuis la fondation, avec jusqu'a un index dedie
-- aux interventions de la plateforme -- mais RIEN n'y ecrivait. Le
-- contrepoids que l'ADR-004 oppose au pouvoir de l'equipe support
-- n'existait donc pas :
--
--   > `support` signifie intervention dans le cadre des fonctions
--   > d'administration et de support prevues, jamais un acces illimite
--   > non audite.
--
-- Sans ecriture, chaque depannage etait un acces non audite.
--
-- PERIMETRE : les quatre tables d'ADMINISTRATION.
--
--   organizations         ouverture, renommage, suppression d'un client
--   organization_members  ajout, changement de role, suspension
--   farms                 ouverture et configuration d'une ferme
--   invitations           qui a invite qui, et qui a revoque
--
-- Ce sont exactement les tables sur lesquelles `platform_admin` a des
-- droits d'ecriture. Tracer celles-ci, c'est tracer tout depannage
-- possible.
--
-- Les tables d'EXPLOITATION -- collectes, depenses, ventes -- ne sont pas
-- auditees ici. Ce n'est pas un oubli : leur volume est d'un autre ordre
-- (une collecte par ferme et par jour, pendant des annees), et les
-- auditer ligne a ligne doublerait la base. C'est une decision distincte,
-- qui demandera sa propre ADR et probablement une retention limitee.
--
-- TODO(PRODUCTION): audit des tables d'exploitation, avec politique de
-- retention. Voir aussi le champ `context`, prevu pour porter le motif ou
-- le numero de ticket d'une intervention : un declencheur ne peut pas
-- l'inventer, il faudra que l'appelant le transmette.
-- =====================================================================

create or replace function app.record_audit()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_actor        uuid := (select auth.uid());
  v_actor_role   public.org_role;
  v_organization uuid;
  v_farm         uuid;
  v_entity       uuid;
  v_action       public.audit_action;
  v_before       jsonb;
  v_after        jsonb;
  v_headers      jsonb;
  v_ip           inet;
begin
  -- Passer par jsonb plutot que par `record` : les quatre tables n'ont pas
  -- les memes colonnes, et une seule fonction doit les servir toutes.
  v_before := case when tg_op in ('UPDATE', 'DELETE') then to_jsonb(old) end;
  v_after  := case when tg_op in ('INSERT', 'UPDATE') then to_jsonb(new) end;

  -- L'empreinte d'un jeton d'invitation n'a rien a faire dans un journal
  -- que les responsables peuvent lire. Elle ne permet pas de reconstituer
  -- le jeton, mais un journal n'est pas l'endroit ou stocker un second
  -- exemplaire d'un secret.
  v_before := v_before - 'token_hash';
  v_after  := v_after  - 'token_hash';

  v_entity := coalesce(
    (v_after ->> 'id')::uuid,
    (v_before ->> 'id')::uuid
  );

  if tg_table_name = 'organizations' then
    -- A la suppression, l'organisation n'existe plus : la cle etrangere de
    -- `audit_log` refuserait la ligne. L'identifiant reste dans
    -- `entity_id`, qui n'a pas de cle etrangere -- la trace survit donc a
    -- la disparition de son sujet, ce qui est precisement le but.
    v_organization := case when tg_op = 'DELETE' then null else v_entity end;
  else
    v_organization := coalesce(
      (v_after ->> 'organization_id')::uuid,
      (v_before ->> 'organization_id')::uuid
    );
  end if;

  if tg_table_name = 'farms' then
    v_farm := v_entity;
  else
    v_farm := coalesce(
      (v_after ->> 'farm_id')::uuid,
      (v_before ->> 'farm_id')::uuid
    );
  end if;

  v_action := (
    case tg_op
      when 'INSERT' then 'insert'
      when 'DELETE' then 'delete'
      else 'update'
    end
  )::public.audit_action;

  -- Un changement de role ou de statut se distingue d'une mise a jour
  -- ordinaire : ce sont les deux seules operations qui modifient ce qu'un
  -- compte peut faire, et ce sont celles qu'on recherche apres coup.
  if tg_op = 'UPDATE' and tg_table_name = 'organization_members' then
    if (v_before ->> 'role') is distinct from (v_after ->> 'role') then
      v_action := 'permission_change';
    elsif (v_before ->> 'status') is distinct from (v_after ->> 'status') then
      v_action := 'status_change';
    end if;
  end if;

  -- Role de l'acteur DANS l'organisation concernee. Nul pour l'equipe
  -- plateforme, qui n'y appartient pas : c'est `is_platform_actor` qui la
  -- designe.
  if v_actor is not null and v_organization is not null then
    select om.role into v_actor_role
    from public.organization_members om
    where om.user_id = v_actor
      and om.organization_id = v_organization;
  end if;

  -- L'appareil, quand PostgREST le transmet. Absent lors des migrations et
  -- des scripts serveur, ce qui est normal.
  v_headers := nullif(current_setting('request.headers', true), '')::jsonb;

  begin
    v_ip := nullif(
      btrim(split_part(coalesce(v_headers ->> 'x-forwarded-for', ''), ',', 1)),
      ''
    )::inet;
  exception when others then
    -- Un en-tete malforme ne doit jamais empecher une ecriture metier.
    v_ip := null;
  end;

  insert into public.audit_log (
    actor_user_id, actor_role, is_platform_actor,
    organization_id, farm_id,
    action, entity_type, entity_id,
    before_data, after_data,
    ip_address, user_agent
  ) values (
    v_actor,
    v_actor_role,
    app.is_platform_admin(),
    v_organization, v_farm,
    v_action, tg_table_name, v_entity,
    v_before, v_after,
    v_ip, v_headers ->> 'user-agent'
  );

  return null;
end;
$fn$;

comment on function app.record_audit() is
  'Ecrit une ligne de journal pour toute modification des tables '
  'd''administration. Marque `is_platform_actor` lorsque l''auteur est un '
  'membre de l''equipe Wousson : c''est la trace des depannages.';


-- ---------------------------------------------------------------------
-- Declencheurs
--
-- `after` : on journalise ce qui a REELLEMENT eu lieu. Un `before` qui
-- ecrirait avant qu'une contrainte ou un garde-fou ne refuse l'operation
-- laisserait une trace d'un evenement qui n'a jamais existe.
--
-- `for each row` : une ligne de journal par ligne touchee. Un depannage
-- qui suspend trois comptes doit laisser trois traces, pas une.
-- ---------------------------------------------------------------------
create trigger organizations_audit
  after insert or update or delete on public.organizations
  for each row execute function app.record_audit();

create trigger organization_members_audit
  after insert or update or delete on public.organization_members
  for each row execute function app.record_audit();

create trigger farms_audit
  after insert or update or delete on public.farms
  for each row execute function app.record_audit();

create trigger invitations_audit
  after insert or update or delete on public.invitations
  for each row execute function app.record_audit();
