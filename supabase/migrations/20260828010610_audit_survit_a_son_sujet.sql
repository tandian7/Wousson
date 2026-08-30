-- =====================================================================
-- Un journal d'audit survit a la disparition de son sujet
--
-- `audit_log.organization_id` portait une cle etrangere vers
-- `organizations`. Consequence, decouverte en supprimant une organisation
-- de bout en bout :
--
--   1. `delete from organizations where id = X` retire la ligne ;
--   2. la cascade supprime ses fermes, ses membres, ses invitations ;
--   3. le declencheur d'audit s'execute sur chacune de ces suppressions et
--      tente d'ecrire `organization_id = X` ;
--   4. X n'existe plus. La cle etrangere refuse, et la suppression entiere
--      echoue.
--
-- Le contournement aurait ete d'annuler `organization_id` sur toute
-- suppression. Il coute la reponse a « qu'a-t-on fait chez ce client ? »
-- pour precisement les operations qu'on cherche le plus souvent apres coup.
--
-- LA CAUSE EST AILLEURS. Un journal qui ne peut pas parler de ce qui a
-- disparu ne remplit pas son office : la trace doit durer PLUS longtemps
-- que la ligne qu'elle decrit. C'est deja le cas de `farm_id`, qui n'a
-- jamais eu de cle etrangere, et de `entity_id`.
--
-- On retire donc la contrainte. La colonne garde l'identifiant, index
-- compris ; elle cesse seulement d'exiger que son sujet existe encore.
-- =====================================================================

alter table public.audit_log
  drop constraint if exists audit_log_organization_id_fkey;

comment on column public.audit_log.organization_id is
  'Organisation concernee. SANS cle etrangere, deliberement : la trace '
  'd''une suppression doit survivre a ce qu''elle decrit.';


-- Le declencheur peut desormais nommer l'organisation meme quand elle
-- disparait. Le cas special qui l'annulait n'a plus lieu d'etre, et il
-- creait un angle mort : la suppression d'une organisation etait la seule
-- operation que le journal ne rattachait a personne.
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
  v_before := case when tg_op in ('UPDATE', 'DELETE') then to_jsonb(old) end;
  v_after  := case when tg_op in ('INSERT', 'UPDATE') then to_jsonb(new) end;

  -- L'empreinte d'un jeton d'invitation n'a rien a faire dans un journal
  -- que les responsables peuvent lire.
  v_before := v_before - 'token_hash';
  v_after  := v_after  - 'token_hash';

  v_entity := coalesce(
    (v_after ->> 'id')::uuid,
    (v_before ->> 'id')::uuid
  );

  if tg_table_name = 'organizations' then
    v_organization := v_entity;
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

  v_headers := nullif(current_setting('request.headers', true), '')::jsonb;

  begin
    v_ip := nullif(
      btrim(split_part(coalesce(v_headers ->> 'x-forwarded-for', ''), ',', 1)),
      ''
    )::inet;
  exception when others then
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
