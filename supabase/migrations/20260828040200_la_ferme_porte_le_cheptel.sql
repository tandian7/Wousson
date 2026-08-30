-- =====================================================================
-- La ferme porte le cheptel : ni lot, ni batiment
--
-- Voir docs/architecture/ADR-009-la-ferme-porte-le-cheptel.md.
--
-- Le modele empilait organisation -> ferme -> batiment -> lot. Le lot
-- portait l'effectif, les mortalites et la collecte. Ce niveau ne
-- correspond pas a la facon dont une ferme avicole se tient : l'eleveur
-- compte ses poules et ses oeufs a l'echelle de SA FERME.
--
-- CE QUE FAIT CETTE MIGRATION
--
--   1. `flock_events` devient `livestock_events`, rattache a la ferme.
--      La colonne `flock_id` disparait ; la ferme etait deja portee.
--   2. `egg_collections` perd `flock_id`. La regle « une par jour »
--      devient `unique (farm_id, collection_date)`.
--   3. Les tables `flocks` et `houses` disparaissent.
--   4. Les vues et fonctions d'effectif changent de cle de regroupement.
--   5. L'age du cheptel se deplace du lot vers l'arrivage.
--
-- DONNEES
--
--   Les evenements et les collectes SONT CONSERVES : ils portent deja
--   `farm_id`. On ne perd que le rattachement au lot, qui n'a plus de
--   sens. Une ferme qui avait deux lots voit ses evenements fusionner,
--   ce qui est exactement l'effectif de la ferme.
--
--   UN CAS EST IMPOSSIBLE A CONSERVER : deux collectes du meme jour sur
--   deux lots de la meme ferme. La nouvelle contrainte n'en autorise
--   qu'une. On les ADDITIONNE plutot que d'en supprimer une -- perdre des
--   oeufs deja comptes serait pire que tout. La somme est ce que l'agent
--   aurait saisi s'il n'avait eu qu'un seul compteur.
-- =====================================================================


-- ---------------------------------------------------------------------
-- 1. Les collectes fusionnent par ferme et par jour
--
-- AVANT de toucher aux contraintes : on ne peut pas poser
-- `unique (farm_id, collection_date)` sur des lignes qui la violent.
-- ---------------------------------------------------------------------

-- On garde la plus ancienne collecte de chaque couple (ferme, jour) et on
-- lui ajoute les quantites des autres. `total_eggs` est genere, il suit.
with ranked as (
  select
    id,
    farm_id,
    collection_date,
    row_number() over (
      partition by farm_id, collection_date
      order by collected_at, id
    ) as rang
  from public.egg_collections
),
survivants as (
  select id, farm_id, collection_date from ranked where rang = 1
),
appoints as (
  select
    s.id as cible,
    sum(c.trays)  as trays,
    sum(c.units)  as units,
    sum(c.broken) as broken,
    sum(c.dirty)  as dirty
  from ranked r
  join public.egg_collections c on c.id = r.id
  join survivants s
    on s.farm_id = r.farm_id
   and s.collection_date = r.collection_date
  where r.rang > 1
  group by s.id
)
update public.egg_collections c
   set trays  = c.trays  + a.trays,
       units  = c.units  + a.units,
       broken = c.broken + a.broken,
       dirty  = c.dirty  + a.dirty,
       notes  = coalesce(c.notes || ' | ', '')
                || 'Fusion ADR-009 : collectes de plusieurs lots additionnees.'
  from appoints a
 where c.id = a.cible;

-- Les lignes absorbees disparaissent.
delete from public.egg_collections c
 where exists (
   select 1
     from public.egg_collections autre
    where autre.farm_id = c.farm_id
      and autre.collection_date = c.collection_date
      and (autre.collected_at, autre.id) < (c.collected_at, c.id)
 );


-- ---------------------------------------------------------------------
-- 2. Les vues d'effectif tombent d'abord
--
-- Elles referencent `flock_id` des deux cotes. PostgreSQL refuse de
-- supprimer une colonne dont une vue depend -- et il a raison : c'est ce
-- refus qui empeche de casser une lecture sans s'en apercevoir.
--
-- Elles sont reconstruites en section 5, groupees par ferme.
-- ---------------------------------------------------------------------

