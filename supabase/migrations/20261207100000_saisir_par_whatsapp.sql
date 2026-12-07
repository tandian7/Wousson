-- =====================================================================
-- Saisir par WhatsApp (ADR-052)
--
-- Un numéro se relie par un code que l'application affiche et que le
-- membre renvoie lui-même par WhatsApp. Ensuite, la fonction Edge
-- `whatsapp-webhook` agit en son nom : elle endosse son identité et passe
-- par les mêmes policies que l'application. Seule la question « qui est
-- derrière ce numéro ? » se pose avec la clé serveur, et c'est l'objet des
-- fonctions `whatsapp_*` réservées à `service_role`.
-- =====================================================================

-- ---------------------------------------------------------------------
-- Les numéros reliés
-- ---------------------------------------------------------------------
create table public.whatsapp_links (
  id              uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations (id) on delete cascade,
  user_id         uuid not null references auth.users (id) on delete cascade,
  -- Format international, comme les fiches du carnet.
  phone           text not null check (phone ~ '^\+[1-9][0-9]{6,14}$'),
  linked_at       timestamptz not null default now(),

  constraint whatsapp_links_phone_unique unique (phone),
  constraint whatsapp_links_user_unique unique (user_id)
);

comment on table public.whatsapp_links is
  'Un numéro WhatsApp par membre, un membre par numéro (ADR-052).';

alter table public.whatsapp_links enable row level security;
alter table public.whatsapp_links force row level security;

revoke all on public.whatsapp_links from anon, authenticated;
grant select, delete on public.whatsapp_links to authenticated;

-- Le membre voit et délie son numéro ; le responsable, ceux de son
-- organisation. Relier ne se fait que par le code.
create policy whatsapp_links_select on public.whatsapp_links
  for select to authenticated
  using (
    user_id = (select auth.uid())
    or app.has_org_role(organization_id, array['farm_manager']::public.org_role[])
  );

create policy whatsapp_links_delete on public.whatsapp_links
  for delete to authenticated
  using (
    user_id = (select auth.uid())
    or app.has_org_role(organization_id, array['farm_manager']::public.org_role[])
  );


-- ---------------------------------------------------------------------
-- Les codes de liaison, les essais ratés, les messages déjà traités,
-- les conversations. Aucun accès client : seules les fonctions ci-dessous
-- et la fonction Edge (service_role) y touchent.
-- ---------------------------------------------------------------------
create table public.whatsapp_link_codes (
  code            text primary key check (code ~ '^[A-Z2-9]{8}$'),
  organization_id uuid not null references public.organizations (id) on delete cascade,
  user_id         uuid not null references auth.users (id) on delete cascade,
  expires_at      timestamptz not null,
  used_at         timestamptz
);

create table public.whatsapp_link_failures (
  id        bigint generated always as identity primary key,
  phone     text not null,
  failed_at timestamptz not null default now()
);

create index whatsapp_link_failures_phone_idx
  on public.whatsapp_link_failures (phone, failed_at desc);

create table public.whatsapp_inbound (
  wamid       text primary key,
  received_at timestamptz not null default now()
);

create table public.whatsapp_conversations (
  phone      text primary key,
  user_id    uuid not null references auth.users (id) on delete cascade,
  step       text not null,
  draft      jsonb not null default '{}'::jsonb,
  expires_at timestamptz not null,
  updated_at timestamptz not null default now()
);

alter table public.whatsapp_link_codes enable row level security;
alter table public.whatsapp_link_codes force row level security;
alter table public.whatsapp_link_failures enable row level security;
alter table public.whatsapp_link_failures force row level security;
alter table public.whatsapp_inbound enable row level security;
alter table public.whatsapp_inbound force row level security;
alter table public.whatsapp_conversations enable row level security;
alter table public.whatsapp_conversations force row level security;

revoke all on public.whatsapp_link_codes from anon, authenticated;
revoke all on public.whatsapp_link_failures from anon, authenticated;
revoke all on public.whatsapp_inbound from anon, authenticated;
revoke all on public.whatsapp_conversations from anon, authenticated;

grant select, insert, update, delete on public.whatsapp_conversations to service_role;
grant select, insert on public.whatsapp_inbound to service_role;


