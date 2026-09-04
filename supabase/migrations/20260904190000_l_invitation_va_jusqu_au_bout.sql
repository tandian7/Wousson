-- =====================================================================
-- L'acceptation dit ce qui s'est passe, et refuse ce qui casserait le
-- contexte
--
-- Trois manques, tous constates sur le parcours reel d'un invite.
--
-- 1. QUATRE ISSUES, DEUX CODES. Jeton inconnu, jeton d'un autre compte,
--    invitation expiree, invitation deja acceptee : l'ecran ne pouvait en
--    distinguer que deux, et disait « expiree ou deja utilisee » sans
--    savoir laquelle. Or les conduites different : une invitation expiree
--    se redemande, une invitation deja acceptee veut dire qu'on est
--    DEJA membre et qu'il suffit de se connecter.
--
--    Les deux premieres restent volontairement confondues sous `42501` :
--    repondre « ce jeton existe mais n'est pas le votre » ferait de la
--    fonction un oracle a jetons.
--
-- 2. UNE SECONDE APPARTENANCE PASSAIT SANS BRUIT. `current_user_context()`
--    ne retient qu'UNE appartenance active -- la plus ancienne. Accepter
--    une invitation alors qu'on est deja actif ailleurs creait donc une
--    ligne que rien ne lit : l'invite voyait son ancienne organisation,
--    l'invitation etait marquee acceptee, et le responsable qui l'avait
--    emise le croyait entre. On refuse desormais, avec un message qui dit
--    quoi faire.
--
-- 3. L'ADRESSE DEVAIT ETRE CONFIRMEE. Le jeton prouve qu'on a recu le
--    courriel ; il ne prouve pas qu'on est le titulaire de l'adresse.
--    `enable_signup = false` ferme aujourd'hui la creation de compte
--    libre, mais cette fermeture est un REGLAGE : le jour ou elle
--    s'ouvre, quelqu'un pourrait s'inscrire sous l'adresse d'un invite et
--    prendre sa place. La regle vit donc ici, ou elle ne depend d'aucun
--    tableau de bord.
--
-- Le retour porte aussi le nom de l'organisation : l'ecran affichait
-- l'UUID quand le contexte n'etait pas encore recharge.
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
  v_confirmed timestamptz;
  v_invitation record;
  v_organization_name text;
  v_other_org uuid;
begin
  if v_user_id is null then
    raise exception 'authentification requise' using errcode = '42501';
  end if;

  select u.email, u.email_confirmed_at
  into v_email, v_confirmed
  from auth.users u
  where u.id = v_user_id;

  -- Meme code que « ce n'est pas votre invitation » : les deux refus
  -- doivent se ressembler vus de l'exterieur.
  if v_confirmed is null then
    raise exception 'l''adresse de ce compte n''est pas confirmee'
      using errcode = '42501';
  end if;

  select * into v_invitation
  from public.invitations i
  where i.token_hash = encode(extensions.digest(p_token, 'sha256'), 'hex')
  for update;

  if v_invitation.id is null then
    raise exception 'invitation introuvable' using errcode = '42501';
  end if;

  -- Le jeton designe une adresse. Il ne vaut pas pour une autre.
  --
  -- VERIFIE AVANT L'ETAT, et l'ordre compte : dire « deja acceptee » a
  -- qui n'est pas le destinataire lui apprendrait qu'un jeton en main est
  -- un vrai jeton.
  if lower(btrim(v_email)) <> v_invitation.email then
    raise exception 'cette invitation ne concerne pas ce compte'
      using errcode = '42501';
  end if;

  -- L'ECRITURE QUI ETAIT ICI NE SURVIVAIT PAS. La fonction marquait
  -- l'invitation `expired`, puis levait -- et la levee annulait le
  -- `update` qui la precedait, PostgreSQL n'ayant pas de transaction
  -- autonome. Le statut restait donc `pending` a jamais : la liste du
  -- responsable montrait « En attente » pour une invitation morte, et la
  -- purge, qui ne cherche que `revoked` et `expired`, ne l'emportait
  -- jamais. C'est `purge_closed_invitations` qui traite le cas, plus bas.
  if v_invitation.status = 'expired'
     or (v_invitation.status = 'pending' and v_invitation.expires_at <= now())
  then
    raise exception 'invitation expiree' using errcode = '22023';
  end if;

  -- Acceptee ou revoquee : l'invitation a deja servi, ou on la lui a
  -- retiree. `55000` -- l'objet n'est pas dans l'etat requis -- separe ce
  -- cas de l'expiration, qui appelle une autre conduite.
  if v_invitation.status <> 'pending' then
    raise exception 'invitation deja %', v_invitation.status
      using errcode = '55000';
  end if;

  -- Une organisation par compte : accepter ailleurs ne se verrait pas.
  select om.organization_id into v_other_org
  from public.organization_members om
  where om.user_id = v_user_id
    and om.status = 'active'
    and om.organization_id <> v_invitation.organization_id
  limit 1;

  if v_other_org is not null then
    raise exception 'ce compte appartient deja a une autre organisation'
      using errcode = '23505',
            hint = 'Faites-vous retirer de votre organisation actuelle, '
                   'ou utilisez une autre adresse.';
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

  select o.name into v_organization_name
  from public.organizations o
  where o.id = v_invitation.organization_id;

  return jsonb_build_object(
    'organization_id', v_invitation.organization_id,
    'organization_name', v_organization_name,
    'role', v_invitation.role,
    'farm_id', v_invitation.farm_id
  );
end;
$fn$;