drop view if exists public.daily_laying_rates;
drop view if exists public.flock_populations;
drop function if exists public.flock_population_at(uuid, date);


-- ---------------------------------------------------------------------
-- 3. Les evenements de cheptel se rattachent a la ferme
--
-- Renommage plutot que nouvelle table : les evenements existants sont la
-- source de verite de l'effectif (ADR-003). Les recreer les perdrait.
-- ---------------------------------------------------------------------

alter table public.flock_events rename to livestock_events;

-- Les politiques suivent la table. On les retire pour les reposer sous
-- leur nom definitif : une policy nommee `flock_events_insert` sur une
-- table `livestock_events` serait un piege pour le prochain lecteur.
drop policy if exists flock_events_select on public.livestock_events;
drop policy if exists flock_events_insert on public.livestock_events;

alter table public.livestock_events
  drop constraint flock_events_flock_fkey,
  drop constraint flock_events_counterpart_fkey,
  drop constraint flock_events_transfer_consistency;

drop index if exists public.flock_events_one_initial_per_flock;
drop index if exists public.flock_events_flock_date_idx;
drop index if exists public.flock_events_farm_date_idx;
drop index if exists public.flock_events_transfer_group_idx;

-- L'age du cheptel vivait sur le lot. Il se deplace sur l'arrivage, qui
-- est deja l'evenement fondateur au sens de l'ADR-003.
alter table public.livestock_events
  add column breed      text,
  add column hatch_date date;

-- Reprise depuis les lots avant qu'ils ne disparaissent.
update public.livestock_events e
   set breed      = f.breed,
       hatch_date = f.hatch_date
  from public.flocks f
 where f.id = e.flock_id
   and e.event_type = 'arrival';

-- La contrepartie d'un transfert designe desormais une FERME.
alter table public.livestock_events
  rename column counterpart_flock_id to counterpart_farm_id;

update public.livestock_events e
   set counterpart_farm_id = f.farm_id
  from public.flocks f
 where f.id = e.counterpart_farm_id;

alter table public.livestock_events
  drop column flock_id;

alter table public.livestock_events
  rename constraint flock_events_operation_unique
     to livestock_events_operation_unique;

alter table public.livestock_events
  rename constraint flock_events_initial_is_arrival
     to livestock_events_initial_is_arrival;

alter table public.livestock_events
  -- Deux colonnes : la ferme et son organisation designent la meme
  -- realite. Le troisieme niveau qui exigeait une cle a trois colonnes
  -- n'existe plus.
  add constraint livestock_events_farm_fkey
    foreign key (farm_id, organization_id)
    references public.farms (id, organization_id) on delete restrict,

  -- La ferme en vis-a-vis d'un transfert peut etre une AUTRE ferme de la
  -- meme organisation : deux colonnes, et jamais la ferme elle-meme.
  add constraint livestock_events_counterpart_fkey
    foreign key (counterpart_farm_id, organization_id)
    references public.farms (id, organization_id) on delete restrict,

  add constraint livestock_events_transfer_consistency
    check (
      (event_type in ('transfer_in', 'transfer_out')
        and transfer_group_id is not null
        and counterpart_farm_id is not null
        and counterpart_farm_id <> farm_id)
      or (event_type not in ('transfer_in', 'transfer_out')
        and transfer_group_id is null
        and counterpart_farm_id is null)
    ),

  -- `hatch_date` et `breed` ne decrivent que des poules qui arrivent.
  add constraint livestock_events_age_is_arrival
    check (
      event_type = 'arrival'
      or (breed is null and hatch_date is null)
    );

-- UNE SEULE MISE EN PLACE PAR FERME, et il faut d'abord y arriver.
--
-- Chaque lot portait la sienne. Une ferme qui conduisait deux lots en a
-- donc deux, et l'index les refuserait.
--
-- ON NE SUPPRIME RIEN : l'effectif est la somme de ces arrivages, en
-- retirer un ferait disparaitre des poules bien reelles. On DERETROGRADE
-- les suivants en arrivages ordinaires -- un renfort, ce qu'ils sont
-- desormais du point de vue de la ferme. La somme est inchangee ; seul le
-- marqueur « c'est le point de depart » ne subsiste que sur le premier.
update public.livestock_events e
   set is_initial = false
 where e.is_initial
   and exists (
     select 1
       from public.livestock_events autre
      where autre.farm_id = e.farm_id
        and autre.is_initial
        and (autre.occurred_on, autre.id) < (e.occurred_on, e.id)
   );

