-- =====================================================================
-- Console de l'equipe plateforme.
--
-- L'ADR-004 dit ce que l'administrateur plateforme NE doit pas voir : les
-- donnees operationnelles des fermes. Il ne disait rien de ce qu'il doit
-- POUVOIR FAIRE, et le socle ne lui en donnait pas les moyens : aucune
-- policy d'insertion sur `organizations`, et `farms_insert` reserve au
-- responsable. Il pouvait donc administrer des organisations existantes,
-- mais pas en creer.
--
-- Cette migration comble ce manque, sans elargir d'un pouce son acces aux
-- donnees metier. La frontiere reste la meme :
--
--   administration  organisations, fermes, membres, invitations, facturation
--   operationnel    collectes, cheptel, stocks, finances  -> toujours ferme
--
-- Creer une ferme est un acte de structure, pas un acte d'exploitation.
-- =====================================================================


-- =====================================================================
-- 1. Creation d'organisations et de fermes
-- =====================================================================

create policy organizations_insert on public.organizations
  for insert to authenticated
  with check (app.is_platform_admin());

comment on policy organizations_insert on public.organizations is
  'Seule l''equipe plateforme cree des organisations. Un client ne peut pas '
  's''en creer une.';

-- `farms_insert` existait pour le responsable seul. On la remplace plutot
-- que d'en ajouter une seconde : deux policies permissives sur la meme
-- commande se cumulent, ce qui rend l'ensemble plus difficile a relire.
drop policy if exists farms_insert on public.farms;

create policy farms_insert on public.farms
  for insert to authenticated
  with check (
    app.has_org_role(organization_id, array['farm_manager']::public.org_role[])
    or app.is_platform_admin()
  );

drop policy if exists farms_update on public.farms;

create policy farms_update on public.farms
  for update to authenticated
  using (
    (
      app.has_farm_access(id)
      and app.has_org_role(
        organization_id, array['farm_manager']::public.org_role[]
      )
    )
    or app.is_platform_admin()
  )
  with check (
    app.has_org_role(organization_id, array['farm_manager']::public.org_role[])
    or app.is_platform_admin()
  );


-- =====================================================================
-- 2. Invitation dans une organisation designee
--
-- `create_invitation` deduisait l'organisation de l'appelant. Un
-- administrateur plateforme n'en a aucune : il lui faut donc pouvoir la
-- designer.
--
-- Ce parametre n'est honore QUE pour l'equipe plateforme. Un client qui le
-- passerait verrait sa valeur ignoree au profit de sa propre organisation :
-- le champ n'est pas une faille, c'est une capacite reservee.
-- =====================================================================

create or replace function public.create_invitation(
  p_email text,
  p_role public.org_role,
  p_farm_id uuid default null,
  p_valid_for interval default interval '7 days',
  p_organization_id uuid default null
)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_user_id uuid := (select auth.uid());
  v_is_platform boolean;
  v_organization_id uuid;
  v_email text := lower(btrim(p_email));
  v_token text;
  v_invitation_id uuid;
begin
  if v_user_id is null then
    raise exception 'authentification requise' using errcode = '42501';
  end if;

  if position('@' in v_email) < 2 then
    raise exception 'adresse invalide' using errcode = '22023';
  end if;

  v_is_platform := app.is_platform_admin();

  if v_is_platform and p_organization_id is not null then
    -- L'equipe plateforme designe l'organisation cible.
    if not exists (
      select 1 from public.organizations o where o.id = p_organization_id
    ) then
      raise exception 'organisation inconnue' using errcode = '23503';
    end if;
    v_organization_id := p_organization_id;
  else
    -- Tout le monde d'autre invite dans SA propre organisation, quel que
    -- soit le parametre transmis.
    select om.organization_id into v_organization_id
    from public.organization_members om
    where om.user_id = v_user_id and om.status = 'active'
    limit 1;

    if v_organization_id is null then
      raise exception 'aucune organisation active' using errcode = '42501';
    end if;

    if not app.has_org_role(
         v_organization_id, array['farm_manager']::public.org_role[]
       ) then
      raise exception 'droit insuffisant pour inviter'
        using errcode = '42501';
    end if;
  end if;

  if p_farm_id is not null
     and not exists (
       select 1 from public.farms f
       where f.id = p_farm_id and f.organization_id = v_organization_id
     ) then
    raise exception 'ferme inconnue dans cette organisation'
      using errcode = '23503';
  end if;

  if exists (
    select 1 from public.organization_members om
    join public.profiles p on p.id = om.user_id
    where om.organization_id = v_organization_id and p.email = v_email
  ) then
    raise exception 'cette adresse est deja membre de l''organisation'
      using errcode = '23505';
  end if;

  v_token := encode(extensions.gen_random_bytes(32), 'hex');

  update public.invitations
  set status = 'revoked', updated_at = now()
  where organization_id = v_organization_id
    and email = v_email
    and status = 'pending';

  insert into public.invitations (
    organization_id, email, role, farm_id, token_hash, expires_at,
    created_by
  ) values (
    v_organization_id, v_email, p_role, p_farm_id,
    encode(extensions.digest(v_token, 'sha256'), 'hex'),
    now() + p_valid_for,
    v_user_id
  )
  returning id into v_invitation_id;

  return jsonb_build_object(
    'invitation_id', v_invitation_id,
    'organization_id', v_organization_id,
    'email', v_email,
    'role', p_role,
    'expires_at', now() + p_valid_for,
    'token', v_token
  );
end;
$fn$;