comment on function public.accept_invitation(text) is
  'Accepte une invitation. Exige une adresse confirmee identique a celle '
  'invitee, et refuse un compte deja actif dans une autre organisation. '
  '42501 : jeton inconnu ou autre compte. 22023 : expiree. 55000 : deja '
  'acceptee ou revoquee. 23505 : deja membre ailleurs.';

revoke all on function public.accept_invitation(text) from public;
revoke all on function public.accept_invitation(text) from anon;
grant execute on function public.accept_invitation(text) to authenticated;


-- =====================================================================
-- La purge emporte aussi ce qui a simplement passe sa date
--
-- `expired` N'ETAIT JAMAIS ECRIT. `accept_invitation` tentait de le poser
-- juste avant de lever, et la levee annulait l'ecriture ; personne
-- d'autre ne le posait. La purge, qui ne cherchait que `revoked` et
-- `expired`, laissait donc grossir indefiniment une liste d'invitations
-- en attente que plus rien ne pouvait accepter.
--
-- On cherche desormais la DATE plutot que le statut. C'est elle qui dit
-- si une invitation peut encore servir -- le statut n'en etait qu'une
-- recopie, et une recopie qui n'a jamais eu lieu.
-- =====================================================================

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
      and (
        status in ('revoked', 'expired')
        or (status = 'pending' and expires_at <= now())
      )
    returning 1
  )
  select count(*) into v_deleted from removed;

  return v_deleted;
end;
$fn$;

comment on function public.purge_closed_invitations() is
  'Supprime les invitations revoquees, expirees, et celles dont la date '
  'est passee. Les acceptees restent. Responsable uniquement.';

revoke all on function public.purge_closed_invitations() from public;
revoke all on function public.purge_closed_invitations() from anon;
grant execute on function public.purge_closed_invitations() to authenticated;


-- =====================================================================
-- Lire une invitation sans l'accepter
--
-- L'ACCEPTATION EST LA DERNIERE ETAPE, PAS LA PREMIERE. L'ecran acceptait
-- des l'ouverture du lien, puis demandait le nom : quiconque fermait
-- l'onglet a ce moment-la etait membre d'une organisation avec un profil
-- vide et -- pire -- sans mot de passe, puisqu'un compte cree par
-- invitation n'en a aucun. Son invitation, elle, etait consommee.
--
-- L'ecran commence donc par LIRE. Il obtient de quoi composer son
-- formulaire -- l'adresse invitee, l'organisation, le role, la ferme --
-- et n'ecrit qu'a la validation.
--
-- LA LECTURE N'APPREND RIEN A PERSONNE. Elle exige les memes preuves que
-- l'acceptation : une session, une adresse confirmee, et la meme adresse
-- que celle invitee. Celui qui passe ces trois portes connait deja son
-- adresse ; le reste, c'est ce qu'on lui propose de rejoindre.
--
-- ET SURTOUT : CE QUI EST LU N'EST PAS CE QUI EST ECRIT. L'acceptation ne
-- recoit que le jeton et relit tout depuis l'invitation. Renvoyer ici
-- `organization_id`, `farm_id` et `role` ne les rend donc pas
-- negociables -- ce sont des valeurs d'AFFICHAGE, et le navigateur ne
-- peut pas les retourner au serveur.
-- =====================================================================

create or replace function public.invitation_preview(p_token text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_user_id uuid := (select auth.uid());
  v_email text;
  v_confirmed timestamptz;
  v_invitation record;
begin
  if v_user_id is null then
    raise exception 'authentification requise' using errcode = '42501';
  end if;

  select u.email, u.email_confirmed_at
  into v_email, v_confirmed
  from auth.users u
  where u.id = v_user_id;

  if v_confirmed is null then
    raise exception 'l''adresse de ce compte n''est pas confirmee'
      using errcode = '42501';
  end if;

  select * into v_invitation
  from public.invitations i
  where i.token_hash = encode(extensions.digest(p_token, 'sha256'), 'hex');

  if v_invitation.id is null then
    raise exception 'invitation introuvable' using errcode = '42501';
  end if;

  if lower(btrim(v_email)) <> v_invitation.email then
    raise exception 'cette invitation ne concerne pas ce compte'
      using errcode = '42501';
  end if;

  if v_invitation.status = 'expired'
     or (v_invitation.status = 'pending' and v_invitation.expires_at <= now())
  then
    raise exception 'invitation expiree' using errcode = '22023';
  end if;

  if v_invitation.status <> 'pending' then
    raise exception 'invitation deja %', v_invitation.status
      using errcode = '55000';
  end if;

  return jsonb_build_object(
    'email', v_invitation.email,
    'organization_id', v_invitation.organization_id,
    'organization_name', (
      select o.name from public.organizations o
      where o.id = v_invitation.organization_id
    ),
    'role', v_invitation.role,
    'farm_id', v_invitation.farm_id,
    'farm_name', (
      select f.name from public.farms f where f.id = v_invitation.farm_id
    ),
    'expires_at', v_invitation.expires_at,
    -- Ce que l'ecran doit demander. Un compte cree par invitation n'a
    -- ni nom ni mot de passe ; un compte deja constitue n'a que
    -- l'invitation a confirmer.
    'profile_complete', coalesce(
      (select length(btrim(coalesce(p.full_name, ''))) > 0
       from public.profiles p where p.id = v_user_id),
      false
    )
  );
end;
$fn$;

comment on function public.invitation_preview(text) is
  'Decrit une invitation en attente a son destinataire, sans l''accepter. '
  'Memes preuves et memes codes de refus que public.accept_invitation.';

revoke all on function public.invitation_preview(text) from public;
revoke all on function public.invitation_preview(text) from anon;
grant execute on function public.invitation_preview(text) to authenticated;
