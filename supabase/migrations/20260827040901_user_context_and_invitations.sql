-- =====================================================================
-- Contexte utilisateur resolu par le serveur, et cycle de vie des
-- invitations.
--
-- Deux problemes traites :
--
--   1. Le client recomposait lui-meme son contexte a partir de plusieurs
--      requetes. Rien ne garantissait que ce qu'il en deduisait
--      correspondait a ce que RLS lui accorde vraiment.
--
--   2. Une invitation ne pouvait pas etre acceptee : l'invite n'est pas
--      encore membre, donc aucune policy ne le laisse agir.
--
-- Les fonctions ajoutees sont `security definer` par necessite, jamais
-- par confort. Chacune revalide les droits de l'appelant avec les MEMES
-- fonctions que les politiques RLS, ce qui rend impossible qu'elles
-- accordent plus que RLS.
-- =====================================================================


-- =====================================================================
-- 1. L'email dans le profil
--
-- La page Utilisateurs doit afficher l'adresse de chaque membre. Or
-- `auth.users` n'est pas expose a l'API, et ne doit pas l'etre.
--
-- L'email est donc recopie dans `profiles`, ou il est soumis a la
-- politique existante : visible des personnes qui partagent une
-- organisation avec vous, de personne d'autre. Pour une equipe de ferme,
-- connaitre l'adresse de ses collegues est normal ; les adresses des
-- invites en attente, elles, restent reservees au responsable via
-- `invitations`.
-- =====================================================================

alter table public.profiles
  add column if not exists email text;

comment on column public.profiles.email is
  'Recopie depuis auth.users, qui n''est pas expose a l''API. Visible des '
  'membres de la meme organisation uniquement.';

-- Reprise des comptes existants.
update public.profiles p
set email = u.email
from auth.users u
where u.id = p.id and p.email is distinct from u.email;


-- La creation de profil recopie desormais l'email.
create or replace function app.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  insert into public.profiles (id, email, full_name, phone)
  values (
    new.id,
    new.email,
    nullif(btrim(coalesce(new.raw_user_meta_data ->> 'full_name', '')), ''),
    nullif(btrim(coalesce(new.raw_user_meta_data ->> 'phone', '')), '')
  )
  on conflict (id) do update set email = excluded.email;
  return new;
end;
$fn$;

-- Un changement d'adresse doit suivre, sinon la page Utilisateurs
-- afficherait une adresse perimee.
create or replace function app.sync_profile_email()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  if new.email is distinct from old.email then
    update public.profiles set email = new.email where id = new.id;
  end if;
  return new;
end;
$fn$;

comment on function app.sync_profile_email() is
  'Maintient profiles.email aligne sur auth.users.email.';

drop trigger if exists on_auth_user_email_changed on auth.users;
create trigger on_auth_user_email_changed
  after update of email on auth.users
  for each row execute function app.sync_profile_email();


-- =====================================================================
-- 2. Contexte utilisateur, resolu par le serveur
--
-- Point d'entree unique de la chaine :
--
--   utilisateur authentifie -> profil -> role plateforme -> appartenance
--   -> organisation -> fermes -> permissions
--
-- Le client ne deduit plus rien : il lit ce que le serveur lui repond.
-- Declarer `organizationId` ou `role` cote client ne change donc rien a
-- ce qu'il obtient, puisque RLS ne consulte jamais ces valeurs.
--
-- Le contexte est calcule avec les memes fonctions que les politiques :
-- `app.current_user_farm_ids()` et la lecture de `organization_members`
-- filtree sur `status = 'active'`. Une divergence entre ce que l'interface
-- affiche et ce que RLS autorise est donc structurellement impossible.
-- =====================================================================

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
  -- Champs de l'organisation en variables scalaires plutot qu'en `record` :
  -- un `record` non assigne leve des qu'on lit un de ses champs, ce qui
  -- est precisement le cas d'un utilisateur sans organisation.
  v_org_name text;
  v_org_currency text;
  v_farm_ids uuid[] := array[]::uuid[];