create unique index livestock_events_one_initial_per_farm
  on public.livestock_events (farm_id)
  where is_initial;

create index livestock_events_farm_date_idx
  on public.livestock_events (organization_id, farm_id, occurred_on);

create index livestock_events_transfer_group_idx
  on public.livestock_events (transfer_group_id)
  where transfer_group_id is not null;

comment on table public.livestock_events is
  'Source de verite du cheptel d''une ferme. Aucune ligne n''est modifiee : on contre-passe.';
comment on column public.livestock_events.operation_id is
  'Cle d''idempotence generee par le client. Unique par organisation.';
comment on column public.livestock_events.reverses_event_id is
  'Evenement annule par celui-ci. Une correction laisse toujours une trace.';
comment on column public.livestock_events.hatch_date is
  'Eclosion des poules de cet arrivage. Donne l''age du cheptel, qui interprete le taux de ponte.';


-- ---------------------------------------------------------------------
-- 4. La collecte se rattache a la ferme
-- ---------------------------------------------------------------------

alter table public.egg_collections
  drop constraint egg_collections_flock_fkey,
  drop constraint egg_collections_one_per_day;

drop index if exists public.egg_collections_flock_date_idx;

alter table public.egg_collections
  drop column flock_id;

alter table public.egg_collections
  add constraint egg_collections_farm_fkey
    foreign key (farm_id, organization_id)
    references public.farms (id, organization_id) on delete restrict,

  -- Une collecte par jour et par ferme.
  --
  -- Regle metier, pas dedoublonnage : deux saisies le meme jour sont deux
  -- comptages concurrents, donc un conflit a arbitrer. Le vrai rejeu,
  -- lui, est absorbe par `operation_id`.
  add constraint egg_collections_one_per_day
    unique (farm_id, collection_date);

comment on table public.egg_collections is
  'Collecte d''oeufs. Une par jour et par ferme, sans contrainte d''horaire, saisie en alveoles de 30 plus les unites.';
comment on constraint egg_collections_one_per_day on public.egg_collections is
  'Regle metier, pas dedoublonnage : deux saisies le meme jour sont un conflit a arbitrer.';


-- ---------------------------------------------------------------------
-- 5. Effectif reconstruit, par ferme
-- ---------------------------------------------------------------------

-- `security_invoker` : la vue s'execute avec les droits de l'appelant,
-- donc les politiques RLS de livestock_events s'appliquent. Sans cette
-- option, une vue contournerait l'isolation multi-tenant.
create view public.farm_populations
with (security_invoker = true)
as
select
  e.organization_id,
  e.farm_id,
  sum(
    case e.event_type
      when 'arrival'      then  e.quantity
      when 'transfer_in'  then  e.quantity
      when 'mortality'    then -e.quantity
      when 'culling'      then -e.quantity
      when 'transfer_out' then -e.quantity
    end
  )::integer as current_count,
  max(e.occurred_on) as last_event_on,
  -- Age du cheptel : l'eclosion de la mise en place initiale. Un taux de
  -- ponte ne s'interprete qu'a un age donne.
  min(e.hatch_date) filter (where e.event_type = 'arrival') as hatch_date
from public.livestock_events e
group by e.organization_id, e.farm_id;

comment on view public.farm_populations is
  'Effectif courant par ferme, reconstruit depuis les evenements. Jamais stocke.';

-- Effectif a une date donnee. Permet de repondre a « quel etait l'effectif
-- le 14 mars », ce qu'un compteur ne permet pas.
--
-- `stable` et NON `security definer` : la fonction lit avec les droits de
-- l'appelant, donc RLS s'applique. Une fonction d'effectif en `definer`
-- serait un tunnel a travers l'isolation multi-tenant.
create or replace function public.farm_population_at(
  p_farm_id uuid,
  p_on_date date
)
returns integer
language sql
stable
set search_path = ''
as $fn$
  select coalesce(sum(
    case e.event_type
      when 'arrival'      then  e.quantity
      when 'transfer_in'  then  e.quantity
      when 'mortality'    then -e.quantity
      when 'culling'      then -e.quantity
      when 'transfer_out' then -e.quantity
    end
  ), 0)::integer
  from public.livestock_events e
  where e.farm_id = p_farm_id
    and e.occurred_on <= p_on_date;