-- ---------------------------------------------------------------------
-- Le membre demande un code (application connectée)
-- ---------------------------------------------------------------------
create or replace function public.create_whatsapp_link_code()
returns table (code text, expires_at timestamptz)
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_user     uuid := (select auth.uid());
  v_org      uuid;
  v_alphabet constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  v_code     text;
  v_expires  timestamptz := now() + interval '15 minutes';
begin
  select m.organization_id into v_org
  from public.organization_members m
  where m.user_id = v_user and m.status = 'active'
  limit 1;

  if v_user is null or v_org is null then
    raise exception 'seul un membre actif relie un numéro WhatsApp'
      using errcode = '42501';
  end if;

  -- Un seul code vivant par membre : le précédent ne sert plus.
  delete from public.whatsapp_link_codes c where c.user_id = v_user;

  loop
    select string_agg(
             substr(v_alphabet, 1 + (get_byte(extensions.gen_random_bytes(1), 0) % 32), 1),
             '')
      into v_code
    from generate_series(1, 8);
    exit when not exists (select 1 from public.whatsapp_link_codes c where c.code = v_code);
  end loop;

  insert into public.whatsapp_link_codes (code, organization_id, user_id, expires_at)
  values (v_code, v_org, v_user, v_expires);

  return query select v_code, v_expires;
end;
$fn$;

revoke all on function public.create_whatsapp_link_code() from public, anon;
grant execute on function public.create_whatsapp_link_code() to authenticated;


-- ---------------------------------------------------------------------
-- Le webhook relie le numéro qui a renvoyé le code (service_role)
--
-- Rend le membre relié, ou null si le code ne vaut rien. Cinq échecs en
-- une heure bloquent le numéro une heure : un code se devine par essais.
-- ---------------------------------------------------------------------
create or replace function public.whatsapp_link(p_phone text, p_code text)
returns uuid
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_code public.whatsapp_link_codes%rowtype;
begin
  if (select count(*) from public.whatsapp_link_failures f
       where f.phone = p_phone and f.failed_at > now() - interval '1 hour') >= 5 then
    return null;
  end if;

  select * into v_code
  from public.whatsapp_link_codes c
  where c.code = upper(btrim(p_code))
    and c.used_at is null
    and c.expires_at > now()
  for update;

  if v_code.code is null
     or not exists (
       select 1 from public.organization_members m
       where m.user_id = v_code.user_id
         and m.organization_id = v_code.organization_id
         and m.status = 'active') then
    insert into public.whatsapp_link_failures (phone) values (p_phone);
    return null;
  end if;

  update public.whatsapp_link_codes set used_at = now() where code = v_code.code;

  -- Le numéro change de membre, ou le membre change de numéro : la
  -- dernière liaison prouvée l'emporte.
  delete from public.whatsapp_links l
   where l.phone = p_phone or l.user_id = v_code.user_id;
  delete from public.whatsapp_conversations c where c.phone = p_phone;

  insert into public.whatsapp_links (organization_id, user_id, phone)
  values (v_code.organization_id, v_code.user_id, p_phone);

  return v_code.user_id;
end;
$fn$;

revoke all on function public.whatsapp_link(text, text) from public, anon, authenticated;
grant execute on function public.whatsapp_link(text, text) to service_role;


-- ---------------------------------------------------------------------
-- Qui est derrière ce numéro (service_role)
--
-- Un membre suspendu ou retiré n'est plus personne, même relié.
-- ---------------------------------------------------------------------
create or replace function public.whatsapp_member(p_phone text)
returns uuid
language sql
stable
security definer
set search_path = ''
as $fn$
  select l.user_id
  from public.whatsapp_links l
  join public.organization_members m
    on m.user_id = l.user_id
   and m.organization_id = l.organization_id
   and m.status = 'active'
  where l.phone = p_phone;
$fn$;

revoke all on function public.whatsapp_member(text) from public, anon, authenticated;
grant execute on function public.whatsapp_member(text) to service_role;


-- ---------------------------------------------------------------------
-- Un message Meta ne se traite qu'une fois (service_role)
-- ---------------------------------------------------------------------
create or replace function public.whatsapp_claim_message(p_wamid text)
returns boolean
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
begin
  insert into public.whatsapp_inbound (wamid) values (p_wamid)
  on conflict (wamid) do nothing;
  return found;
end;
$fn$;

revoke all on function public.whatsapp_claim_message(text) from public, anon, authenticated;
grant execute on function public.whatsapp_claim_message(text) to service_role;
