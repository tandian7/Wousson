-- =====================================================================
-- Synchronisation et audit.
--
-- docs/offline-sync.md : chaque operation synchronisable porte un
-- identifiant unique genere COTE CLIENT, qui sert de cle d'idempotence
-- cote serveur.
-- =====================================================================

create type public.sync_operation_type as enum (
  'create',
  'update',
  'delete'
);

create type public.sync_status as enum (
  'pending',     -- en file locale, pas encore envoyee
  'in_flight',   -- envoi en cours
  'applied',     -- confirmee par le serveur
  'conflict',    -- rejetee : version obsolete ou regle metier
  'failed'       -- echec definitif, mise en quarantaine
);


-- =====================================================================
-- sync_operations
--
-- Registre serveur des operations recues. Deux roles distincts :
--
--   1. Idempotence. La contrainte d'unicite (organization_id,
--      operation_id) est le filet de securite exige par
--      docs/offline-sync.md. Un rejeu apres coupure reseau la viole au
--      lieu de produire un doublon.
--
--   2. Observabilite. L'agent de terrain doit voir l'etat de ses saisies :
--      combien sont en attente, depuis quand, et pourquoi l'une a echoue.
--
-- Les tables metier portent elles aussi leur propre `operation_id` avec
-- la meme contrainte. La protection ne depend donc pas de l'ecriture
-- prealable d'une ligne ici : une insertion directe via PostgREST reste
-- protegee contre les doublons.
-- =====================================================================

create table public.sync_operations (
  id                uuid primary key default gen_random_uuid(),

  -- Genere par le client AVANT tout appel reseau. C'est ce qui permet de
  -- rejouer sans risque une operation dont on ignore si elle a abouti.
  operation_id      uuid not null,

  organization_id   uuid not null references public.organizations (id) on delete cascade,
  user_id           uuid references auth.users (id) on delete set null,
  device_id         text not null,

  entity_type       text not null check (length(btrim(entity_type)) between 1 and 60),
  entity_id         uuid not null,
  operation_type    public.sync_operation_type not null,

  payload           jsonb,

  client_created_at timestamptz not null,
  server_created_at timestamptz not null default now(),

  status            public.sync_status not null default 'applied',
  attempt_count     integer not null default 1 check (attempt_count >= 0),
  last_error        text,

  -- Version de l'entite au moment de l'ecriture, pour la concurrence
  -- optimiste. Voir docs/offline-sync.md, section Conflits.
  version           integer,

  -- Le filet de securite de l'idempotence.
  constraint sync_operations_operation_unique
    unique (organization_id, operation_id),

  -- Une operation en echec porte toujours la raison de son echec.
  constraint sync_operations_failure_has_reason
    check (status not in ('conflict', 'failed') or last_error is not null)
);

alter table public.sync_operations enable row level security;
alter table public.sync_operations force row level security;

-- File d'attente d'un appareil : ce que l'agent voit a l'ecran.
create index sync_operations_device_status_idx
  on public.sync_operations (organization_id, device_id, status, client_created_at);

create index sync_operations_entity_idx
  on public.sync_operations (organization_id, entity_type, entity_id);

-- Diagnostic : les operations bloquees, celles qui interessent le support.
create index sync_operations_unresolved_idx
  on public.sync_operations (organization_id, server_created_at desc)
  where status in ('conflict', 'failed');

comment on table public.sync_operations is
  'Registre serveur des operations synchronisees. Idempotence par (organization_id, operation_id).';
comment on column public.sync_operations.operation_id is
  'Genere par le client avant tout appel reseau. Cle d''idempotence.';
comment on column public.sync_operations.client_created_at is
  'Horodatage de la saisie sur l''appareil. Peut preceder de plusieurs jours l''arrivee au serveur.';


-- =====================================================================
-- audit_log
--
-- docs/database.md exige de pouvoir repondre a : qui, quoi, quand, sur
-- quelle organisation, valeur avant, valeur apres, depuis quel appareil.
--
-- Table en ajout seul. Aucune politique de modification ni de suppression
-- ne lui sera donnee a l'etape 3 : un journal d'audit modifiable ne prouve
-- rien.
-- =====================================================================

create type public.audit_action as enum (
  'insert',
  'update',
  'delete',
  'reverse',        -- contre-ecriture d'une operation financiere
  'status_change',  -- changement de statut d'un membre ou d'un abonnement
  'permission_change',
  'login',
  'export'
);

create table public.audit_log (
  id              bigint generated always as identity primary key,

  -- QUI
  actor_user_id   uuid references auth.users (id) on delete set null,
  actor_role      public.org_role,
  is_platform_actor boolean not null default false,

  -- SUR QUELLE ORGANISATION
  organization_id uuid references public.organizations (id) on delete set null,
  farm_id         uuid,

  -- QUOI
  action          public.audit_action not null,
  entity_type     text not null check (length(btrim(entity_type)) between 1 and 60),
  entity_id       uuid,

  -- VALEUR AVANT ET APRES
  before_data     jsonb,
  after_data      jsonb,

  -- DEPUIS QUEL APPAREIL
  device_id       text,
  ip_address      inet,
  user_agent      text,

  -- QUAND
  occurred_at     timestamptz not null default now(),

  -- Contexte libre : motif d'une contre-ecriture, ticket de support.
  context         jsonb
);

alter table public.audit_log enable row level security;
alter table public.audit_log force row level security;

create index audit_log_organization_idx
  on public.audit_log (organization_id, occurred_at desc);

create index audit_log_entity_idx
  on public.audit_log (entity_type, entity_id, occurred_at desc);

create index audit_log_actor_idx
  on public.audit_log (actor_user_id, occurred_at desc);

-- Les interventions de l'equipe plateforme doivent etre isolables
-- instantanement : docs/roles-access.md impose que l'acces support soit
-- audite.
create index audit_log_platform_actor_idx
  on public.audit_log (occurred_at desc)
  where is_platform_actor;

comment on table public.audit_log is
  'Journal d''audit en ajout seul. Aucune politique de modification ni de suppression ne sera accordee.';
comment on column public.audit_log.is_platform_actor is
  'Marque une intervention de l''equipe Wousson. Rend l''acces support isolable et verifiable.';
comment on column public.audit_log.before_data is
  'Etat avant modification. Ne doit jamais contenir de secret ni de donnee personnelle superflue.';