begin
  if v_user_id is null then
    return jsonb_build_object('authenticated', false);
  end if;

  -- Une seule organisation par utilisateur dans le modele actuel. On ne
  -- retient qu'une appartenance ACTIVE : un membre invite, suspendu ou
  -- desactive doit obtenir le meme contexte qu'un utilisateur sans
  -- organisation, c'est-a-dire aucun acces.
  select om.organization_id, om.role, om.status, om.created_at
  into v_membership
  from public.organization_members om
  where om.user_id = v_user_id and om.status = 'active'
  order by om.created_at
  limit 1;

  if v_membership.organization_id is not null then
    select o.name, o.default_currency
    into v_org_name, v_org_currency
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
    'role', v_membership.role,
    'status', v_membership.status,
    'member_since', v_membership.created_at,
    'farm_ids', to_jsonb(coalesce(v_farm_ids, array[]::uuid[]))
  );
end;
$fn$;

comment on function public.current_user_context() is
  'Contexte complet de l''appelant : identite, role plateforme, '
  'appartenance active, organisation, fermes accessibles. Ne revele rien '
  'sur les autres utilisateurs et n''accorde aucun acces.';

revoke all on function public.current_user_context() from public;
revoke all on function public.current_user_context() from anon;
grant execute on function public.current_user_context() to authenticated;


-- =====================================================================
-- 3. Creation d'une invitation
--
-- Le jeton est genere par le SERVEUR et n'est retourne qu'une fois. Seule
-- son empreinte est conservee : une lecture de la table ne permet donc
-- pas d'accepter une invitation a la place de son destinataire.
--
-- La fonction revalide le droit de l'appelant avec `app.has_org_role`,
-- la meme fonction que la policy d'insertion. Elle n'accorde donc rien
-- de plus que ce que RLS autoriserait.
-- =====================================================================

create or replace function public.create_invitation(
  p_email text,
  p_role public.org_role,
  p_farm_id uuid default null,
  p_valid_for interval default interval '7 days'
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

  select om.organization_id into v_organization_id
  from public.organization_members om
  where om.user_id = v_user_id and om.status = 'active'
  limit 1;

  if v_organization_id is null then
    raise exception 'aucune organisation active' using errcode = '42501';
  end if;

  -- Meme controle que la policy `invitations_insert`.
  if not app.has_org_role(
       v_organization_id, array['farm_manager']::public.org_role[]
     ) then
    raise exception 'droit insuffisant pour inviter'
      using errcode = '42501';
  end if;

  -- La ferme designee doit appartenir a l'organisation. La cle etrangere
  -- composite l'imposerait de toute facon ; on echoue avec un message
  -- utile plutot qu'avec une violation de contrainte.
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

  -- Jeton aleatoire de 256 bits. Seule son empreinte est stockee.
  v_token := encode(extensions.gen_random_bytes(32), 'hex');

  -- Une seule invitation en attente par adresse : l'index unique partiel
  -- `invitations_unique_pending` l'impose. On revoque la precedente
  -- plutot que d'echouer, car reinviter est une action courante.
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
    'email', v_email,
    'role', p_role,
    'expires_at', now() + p_valid_for,
    -- Retourne UNE SEULE FOIS. Ni stocke, ni relisible ensuite.
    'token', v_token
  );
end;
$fn$;

comment on function public.create_invitation(text, public.org_role, uuid, interval) is
  'Cree une invitation et retourne son jeton en clair, une seule fois. '
  'Seule l''empreinte est conservee en base.';

revoke all on function public.create_invitation(text, public.org_role, uuid, interval) from public;
revoke all on function public.create_invitation(text, public.org_role, uuid, interval) from anon;
grant execute on function public.create_invitation(text, public.org_role, uuid, interval) to authenticated;