$fn$;

comment on function public.farm_population_at(uuid, date) is
  'Effectif d''une ferme a une date. Reconstruit depuis les evenements, jamais stocke.';

create view public.daily_laying_rates
with (security_invoker = true)
as
select
  c.organization_id,
  c.farm_id,
  c.collection_date,
  c.total_eggs,
  public.farm_population_at(c.farm_id, c.collection_date) as hens_present,
  round(
    (c.total_eggs::numeric * 100)
      / nullif(public.farm_population_at(c.farm_id, c.collection_date), 0),
    2
  ) as laying_rate_percent
from public.egg_collections c;

comment on view public.daily_laying_rates is
  'Taux de ponte quotidien par ferme. Null si l''effectif reconstruit est nul, plutot qu''une division par zero.';


-- ---------------------------------------------------------------------
-- 6. Le stock et les ventes ne s'imputent plus a un lot
--
-- Ces deux colonnes etaient nullables et servaient a rattacher une sortie
-- d'aliment ou une vente de poules a un lot precis. La ferme les porte
-- deja, et c'est desormais la seule maille.
-- ---------------------------------------------------------------------

alter table public.inventory_movements
  drop constraint inventory_movements_flock_fkey;
drop index if exists public.inventory_movements_flock_idx;
alter table public.inventory_movements drop column flock_id;

alter table public.sales
  drop constraint sales_flock_fkey;
drop index if exists public.sales_flock_idx;
alter table public.sales drop column flock_id;


-- ---------------------------------------------------------------------
-- 7. Les lots et les batiments disparaissent
-- ---------------------------------------------------------------------

drop policy if exists flocks_select on public.flocks;
drop policy if exists flocks_insert on public.flocks;
drop policy if exists flocks_update on public.flocks;
drop policy if exists houses_select on public.houses;
drop policy if exists houses_insert on public.houses;
drop policy if exists houses_update on public.houses;

drop table if exists public.flocks;
drop table if exists public.houses;

-- L'enum garde son nom historique : il decrit la nature d'un mouvement de
-- cheptel, pas l'objet qui le porte. Le renommer casserait les colonnes
-- qui le referencent sans rien clarifier.
comment on type public.flock_event_type is
  'Nature d''un mouvement de cheptel : arrivage, mortalite, reforme, transfert.';


-- ---------------------------------------------------------------------
-- 8. Politiques RLS
--
-- Memes regles qu'avant, sur la nouvelle table. La separation des roles
-- de la migration 20260827192410 est reprise telle quelle : elle portait
-- sur `event_type`, pas sur le lot.
-- ---------------------------------------------------------------------

create policy livestock_events_select on public.livestock_events
  for select to authenticated
  using (app.has_farm_access(farm_id));

-- Deux gestes, deux roles :
--   mortalite                        agent terrain, et lui seul
--   arrivage, reforme, transferts    responsable, et lui seul
--
-- La condition sur `event_type` porte la separation : un role ne peut pas
-- ecrire le type de l'autre, meme en forgeant la requete.
create policy livestock_events_insert on public.livestock_events
  for insert to authenticated
  with check (
    app.has_farm_access(farm_id)
    and (
      (
        app.has_org_role(
          organization_id,
          array['farm_manager']::public.org_role[]
        )
        and event_type <> 'mortality'
      )
      or
      (
        app.has_org_role(
          organization_id,
          array['field_agent']::public.org_role[]
        )
        and event_type = 'mortality'
      )
    )
  );

-- Aucune policy de modification ni de suppression, delibere. Un evenement
-- errone s'annule par un evenement inverse portant `reverses_event_id`.
-- La regle de l'ADR-003 n'est pas une convention d'equipe : le SGBD
-- l'impose.
