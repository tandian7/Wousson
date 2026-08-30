-- =====================================================================
-- Causes de mortalite
--
-- Elles vivaient en dur dans `MortalityScreen` : cinq chaines ecrites dans
-- un widget Flutter. C'est de la donnee metier dans du code d'interface --
-- invisible depuis la base, impossible a corriger sans recompiler, et
-- identique pour toutes les fermes.
--
-- POURQUOI PAR ORGANISATION, ET NON UNE LISTE GLOBALE.
--
-- Une ferme en lisiere de foret perd des poules a cause des predateurs ;
-- une ferme urbaine, jamais. Une liste unique obligerait chacune a vivre
-- avec les causes des autres, et interdirait d'en ajouter une observee sur
-- le terrain.
--
-- Chaque organisation recoit donc son propre jeu a l'ouverture, qu'elle
-- peut ensuite ajuster.
-- =====================================================================

create table public.mortality_causes (
  id              uuid primary key default gen_random_uuid(),
  organization_id uuid not null
                    references public.organizations (id) on delete cascade,

  label           text not null check (length(btrim(label)) between 1 and 60),

  -- Ordre d'affichage. L'agent voit les causes les plus frequentes en
  -- premier : une liste alphabetique lui ferait chercher a chaque saisie.
  position        integer not null default 0,

  -- Une cause qu'on cesse d'observer se DESACTIVE, elle ne se supprime
  -- pas : les mortalites deja declarees la mentionnent, et leur historique
  -- doit rester lisible.
  is_active       boolean not null default true,

  created_at      timestamptz not null default now(),

  constraint mortality_causes_unique_label unique (organization_id, label)
);

comment on table public.mortality_causes is
  'Causes de mortalite proposees a l''agent terrain, par organisation. '
  'Remplacent une liste qui vivait en dur dans le client Flutter.';

create index mortality_causes_organization_idx
  on public.mortality_causes (organization_id, position)
  where is_active;

alter table public.mortality_causes enable row level security;
alter table public.mortality_causes force row level security;


-- ---------------------------------------------------------------------
-- Acces
--
-- LECTURE pour tous les membres actifs : l'agent en a besoin pour saisir,
-- le responsable pour lire un historique.
--
-- ECRITURE au responsable seul. Definir le vocabulaire d'une ferme est un
-- acte de decision, au meme titre qu'ouvrir un lot. C'est la separation
-- posee par la matrice de permissions.
-- ---------------------------------------------------------------------
create policy mortality_causes_select on public.mortality_causes
  for select to authenticated
  using (app.is_org_member(organization_id));

create policy mortality_causes_insert on public.mortality_causes
  for insert to authenticated
  with check (
    app.has_org_role(
      organization_id,
      array['farm_manager']::public.org_role[]
    )
  );

create policy mortality_causes_update on public.mortality_causes
  for update to authenticated
  using (
    app.has_org_role(
      organization_id,
      array['farm_manager']::public.org_role[]
    )
  )
  with check (
    app.has_org_role(
      organization_id,
      array['farm_manager']::public.org_role[]
    )
  );

-- Aucune policy de suppression, deliberement : une cause se desactive.


-- ---------------------------------------------------------------------
-- Jeu par defaut, a l'ouverture d'une organisation
--
-- Par declencheur et non dans `provision_organization()` : une
-- organisation creee autrement -- par un script, par une migration, par la
-- console -- doit recevoir ses causes elle aussi. Un defaut pose a un seul
-- endroit d'appel finit toujours par etre contourne.
-- ---------------------------------------------------------------------
create or replace function app.seed_mortality_causes()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  insert into public.mortality_causes (organization_id, label, position)
  values
    (new.id, 'Maladie',    1),
    (new.id, 'Chaleur',    2),
    (new.id, 'Predateur',  3),
    (new.id, 'Ecrasement', 4),
    (new.id, 'Inconnue',   5)
  on conflict (organization_id, label) do nothing;

  return null;
end;
$fn$;

comment on function app.seed_mortality_causes() is
  'Dote toute organisation nouvelle du jeu de causes par defaut. Elle peut '
  'ensuite l''ajuster.';

create trigger organizations_seed_mortality_causes
  after insert on public.organizations
  for each row execute function app.seed_mortality_causes();


-- Les organisations existantes n'ont pas declenche l'insertion ci-dessus :
-- on les rattrape.
insert into public.mortality_causes (organization_id, label, position)
select o.id, c.label, c.position
from public.organizations o
cross join (
  values ('Maladie', 1), ('Chaleur', 2), ('Predateur', 3),
         ('Ecrasement', 4), ('Inconnue', 5)
) as c(label, position)
on conflict (organization_id, label) do nothing;


-- Le journal d'audit suit ce vocabulaire comme le reste de
-- l'administration : changer les causes proposees change ce que l'agent
-- peut declarer.
create trigger mortality_causes_audit
  after insert or update or delete on public.mortality_causes
  for each row execute function app.record_audit();