-- =====================================================================
-- 4. Acceptation d'une invitation
--
-- L'invite n'est pas encore membre : aucune policy ne peut lui ouvrir
-- l'ecriture. C'est le seul cas ou `security definer` est indispensable.
--
-- Trois verrous, tous necessaires :
--
--   * le jeton doit correspondre a une empreinte connue ;
--   * l'invitation doit etre `pending` et non expiree ;
--   * l'adresse du compte connecte doit correspondre a celle invitee.
--
-- Sans le troisieme, quiconque obtiendrait un jeton pourrait rejoindre
-- l'organisation sous sa propre identite. Un jeton n'est pas une preuve
-- d'identite.
-- =====================================================================

create or replace function public.accept_invitation(p_token text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_user_id uuid := (select auth.uid());
  v_email text;
  v_invitation record;
begin
  if v_user_id is null then
    raise exception 'authentification requise' using errcode = '42501';
  end if;

  select u.email into v_email from auth.users u where u.id = v_user_id;

  select * into v_invitation
  from public.invitations i
  where i.token_hash = encode(extensions.digest(p_token, 'sha256'), 'hex')
  for update;

  if v_invitation.id is null then
    raise exception 'invitation introuvable' using errcode = '42501';
  end if;

  if v_invitation.status <> 'pending' then
    raise exception 'invitation deja %', v_invitation.status
      using errcode = '22023';
  end if;

  if v_invitation.expires_at <= now() then
    update public.invitations
    set status = 'expired', updated_at = now()
    where id = v_invitation.id;
    raise exception 'invitation expiree' using errcode = '22023';
  end if;

  -- Le jeton designe une adresse. Il ne vaut pas pour une autre.
  if lower(btrim(v_email)) <> v_invitation.email then
    raise exception 'cette invitation ne concerne pas ce compte'
      using errcode = '42501';
  end if;

  insert into public.organization_members (
    organization_id, user_id, role, status, joined_at, created_by
  ) values (
    v_invitation.organization_id, v_user_id, v_invitation.role,
    'active', now(), v_invitation.created_by
  )
  on conflict (organization_id, user_id) do update
    set status = 'active', joined_at = now();

  if v_invitation.farm_id is not null then
    insert into public.farm_members (
      organization_id, farm_id, user_id, created_by
    ) values (
      v_invitation.organization_id, v_invitation.farm_id, v_user_id,
      v_invitation.created_by
    )
    on conflict (farm_id, user_id) do nothing;
  end if;

  update public.invitations
  set status = 'accepted',
      accepted_at = now(),
      accepted_by = v_user_id,
      updated_at = now()
  where id = v_invitation.id;

  return jsonb_build_object(
    'organization_id', v_invitation.organization_id,
    'role', v_invitation.role
  );
end;
$fn$;

comment on function public.accept_invitation(text) is
  'Accepte une invitation. Exige que l''adresse du compte connecte '
  'corresponde a celle invitee : un jeton n''est pas une preuve d''identite.';

revoke all on function public.accept_invitation(text) from public;
revoke all on function public.accept_invitation(text) from anon;
grant execute on function public.accept_invitation(text) to authenticated;


-- =====================================================================
-- 5. Durcissement de la mise a jour des invitations
--
-- La policy existante laissait un responsable ecrire n'importe quel
-- statut, y compris `accepted`, avec un `accepted_by` de son choix. Une
-- acceptation ne doit venir que de `accept_invitation`, qui verifie le
-- jeton ET l'identite.
--
-- La policy est donc restreinte : un client ne peut que revoquer ou
-- marquer expiree. La fonction `security definer` n'est, elle, pas
-- soumise aux policies.
-- =====================================================================

drop policy if exists invitations_update on public.invitations;

create policy invitations_update on public.invitations
  for update to authenticated
  using (
    status = 'pending'
    and (
      app.has_org_role(organization_id, array['farm_manager']::public.org_role[])
      or app.is_platform_admin()
    )
  )
  with check (
    status in ('revoked', 'expired')
    and (
      app.has_org_role(organization_id, array['farm_manager']::public.org_role[])
      or app.is_platform_admin()
    )
  );

comment on policy invitations_update on public.invitations is
  'Revocation et expiration uniquement. L''acceptation passe par '
  'public.accept_invitation, qui verifie le jeton et l''identite.';
