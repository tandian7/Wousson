-- Le robot WhatsApp répond aux inconnus, et passe la main à l’équipe (ADR-055).
--
-- Deux tables, écrites par la fonction Edge avec la clé serveur, lues par
-- l’administrateur plateforme seul. Le numéro complet ne sert qu’à répondre :
-- aucune colonne `phone` n’est lisible depuis l’application.

create table public.support_conversations (
  id              uuid primary key default gen_random_uuid(),
  phone           text not null unique,
  phone_hash      text not null unique check (phone_hash ~ '^[0-9a-f]{64}$'),
  phone_masked    text not null,
  -- Le membre derrière le numéro, s’il est relié (ADR-052). La fermeture du
  -- compte (ADR-039) emporte ses échanges.
  user_id         uuid references auth.users (id) on delete cascade,
  status          text not null default 'auto'
                    check (status in ('auto', 'a_traiter', 'clos')),
  last_inbound_at timestamptz,
  escalated_at    timestamptz,
  -- Un membre relié a demandé l’assistant : ses messages y vont jusque-là.
  support_until   timestamptz,
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now()
);

comment on table public.support_conversations is
  'Conversations du support WhatsApp (ADR-055). Le numéro complet n’est '
  'lisible que par la clé serveur.';

create table public.support_messages (
  id              uuid primary key default gen_random_uuid(),
  conversation_id uuid not null
                    references public.support_conversations (id) on delete cascade,
  direction       text not null check (direction in ('in', 'out')),
  body            text not null check (length(body) <= 4096),
  source          text not null check (source in ('user', 'bot', 'admin')),
  -- Le sujet reconnu ; `null` : une question que le menu ne couvre pas.
  matched_topic   text,
  created_at      timestamptz not null default now()
);

create index support_messages_conversation_idx
  on public.support_messages (conversation_id, created_at);
create index support_messages_created_idx
  on public.support_messages (created_at);
create index support_conversations_status_idx
  on public.support_conversations (status, last_inbound_at desc);

alter table public.support_conversations enable row level security;
alter table public.support_conversations force row level security;
alter table public.support_messages enable row level security;
alter table public.support_messages force row level security;

revoke all on public.support_conversations from public, anon, authenticated;
revoke all on public.support_messages from public, anon, authenticated;
grant select, insert, update, delete on public.support_conversations to service_role;
grant select, insert, update, delete on public.support_messages to service_role;

-- L’application lit tout sauf le numéro complet.
grant select (id, phone_masked, user_id, status, last_inbound_at, escalated_at,
              created_at, updated_at)
  on public.support_conversations to authenticated;
grant select on public.support_messages to authenticated;

create policy support_conversations_platform on public.support_conversations
  for select to authenticated
  using ((select app.is_platform_admin()));

create policy support_messages_platform on public.support_messages
  for select to authenticated
  using ((select app.is_platform_admin()));


-- ---------------------------------------------------------------------
-- La liste de l’écran de l’équipe : « à traiter » d’abord, avec le nombre
-- de messages que le robot n’a pas compris.
-- ---------------------------------------------------------------------

create view public.support_conversation_list
with (security_invoker = true)
as
select
  c.id,
  c.phone_masked,
  c.user_id,
  c.status,
  c.last_inbound_at,
  c.escalated_at,
  c.updated_at,
  (select count(*) from public.support_messages m
    where m.conversation_id = c.id)::integer as message_count,
  (select count(*) from public.support_messages m
    where m.conversation_id = c.id
      and m.direction = 'in' and m.matched_topic is null)::integer as unmatched_count,
  (select m.body from public.support_messages m
    where m.conversation_id = c.id
    order by m.created_at desc limit 1) as last_body
from public.support_conversations c;

revoke all on public.support_conversation_list from public, anon;
grant select on public.support_conversation_list to authenticated;


-- ---------------------------------------------------------------------
-- Clore une conversation : l’équipe a répondu, le robot reprend.
-- ---------------------------------------------------------------------

create or replace function public.close_support_conversation(p_id uuid)
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
begin
  if not (select app.is_platform_admin()) then
    raise exception 'réservé à l’équipe Wousson' using errcode = '42501';
  end if;

  update public.support_conversations
     set status = 'clos', updated_at = now()
   where id = p_id;

  if not found then
    raise exception 'conversation introuvable' using errcode = 'P0002';
  end if;
end;
$fn$;

revoke all on function public.close_support_conversation(uuid) from public, anon;
grant execute on function public.close_support_conversation(uuid) to authenticated;


-- ---------------------------------------------------------------------
-- Purge : rien ne se garde au-delà de 90 jours. Appelée à la réception des
-- messages ; `pg_cron` a été retiré avec la démonstration.
-- ---------------------------------------------------------------------

create or replace function public.support_purge()
returns void
language sql
volatile
security definer
set search_path = ''
as $fn$
  delete from public.support_messages
   where created_at < now() - interval '90 days';
  delete from public.support_conversations
   where coalesce(last_inbound_at, created_at) < now() - interval '90 days';
$fn$;

revoke all on function public.support_purge() from public, anon, authenticated;
grant execute on function public.support_purge() to service_role;
