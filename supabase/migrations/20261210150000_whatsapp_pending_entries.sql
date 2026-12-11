-- =====================================================================
-- Saisir par message vocal (ADR-056)
--
-- Une saisie libre, dictée ou tapée, attend la confirmation du membre.
-- Le numéro n'y figure que par son empreinte SHA-256. Aucun accès client :
-- seule la fonction Edge `whatsapp-webhook` (service_role) y touche, et
-- l'écriture de la saisie confirmée se fait ensuite au nom du membre.
-- =====================================================================

create table public.whatsapp_pending_entries (
  id              uuid primary key default gen_random_uuid(),
  phone_hash      text not null check (phone_hash ~ '^[0-9a-f]{64}$'),
  user_id         uuid not null references auth.users (id) on delete cascade,
  organization_id uuid not null references public.organizations (id) on delete cascade,
  -- Null tant que le membre n'a pas choisi la ferme dans la liste.
  farm_id         uuid references public.farms (id) on delete cascade,
  payload         jsonb not null,
  transcript      text not null check (char_length(transcript) <= 4000),
  source          text not null check (source in ('voice', 'text')),
  expires_at      timestamptz not null,
  created_at      timestamptz not null default now(),

  -- Une attente par numéro : une nouvelle saisie remplace la précédente.
  constraint whatsapp_pending_entries_phone_unique unique (phone_hash)
);

create index whatsapp_pending_entries_expires_idx
  on public.whatsapp_pending_entries (expires_at);

comment on table public.whatsapp_pending_entries is
  'Saisie libre ou vocale en attente de OUI, 30 minutes au plus (ADR-056).';

-- Un vocal transcrit laisse une ligne, sans contenu : de quoi compter.
create table public.whatsapp_voice_usage (
  id         bigint generated always as identity primary key,
  phone_hash text not null check (phone_hash ~ '^[0-9a-f]{64}$'),
  used_at    timestamptz not null default now()
);

create index whatsapp_voice_usage_phone_idx
  on public.whatsapp_voice_usage (phone_hash, used_at desc);

alter table public.whatsapp_pending_entries enable row level security;
alter table public.whatsapp_pending_entries force row level security;
alter table public.whatsapp_voice_usage enable row level security;
alter table public.whatsapp_voice_usage force row level security;

revoke all on public.whatsapp_pending_entries from anon, authenticated;
revoke all on public.whatsapp_voice_usage from anon, authenticated;
revoke all on sequence public.whatsapp_voice_usage_id_seq from anon, authenticated;

grant select, insert, update, delete on public.whatsapp_pending_entries to service_role;


-- ---------------------------------------------------------------------
-- Vingt vocaux par numéro et par 24 heures (service_role)
--
-- Rend vrai et compte le vocal s'il reste du quota, faux sinon. Le verrou
-- sur l'empreinte empêche deux vocaux simultanés de passer tous les deux
-- le vingtième.
-- ---------------------------------------------------------------------
create or replace function public.whatsapp_take_voice_quota(p_phone_hash text)
returns boolean
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
begin
  perform pg_advisory_xact_lock(hashtext('whatsapp_voice:' || p_phone_hash));

  delete from public.whatsapp_voice_usage u
   where u.phone_hash = p_phone_hash and u.used_at <= now() - interval '24 hours';

  if (select count(*) from public.whatsapp_voice_usage u
       where u.phone_hash = p_phone_hash) >= 20 then
    return false;
  end if;

  insert into public.whatsapp_voice_usage (phone_hash) values (p_phone_hash);
  return true;
end;
$fn$;

revoke all on function public.whatsapp_take_voice_quota(text) from public, anon, authenticated;
grant execute on function public.whatsapp_take_voice_quota(text) to service_role;


-- ---------------------------------------------------------------------
-- Purge, appelée à chaque réception (pas de pg_cron)
--
-- Les attentes expirées, et les comptages de plus de 24 heures de tous les
-- numéros. Rend le nombre d'attentes effacées.
-- ---------------------------------------------------------------------
create or replace function public.whatsapp_purge_pending()
returns integer
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_count integer;
begin
  delete from public.whatsapp_pending_entries p where p.expires_at <= now();
  get diagnostics v_count = row_count;
  delete from public.whatsapp_voice_usage u where u.used_at <= now() - interval '24 hours';
  return v_count;
end;
$fn$;

revoke all on function public.whatsapp_purge_pending() from public, anon, authenticated;
grant execute on function public.whatsapp_purge_pending() to service_role;