revoke all on function public.create_invitation(
  text, public.org_role, uuid, interval, uuid
) from public;
revoke all on function public.create_invitation(
  text, public.org_role, uuid, interval, uuid
) from anon;
grant execute on function public.create_invitation(
  text, public.org_role, uuid, interval, uuid
) to authenticated;

-- L'ancienne signature a quatre parametres disparait : la laisser en place
-- creerait deux fonctions au comportement different selon l'appel.
drop function if exists public.create_invitation(
  text, public.org_role, uuid, interval
);


-- =====================================================================
-- 3. Ouverture d'un client, en une seule operation
--
-- Creer une organisation, sa premiere ferme et inviter son responsable
-- sont trois ecritures qui n'ont de sens qu'ensemble. Une organisation
-- sans responsable est inexploitable, et personne ne pourrait y remedier
-- puisque seul un responsable peut inviter.
--
-- D'ou une fonction unique : soit tout existe, soit rien.
-- =====================================================================

create or replace function public.provision_organization(
  p_name text,
  p_manager_email text,
  p_farm_name text default null,
  p_slug text default null
)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_user_id uuid := (select auth.uid());
  v_organization_id uuid;
  v_farm_id uuid;
  v_slug text;
  v_invitation jsonb;
begin
  if not app.is_platform_admin() then
    raise exception 'reserve a l''equipe plateforme' using errcode = '42501';
  end if;

  if length(btrim(coalesce(p_name, ''))) = 0 then
    raise exception 'le nom de l''organisation est obligatoire'
      using errcode = '22023';
  end if;

  -- Identifiant lisible derive du nom, si l'appelant n'en fournit pas.
  v_slug := coalesce(
    nullif(btrim(lower(p_slug)), ''),
    regexp_replace(
      regexp_replace(lower(btrim(p_name)), '[^a-z0-9]+', '-', 'g'),
      '(^-+|-+$)', '', 'g'
    )
  );

  if exists (select 1 from public.organizations o where o.slug = v_slug) then
    v_slug := v_slug || '-' || substr(gen_random_uuid()::text, 1, 6);
  end if;

  insert into public.organizations (name, slug, created_by)
  values (btrim(p_name), v_slug, v_user_id)
  returning id into v_organization_id;

  if length(btrim(coalesce(p_farm_name, ''))) > 0 then
    insert into public.farms (organization_id, name, created_by)
    values (v_organization_id, btrim(p_farm_name), v_user_id)
    returning id into v_farm_id;
  end if;

  v_invitation := public.create_invitation(
    p_email => p_manager_email,
    p_role => 'farm_manager',
    p_farm_id => null,
    p_valid_for => interval '14 days',
    p_organization_id => v_organization_id
  );

  return jsonb_build_object(
    'organization_id', v_organization_id,
    'organization_name', btrim(p_name),
    'slug', v_slug,
    'farm_id', v_farm_id,
    'invitation', v_invitation
  );
end;
$fn$;

comment on function public.provision_organization(text, text, text, text) is
  'Ouvre un client : organisation, premiere ferme, invitation du '
  'responsable. Atomique, reservee a l''equipe plateforme.';

revoke all on function public.provision_organization(text, text, text, text)
  from public;
revoke all on function public.provision_organization(text, text, text, text)
  from anon;
grant execute on function public.provision_organization(text, text, text, text)
  to authenticated;


-- =====================================================================
-- 4. Vue d'ensemble de la plateforme
--
-- L'administrateur doit voir les organisations, leurs fermes et leurs
-- responsables. Ces informations sont deja lisibles pour lui table par
-- table ; les rassembler evite au client d'enchainer cinq requetes et de
-- recomposer lui-meme, ce qui est precisement ce qu'on a supprime pour le
-- contexte utilisateur.
--
-- Ne retourne AUCUNE donnee operationnelle : ni collecte, ni depense, ni
-- effectif. La frontiere de l'ADR-004 est respectee.
-- =====================================================================

create or replace function public.platform_organizations()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_result jsonb;
begin
  if not app.is_platform_admin() then
    raise exception 'reserve a l''equipe plateforme' using errcode = '42501';
  end if;

  select coalesce(jsonb_agg(entry order by entry ->> 'name'), '[]'::jsonb)
  into v_result
  from (
    select jsonb_build_object(
             'id', o.id,
             'name', o.name,
             'slug', o.slug,
             'created_at', o.created_at,
             'farms', (
               select coalesce(
                 jsonb_agg(
                   jsonb_build_object(
                     'id', f.id, 'name', f.name, 'is_active', f.is_active
                   ) order by f.name
                 ), '[]'::jsonb)
               from public.farms f
               where f.organization_id = o.id
             ),
             'members', (
               select coalesce(
                 jsonb_agg(
                   jsonb_build_object(
                     'user_id', m.user_id,
                     'email', pr.email,
                     'full_name', pr.full_name,
                     'role', m.role,
                     'status', m.status,
                     'joined_at', m.created_at
                   ) order by m.created_at
                 ), '[]'::jsonb)
               from public.organization_members m
               left join public.profiles pr on pr.id = m.user_id
               where m.organization_id = o.id
             ),
             'pending_invitations', (
               select count(*)
               from public.invitations i
               where i.organization_id = o.id
                 and i.status = 'pending'
                 and i.expires_at > now()
             )
           ) as entry
    from public.organizations o
  ) rows;

  return v_result;
end;
$fn$;

comment on function public.platform_organizations() is
  'Organisations avec leurs fermes et leurs membres, pour la console '
  'plateforme. Aucune donnee operationnelle.';

revoke all on function public.platform_organizations() from public;
revoke all on function public.platform_organizations() from anon;
grant execute on function public.platform_organizations() to authenticated;
