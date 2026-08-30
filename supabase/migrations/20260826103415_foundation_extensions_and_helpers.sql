-- =====================================================================
-- Fondations : schema prive, types, fonctions d'aide, utilitaires.
--
-- Rien de ce fichier n'est expose a l'API. Le schema `app` n'est pas
-- publie par PostgREST : ses fonctions ne sont appelables que depuis
-- l'interieur de la base, notamment depuis les politiques RLS.
--
-- Voir docs/architecture/ADR-002-multi-tenancy-rls.md
-- =====================================================================

create extension if not exists pgcrypto with schema extensions;

-- Schema prive. Volontairement absent de `api.schemas` dans config.toml.
create schema if not exists app;

revoke all on schema app from public;
revoke all on schema app from anon;
revoke all on schema app from authenticated;

-- `usage` uniquement : permet d'appeler les fonctions depuis les
-- politiques RLS, sans donner le droit de creer quoi que ce soit ici.
grant usage on schema app to authenticated;
grant usage on schema app to service_role;

comment on schema app is
  'Schema prive : fonctions d''aide RLS et utilitaires. Jamais expose a PostgREST.';


-- =====================================================================
-- Types
-- =====================================================================

-- Roles CLIENT uniquement. `platform_admin` en est volontairement absent :
-- un utilisateur client ne peut pas recevoir ce role, la valeur n'existe
-- pas dans le type. Voir docs/roles-access.md.
create type public.org_role as enum (
  'farm_manager',
  'farm_operator',
  'field_agent'
);

-- Statuts d'un membre. Seul `active` ouvre un acces aux donnees.
create type public.member_status as enum (
  'invited',
  'active',
  'suspended',
  'disabled'
);

-- Statuts d'une ecriture financiere. Une correction se fait par
-- contre-ecriture (`reversed`), jamais par suppression.
-- Voir docs/finance-billing.md.
create type public.financial_status as enum (
  'draft',
  'confirmed',
  'cancelled',
  'reversed'
);


-- =====================================================================
-- Contrainte de devise
--
-- docs/finance-billing.md : stocker montant et devise ensemble, jamais un
-- montant nu. Un domaine rend la regle impossible a oublier.
-- =====================================================================

create domain public.currency_code as char(3)
  check (value ~ '^[A-Z]{3}$');

comment on domain public.currency_code is
  'Code devise ISO 4217. Marche initial : GNF.';


-- =====================================================================
-- Equipe plateforme
--
-- Table volontairement placee dans le schema prive `app` : elle n'est pas
-- exposee a PostgREST, donc inatteignable par un appel client quel que
-- soit le jeton presente. Seul le `service_role` y ecrit.
-- =====================================================================

create table app.platform_admins (
  user_id    uuid primary key references auth.users (id) on delete cascade,
  granted_at timestamptz not null default now(),
  granted_by uuid references auth.users (id),
  note       text
);

alter table app.platform_admins enable row level security;
alter table app.platform_admins force row level security;

comment on table app.platform_admins is
  'Equipe Wousson. Hors schema public, donc inatteignable par l''API cliente.';


-- =====================================================================
-- Fonctions d'aide pour RLS
--
-- `security definer` : ces fonctions doivent lire `organization_members`
-- sans etre elles-memes filtrees par la politique de cette table, sans
-- quoi la politique s'appellerait elle-meme a l'infini.
--
-- `stable` : PostgreSQL peut alors les evaluer une fois par requete au
-- lieu d'une fois par ligne. Sur une table de collectes, la difference se
-- compte en ordres de grandeur.
--
-- `set search_path = ''` : sans cela, un utilisateur capable de creer des
-- objets pourrait detourner la resolution de noms a l'interieur d'une
-- fonction qui s'execute avec les droits de son proprietaire. Tous les
-- noms sont donc qualifies explicitement.
-- =====================================================================

create or replace function app.is_platform_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $fn$
  select exists (
    select 1
    from app.platform_admins pa
    where pa.user_id = (select auth.uid())
  );
$fn$;

comment on function app.is_platform_admin() is
  'Vrai si l''utilisateur courant appartient a l''equipe plateforme Wousson.';


-- Les fonctions qui lisent `organization_members`, `farms` et
-- `farm_members` sont definies dans la migration suivante, une fois ces
-- tables creees.
--
-- Raison : PostgreSQL valide le corps d'une fonction `language sql` des sa
-- creation. Une reference a une table absente echoue immediatement, la ou
-- une fonction `plpgsql` ne serait controlee qu'a la premiere execution.
-- On garde `language sql` : la validation immediate est une garantie, pas
-- une gene.


-- =====================================================================
-- Horodatage et concurrence optimiste
-- =====================================================================

create or replace function app.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $fn$
begin
  new.updated_at := now();
  return new;
end;
$fn$;

comment on function app.set_updated_at() is
  'Trigger BEFORE UPDATE : maintient updated_at sans faire confiance au client.';


-- Increment de `version` pour la concurrence optimiste.
--
-- Deux appareils hors ligne peuvent modifier la meme entite. Le client
-- renvoie la version qu'il a lue ; si elle ne correspond plus, l'ecriture
-- est rejetee et rejouee avec l'etat courant.
-- Voir docs/offline-sync.md, section Conflits.
create or replace function app.bump_version()
returns trigger
language plpgsql
set search_path = ''
as $fn$
begin
  new.version := old.version + 1;
  new.updated_at := now();
  return new;
end;
$fn$;

comment on function app.bump_version() is
  'Trigger BEFORE UPDATE : incremente version pour la concurrence optimiste.';
