-- =====================================================================
-- Le cheptel se compte en deux categories : poussin, pondeuse
--
-- Voir docs/architecture/ADR-021-le-cheptel-se-compte-en-deux-categories.md
--
-- Une ferme n'elevait qu'une population. Trois chiffres devenaient donc
-- faux le jour ou des poussins entraient en base, sans que rien ne le
-- dise : le taux de ponte les mettait au denominateur, le ratio d'aliment
-- melangeait 120 g/j de pondeuse et 45 g/j de poussin, et le cout par
-- alveole imputait l'elevage aux oeufs qu'ils ne pondent pas.
--
-- CE QUE FAIT CETTE MIGRATION
--
--   1. Un type `livestock_category` : chick | layer.
--   2. Deux valeurs de plus sur `flock_event_type` : les deux cotes d'une
--      mise en ponte.
--   3. `livestock_events.category`, obligatoire.
--   4. Effectif, taux de ponte, mortalite, aliment et cout : par categorie.
--   5. `record_laying_start`, seule ecriture possible d'une mise en ponte.
--   6. L'aliment declare ce qu'il nourrit ; la depense, qui elle concerne.
--
-- LES MESSAGES LEVES PORTENT LEURS ACCENTS : ils s'affichent tels quels
-- chez le client (`user_message.dart`), comme depuis
-- `20260921100001_les_messages_du_serveur_parlent_francais`.
--
-- CE QU'ELLE NE FAIT PAS
--
--   Elle n'efface pas le cheptel existant. Une migration qui supprime des
--   evenements s'executerait aussi chez chaque futur client rejouant le
--   schema. La purge vit dans `supabase/tools/`, prend les fermes nommees
--   en argument, et ne s'execute qu'au moment de la ressaisie.
--
--   Les lignes existantes sont donc classees `layer` -- non pas parce que
--   c'est la verite, mais parce qu'une colonne `not null` exige une
--   valeur et qu'il n'en existe aucune de neutre. Ces lignes sont
--   destinees a disparaitre avec la purge.
-- =====================================================================


-- ---------------------------------------------------------------------
-- 1. La categorie
--
-- UN TYPE FIXE, PAS UNE TABLE PAR ORGANISATION. Les causes de mortalite
-- sont du vocabulaire local et n'entrent dans aucun calcul ; la categorie
-- est le denominateur du taux de ponte. La laisser configurable, c'est
-- laisser le client casser ses propres indicateurs.
-- ---------------------------------------------------------------------

create type public.livestock_category as enum (
  'chick',   -- poussin : mange, meurt, ne pond pas
  'layer'    -- pondeuse
);

comment on type public.livestock_category is
  'Categorie d''un animal. La phase poulette compte en poussin jusqu''a '
  'sa mise en ponte (ADR-021).';


-- ---------------------------------------------------------------------
-- 2. Deux valeurs de plus sur le type d'evenement
--
-- POURQUOI RECREER LE TYPE PLUTOT QUE `alter type ... add value`.
-- PostgreSQL interdit de se servir d'une valeur d'enum ajoutee dans la
-- transaction qui l'ajoute. Or `npm run test:pending` joue toutes les
-- migrations en attente ET la suite dans une seule transaction annulee :
-- un `add value` passerait la migration et ferait echouer chaque test qui
-- nomme la valeur. Un type cree dans la transaction, lui, est utilisable
-- immediatement.
--
-- LE NOM NE CHANGE PAS. L'ADR-009 l'avait garde en connaissance de cause :
-- il decrit la nature d'un mouvement de cheptel, pas l'objet qui le
-- porte. Le renommer ici ne clarifierait rien et toucherait le client
-- Dart, les tests et les outils pour un gain cosmetique.
-- ---------------------------------------------------------------------

create type public.flock_event_type_v2 as enum (
  'arrival',
  'mortality',
  'culling',
  'transfer_in',
  'transfer_out',
  -- Les deux cotes d'une mise en ponte, dans la MEME ferme. Leur somme
  -- est nulle : seule la categorie change.
  'laying_start_out',   -- les poussins qui partent
  'laying_start_in'     -- les pondeuses qui entrent
);

-- Les vues et la policy portent le type dans leur expression compilee.
-- Elles tombent d'abord et se reposent plus bas, sans quoi PostgreSQL
-- refuserait le remplacement -- et il aurait raison : c'est ce refus qui
-- empeche de casser une lecture sans s'en apercevoir.
drop view if exists public.daily_laying_rates;
drop view if exists public.farm_populations;
drop policy if exists livestock_events_insert on public.livestock_events;

-- Les trois contraintes qui nomment `event_type`. Les deux premieres
-- reviennent a l'identique, la troisieme s'elargit.
alter table public.livestock_events
  drop constraint livestock_events_initial_is_arrival,
  drop constraint livestock_events_age_is_arrival,
  drop constraint livestock_events_transfer_consistency;

alter table public.livestock_events
  alter column event_type type public.flock_event_type_v2
  using event_type::text::public.flock_event_type_v2;

drop type public.flock_event_type;
alter type public.flock_event_type_v2 rename to flock_event_type;

comment on type public.flock_event_type is
  'Nature d''un mouvement de cheptel : arrivage, mortalite, reforme, '
  'transfert, mise en ponte.';


-- ---------------------------------------------------------------------
-- 3. La categorie sur chaque evenement
--
-- AUCUNE VALEUR PAR DEFAUT, delibere. Un defaut `layer` ferait entrer en
-- base un choix que personne n'a fait, et le ferait entrer silencieusement
-- le jour ou un ecran oublierait de le poser. C'est l'appelant qui dit ce
-- qu'il compte.
-- ---------------------------------------------------------------------

alter table public.livestock_events
  add column category public.livestock_category;

update public.livestock_events
   set category = 'layer'
 where category is null;

alter table public.livestock_events
  alter column category set not null;

comment on column public.livestock_events.category is
  'Categorie de l''animal concerne. Cle de regroupement de l''effectif, '
  'du taux de ponte et de la mortalite.';

alter table public.livestock_events
  -- Revient a l'identique.
  add constraint livestock_events_initial_is_arrival
    check (not is_initial or event_type = 'arrival'),

  add constraint livestock_events_age_is_arrival
    check (
      event_type = 'arrival'
      or (breed is null and hatch_date is null)
    ),

  -- TROIS FAMILLES DE MOUVEMENTS, TROIS FORMES.
  --
  --   transfert     : un groupe, et une ferme en vis-a-vis, jamais soi.
  --   mise en ponte : un groupe, et AUCUNE ferme en vis-a-vis -- les deux
  --                   cotes sont dans la meme ferme, c'est la categorie
  --                   qui change.
  --   le reste      : ni groupe, ni vis-a-vis.
  add constraint livestock_events_pairing_consistency
    check (
      case
        when event_type in ('transfer_in', 'transfer_out') then
          transfer_group_id is not null
          and counterpart_farm_id is not null
          and counterpart_farm_id <> farm_id
        when event_type in ('laying_start_out', 'laying_start_in') then
          transfer_group_id is not null
          and counterpart_farm_id is null
        else
          transfer_group_id is null
          and counterpart_farm_id is null
      end
    ),

  -- UNE MISE EN PONTE VA DANS UN SEUL SENS. Un `laying_start_in` sur des
  -- poussins fabriquerait des poussins a partir de rien, et un
  -- `laying_start_out` sur des pondeuses les ferait disparaitre.
  add constraint livestock_events_laying_start_direction
    check (
      case event_type
        when 'laying_start_out' then category = 'chick'
        when 'laying_start_in'  then category = 'layer'
        else true
      end
    );

comment on column public.livestock_events.transfer_group_id is
  'Groupe des deux cotes d''un meme mouvement : transfert entre fermes, '
  'ou mise en ponte au sein d''une ferme.';

-- UNE MISE EN PLACE PAR CATEGORIE, et non plus une par ferme. Une ferme
-- qui declare son effectif de pondeuses puis achete des poussins a deux
-- points de depart, et ils sont tous les deux reels.
drop index if exists public.livestock_events_one_initial_per_farm;

create unique index livestock_events_one_initial_per_farm_category
  on public.livestock_events (farm_id, category)
  where is_initial;

-- L'index d'effectif porte desormais la categorie : c'est par elle que
-- chaque somme filtre.
drop index if exists public.livestock_events_farm_date_idx;

create index livestock_events_farm_category_date_idx
  on public.livestock_events (organization_id, farm_id, category, occurred_on);


-- ---------------------------------------------------------------------
-- 4. Effectif, par categorie
--
-- `farm_populations` rend UNE LIGNE PAR CATEGORIE. Ses deux appelants en
-- base -- le transfert entre fermes et l'alerte de collecte manquante --
-- doivent donc dire ce qu'ils comptent. C'est le but : tous les deux
-- lisaient un total la ou la categorie change la reponse.
-- ---------------------------------------------------------------------

create view public.farm_populations
with (security_invoker = true)
as
select
  e.organization_id,
  e.farm_id,
  e.category,
  sum(
    case e.event_type
      when 'arrival'          then  e.quantity
      when 'transfer_in'      then  e.quantity
      when 'laying_start_in'  then  e.quantity
      when 'mortality'        then -e.quantity
      when 'culling'          then -e.quantity
      when 'transfer_out'     then -e.quantity
      when 'laying_start_out' then -e.quantity
    end
  )::integer as current_count,
  max(e.occurred_on) as last_event_on,
  min(e.hatch_date) filter (where e.event_type = 'arrival') as hatch_date
from public.livestock_events e
group by e.organization_id, e.farm_id, e.category;

comment on view public.farm_populations is
  'Effectif courant par ferme ET par categorie, reconstruit depuis les '
  'evenements. Jamais stocke.';

-- Le total, pour l'ecran qui affiche les deux chiffres cote a cote sans
-- payer un second aller-retour. Les deux cotes d'une mise en ponte
-- s'annulent : le total ne bouge pas quand un poussin devient pondeuse,
-- et c'est exactement ce qu'il faut qu'il fasse.
create view public.farm_totals
with (security_invoker = true)
as
select
  e.organization_id,
  e.farm_id,
  sum(
    case e.event_type
      when 'arrival'          then  e.quantity
      when 'transfer_in'      then  e.quantity
      when 'laying_start_in'  then  e.quantity
      when 'mortality'        then -e.quantity
      when 'culling'          then -e.quantity
      when 'transfer_out'     then -e.quantity
      when 'laying_start_out' then -e.quantity
    end
  )::integer as current_count,
  max(e.occurred_on) as last_event_on
from public.livestock_events e
group by e.organization_id, e.farm_id;

comment on view public.farm_totals is
  'Effectif courant d''une ferme, toutes categories. Les deux cotes d''une '
  'mise en ponte s''annulent.';

grant select on public.farm_populations to authenticated;
grant select on public.farm_totals      to authenticated;

-- L'ancienne signature disparait : la garder a cote de la nouvelle
-- rendrait tout appel a deux arguments ambigu. Avec un defaut a `null`,
-- `farm_population_at(ferme, jour)` continue de rendre le total, comme
-- avant cette migration.
drop function if exists public.farm_population_at(uuid, date);

create or replace function public.farm_population_at(
  p_farm_id  uuid,
  p_on_date  date,
  p_category public.livestock_category default null
)
returns integer
language sql
stable
set search_path = ''
as $fn$
  select coalesce(sum(
    case e.event_type
      when 'arrival'          then  e.quantity
      when 'transfer_in'      then  e.quantity
      when 'laying_start_in'  then  e.quantity
      when 'mortality'        then -e.quantity
      when 'culling'          then -e.quantity
      when 'transfer_out'     then -e.quantity
      when 'laying_start_out' then -e.quantity
    end
  ), 0)::integer
  from public.livestock_events e
  where e.farm_id = p_farm_id
    and e.occurred_on <= p_on_date
    and (p_category is null or e.category = p_category);
$fn$;

comment on function public.farm_population_at(
  uuid, date, public.livestock_category) is
  'Effectif d''une ferme a une date, pour une categorie ou pour le total. '
  'Reconstruit depuis les evenements, jamais stocke.';

grant execute on function public.farm_population_at(
  uuid, date, public.livestock_category) to authenticated;


-- ---------------------------------------------------------------------
-- 5. Le taux de ponte ne compte que les pondeuses
--
-- `hens_present` reste `null` quand aucune pondeuse n'est declaree ce
-- jour-la, et le taux avec lui. La collecte, elle, est enregistree :
-- perdre un comptage d'oeufs reel a cause d'une saisie administrative en
-- retard serait le mauvais arbitrage (ADR-015). C'est a l'ecran de dire
-- pourquoi le taux est vide -- huitieme question du CLAUDE.md.
-- ---------------------------------------------------------------------

create view public.daily_laying_rates
with (security_invoker = true)
as
select
  c.organization_id,
  c.farm_id,
  c.collection_date,
  c.total_eggs,
  public.farm_population_at(c.farm_id, c.collection_date, 'layer')
    as hens_present,
  round(
    (c.total_eggs::numeric * 100)
      / nullif(
          public.farm_population_at(c.farm_id, c.collection_date, 'layer'),
          0
        ),
    2
  ) as laying_rate_percent
from public.egg_collections c;

comment on view public.daily_laying_rates is
  'Taux de ponte quotidien par ferme, rapporte aux PONDEUSES seules. Null '
  'si aucune n''est declaree a cette date, plutot qu''un chiffre faux.';

grant select on public.daily_laying_rates to authenticated;


-- ---------------------------------------------------------------------
-- 6. La mise en ponte
--
-- UN GESTE, JAMAIS UN AGE. Le nombre qui passe n'est pas celui qui est
-- arrive : 500 poussins a J0, 460 survivants a dix-huit semaines. Et le
-- vrai debut de ponte varie avec la race, l'alimentation et les pertes.
--
-- DEUX EVENEMENTS DANS UNE SEULE INSTRUCTION, comme le transfert entre
-- fermes : une sortie cote poussins, une entree cote pondeuses, meme
-- groupe. La somme des betes est invariante.
--
-- TROIS REFUS, ET UN SEUL EST ECRIT ICI. La date future et le mois clos
-- sont refuses par les declencheurs `livestock_events_future_date` et
-- `livestock_events_period_closed`, qui s'appliquent a toute insertion, y
-- compris celle d'une fonction `security definer`. Les reecrire ici
-- creerait deux endroits ou la regle peut diverger.
-- ---------------------------------------------------------------------

create or replace function public.record_laying_start(
  p_farm_id      uuid,
  p_quantity     integer,
  p_occurred_on  date,
  p_operation_id uuid,
  p_notes        text default null
)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_user     uuid := (select auth.uid());
  v_org      uuid;
  v_role     public.org_role;
  v_group    uuid := gen_random_uuid();
  v_present  integer;
  v_existing public.livestock_events%rowtype;
begin
  if v_user is null then
    raise exception 'authentification requise'
      using errcode = '42501';
  end if;

  if p_quantity is null or p_quantity <= 0 then
    raise exception 'la quantité mise en ponte doit être positive'
      using errcode = '22023';
  end if;

  select om.organization_id, om.role
    into v_org, v_role
  from public.organization_members om
  where om.user_id = v_user
    and om.status = 'active'
  order by om.created_at
  limit 1;

  -- LE GESTIONNAIRE SEUL. Le responsable garde arrivage, reforme et
  -- transfert ; la mise en ponte est un constat de terrain, comme la
  -- mortalite (ADR-020, ADR-021).
  if v_org is null or v_role is distinct from 'farm_operator' then
    raise exception 'ce geste n’appartient pas à votre rôle'
      using errcode = '42501';
  end if;

  if not (p_farm_id = any (app.current_user_farm_ids())) then
    raise exception 'ferme hors de votre périmètre'
      using errcode = '42501';
  end if;

  -- IDEMPOTENCE (question 2 des neuf). Un double appui n'envoie pas 460
  -- poules deux fois.
  select * into v_existing
  from public.livestock_events e
  where e.organization_id = v_org
    and e.operation_id = p_operation_id
  limit 1;

  if found then
    return jsonb_build_object(
      'group_id', v_existing.transfer_group_id,
      'created', false
    );
  end if;

  -- ON NE MET PAS EN PONTE DES POUSSINS QUI N'Y SONT PAS -- NI CE JOUR-LA,
  -- NI APRES.
  --
  -- La saisie remonte sans limite vers le passe (ADR-015), donc une mise
  -- en ponte peut etre datee d'avant des mortalites deja enregistrees.
  -- Controler le seul effectif du jour du geste laisserait l'effectif
  -- poussins passer sous zero quelques jours plus tard, et cette valeur
  -- negative se propagerait a tous les taux qui en dependent.
  --
  -- On prend donc le MINIMUM de l'effectif poussins a partir de cette
  -- date : les seules dates ou il peut baisser sont celles qui portent
  -- deja un evenement.
  select min(public.farm_population_at(p_farm_id, d.jour, 'chick'))
    into v_present
  from (
    select p_occurred_on as jour
    union
    select distinct e.occurred_on
      from public.livestock_events e
     where e.farm_id = p_farm_id
       and e.category = 'chick'
       and e.occurred_on >= p_occurred_on
  ) d;

  if coalesce(v_present, 0) < p_quantity then
    raise exception 'la ferme ne compte que % poussins disponibles à partir du %',
      coalesce(v_present, 0), to_char(p_occurred_on, 'DD/MM/YYYY')
      using errcode = '22023';
  end if;

  insert into public.livestock_events
    (organization_id, farm_id, category, event_type, quantity, occurred_on,
     transfer_group_id, notes, operation_id, created_by)
  values
    (v_org, p_farm_id, 'chick', 'laying_start_out', p_quantity, p_occurred_on,
     v_group, p_notes, p_operation_id, v_user),
    (v_org, p_farm_id, 'layer', 'laying_start_in', p_quantity, p_occurred_on,
     v_group, p_notes, gen_random_uuid(), v_user);

  return jsonb_build_object('group_id', v_group, 'created', true);
end;
$fn$;

comment on function public.record_laying_start(uuid, integer, date, uuid, text) is
  'Fait passer des poussins en pondeuses : deux evenements lies dans la '
  'meme ferme. Idempotente sur operation_id.';

revoke all on function public.record_laying_start(uuid, integer, date, uuid, text)
  from public, anon;
grant execute on function public.record_laying_start(uuid, integer, date, uuid, text)
  to authenticated;


-- ---------------------------------------------------------------------
-- 7. Politiques
--
-- LA MISE EN PONTE NE S'ECRIT PAS DIRECTEMENT. Sans ce refus, un
-- `laying_start_in` insere seul fabriquerait des pondeuses a partir de
-- rien. Les deux cotes naissent ensemble ou pas du tout, et
-- `record_laying_start` est le seul chemin qui les ecrit.
-- ---------------------------------------------------------------------

create policy livestock_events_insert on public.livestock_events
  for insert to authenticated
  with check (
    app.has_farm_access(farm_id)
    and event_type not in ('laying_start_out', 'laying_start_in')
    and (
      (
        app.has_org_role(
          organization_id,
          array['farm_manager']::public.org_role[]
        )
        and event_type <> 'mortality'
      )
      or app.has_org_role(
        organization_id,
        array['farm_operator']::public.org_role[]
      )
    )
  );

comment on policy livestock_events_insert on public.livestock_events is
  'Le gestionnaire enregistre tout, mortalite comprise ; le responsable '
  'tout sauf la mortalite. La mise en ponte passe par '
  'record_laying_start, jamais par une insertion directe.';


-- ---------------------------------------------------------------------
-- 8. Le transfert entre fermes transporte une categorie
--
-- Sans elle, des poussins envoyes d'une ferme arriveraient pondeuses de
-- l'autre cote. Le defaut `layer` garde le comportement des appelants
-- existants.
--
-- LE CONTROLE D'EFFECTIF COMPTE DESORMAIS LA CATEGORIE, et non le total :
-- sans quoi on pourrait envoyer 300 pondeuses depuis une ferme qui n'a
-- que des poussins.
-- ---------------------------------------------------------------------

drop function if exists public.record_farm_transfer(
  uuid, uuid, integer, date, uuid, text);

create or replace function public.record_farm_transfer(
  p_from_farm    uuid,
  p_to_farm      uuid,
  p_quantity     integer,
  p_occurred_on  date,
  p_operation_id uuid,
  p_notes        text default null,
  p_category     public.livestock_category default 'layer'
)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_user  uuid := (select auth.uid());
  v_org   uuid;
  v_role  public.org_role;
  v_group uuid := gen_random_uuid();
  v_present integer;
  v_existing public.livestock_events%rowtype;
begin
  if v_user is null then
    raise exception 'authentification requise'
      using errcode = '42501';
  end if;

  if p_from_farm = p_to_farm then
    raise exception 'une ferme ne se transfère pas à elle-même'
      using errcode = '22023';
  end if;

  if p_quantity is null or p_quantity <= 0 then
    raise exception 'la quantité transférée doit être positive'
      using errcode = '22023';
  end if;

  select om.organization_id, om.role
    into v_org, v_role
  from public.organization_members om
  where om.user_id = v_user
    and om.status = 'active'
  order by om.created_at
  limit 1;

  if v_org is null
     or not (v_role = any (
       array['farm_manager', 'farm_operator']::public.org_role[])) then
    raise exception 'ce geste n’appartient pas à votre rôle'
      using errcode = '42501';
  end if;

  -- ON N'ENVOIE QUE DEPUIS UNE FERME OU L'ON TRAVAILLE. La ferme qui
  -- recoit, elle, n'a qu'a etre de la meme organisation : c'est le sens
  -- meme d'un transfert, et l'exiger dans le perimetre de l'appelant
  -- rendrait impossible d'envoyer vers une ferme qu'il ne suit pas.
  if not (p_from_farm = any (app.current_user_farm_ids())) then
    raise exception 'ferme d’origine hors de votre périmètre'
      using errcode = '42501';
  end if;

  if not exists (
    select 1 from public.farms f
    where f.id = p_to_farm and f.organization_id = v_org
  ) then
    raise exception 'ferme de destination inconnue dans votre organisation'
      using errcode = '42501';
  end if;

  -- IDEMPOTENCE (question 2 des neuf). Rejouee avec le meme
  -- `operation_id` -- reseau coupe au mauvais moment, bouton touche deux
  -- fois -- la fonction rend le transfert deja enregistre au lieu d'en
  -- creer un second.
  select * into v_existing
  from public.livestock_events e
  where e.organization_id = v_org
    and e.operation_id = p_operation_id
  limit 1;

  if found then
    return jsonb_build_object(
      'transfer_group_id', v_existing.transfer_group_id,
      'created', false
    );
  end if;

  -- ON N'ENVOIE PAS PLUS DE POULES QU'IL N'Y EN A, DANS CETTE CATEGORIE.
  select coalesce(p.current_count, 0)
    into v_present
  from public.farm_populations p
  where p.farm_id = p_from_farm
    and p.category = p_category;

  if coalesce(v_present, 0) < p_quantity then
    raise exception 'la ferme d’origine ne compte que % bêtes de cette catégorie',
      coalesce(v_present, 0)
      using errcode = '22023';
  end if;

  -- LES DEUX COTES, DANS LA MEME INSTRUCTION. Une seule reussit ou
  -- aucune : c'est ce qui rend un envoi sans reception impossible.
  insert into public.livestock_events
    (organization_id, farm_id, category, event_type, quantity, occurred_on,
     transfer_group_id, counterpart_farm_id, notes, operation_id, created_by)
  values
    (v_org, p_from_farm, p_category, 'transfer_out', p_quantity, p_occurred_on,
     v_group, p_to_farm, p_notes, p_operation_id, v_user),
    (v_org, p_to_farm, p_category, 'transfer_in', p_quantity, p_occurred_on,
     v_group, p_from_farm, p_notes, gen_random_uuid(), v_user);

  return jsonb_build_object('transfer_group_id', v_group, 'created', true);
end;
$fn$;

comment on function public.record_farm_transfer(
  uuid, uuid, integer, date, uuid, text, public.livestock_category) is
  'Enregistre les deux cotes d''un transfert entre fermes sous un meme '
  'groupe, dans une categorie. Idempotente sur operation_id.';

revoke all on function public.record_farm_transfer(
  uuid, uuid, integer, date, uuid, text, public.livestock_category)
  from public, anon;
grant execute on function public.record_farm_transfer(
  uuid, uuid, integer, date, uuid, text, public.livestock_category)
  to authenticated;


-- ---------------------------------------------------------------------
-- 9. L'aliment declare ce qu'il nourrit
--
-- OBLIGATOIRE SUR TOUT ARTICLE `feed`. Un aliment sans categorie ne
-- serait imputable a aucune, et viderait de son sens le cout par alveole.
-- L'eleveur qui donne le meme sac aux deux tient deux articles : la
-- rigidite est reelle, l'alternative l'etait davantage (ADR-021).
-- ---------------------------------------------------------------------

alter table public.inventory_items
  add column livestock_category public.livestock_category;

-- Les articles d'aliment existants nourrissaient la seule population qui
-- existait.
update public.inventory_items
   set livestock_category = 'layer'
 where category = 'feed'
   and livestock_category is null;

alter table public.inventory_items
  add constraint inventory_items_feed_declares_category
    check ((category = 'feed') = (livestock_category is not null));

comment on column public.inventory_items.livestock_category is
  'Categorie nourrie par cet article. Obligatoire sur l''aliment, '
  'interdite ailleurs. La ration s''y rapporte.';

comment on column public.inventory_items.daily_ration_per_hen is
  'Ration journaliere par bete de la categorie nourrie, en unite de '
  'stock. Base de la deduction automatique d''aliment.';


-- ---------------------------------------------------------------------
-- 10. La depense, ou la categorie qu'elle concerne
--
-- NULLABLE, ET `null` VEUT DIRE COMMUNE. L'electricite, le gardien, le
-- transport ne se rattachent a aucune categorie : forcer un choix
-- obligerait le client a mentir une fois par depense.
--
-- `livestock_category` et non `category` : cette table porte deja une
-- colonne `category` qui designe la NATURE de la depense. Deux sens pour
-- un nom serait un piege pour le prochain lecteur.
--
-- AUCUNE REPARTITION N'EST STOCKEE. Une ventilation au prorata ecrite en
-- base serait un agregat au sens de l'ADR-003 : fausse des qu'une
-- mortalite est contre-passee, et invisiblement.
-- ---------------------------------------------------------------------

alter table public.expenses
  add column livestock_category public.livestock_category;

comment on column public.expenses.livestock_category is
  'Categorie a laquelle cette depense se rattache. Null = commune a la '
  'ferme, jamais repartie.';

create index expenses_livestock_category_idx
  on public.expenses (organization_id, farm_id, livestock_category, incurred_on);


-- ---------------------------------------------------------------------
-- 11. Production par periode : le taux de ponte suit
-- ---------------------------------------------------------------------

create or replace function public.production_by_period(
  p_farm_id uuid,
  p_grain   public.period_grain,
  p_from    date,
  p_to      date
)
returns table (
  period_start       date,
  period_end         date,
  total_eggs         bigint,
  trays              bigint,
  units              bigint,
  broken             bigint,
  dirty              bigint,
  collection_days    integer,
  laying_rate_percent numeric
)
language sql
stable
set search_path = ''
as $fn$
  select
    s.period_start,
    s.period_end,
    coalesce(sum(c.total_eggs), 0)::bigint as total_eggs,
    coalesce(sum(c.trays), 0)::bigint      as trays,
    coalesce(sum(c.units), 0)::bigint      as units,
    coalesce(sum(c.broken), 0)::bigint     as broken,
    coalesce(sum(c.dirty), 0)::bigint      as dirty,
    count(c.id)::integer                   as collection_days,
    -- Poules-jours de PONDEUSES. Les poussins au denominateur feraient
    -- tomber le taux de moitie sans qu'une seule pondeuse ait change.
    round(
      (coalesce(sum(c.total_eggs), 0)::numeric * 100)
        / nullif(
            sum(public.farm_population_at(
              p_farm_id, c.collection_date, 'layer')),
            0
          ),
      2
    ) as laying_rate_percent
  from app.period_series(p_grain, p_from, p_to) s
  left join public.egg_collections c
    on c.farm_id = p_farm_id
   and c.collection_date between s.period_start and s.period_end
   and c.collection_date between p_from and p_to
  group by s.period_start, s.period_end
  order by s.period_start;
$fn$;

comment on function public.production_by_period(uuid, public.period_grain, date, date) is
  'Production d''oeufs par periode. Taux de ponte = oeufs de la periode / '
  'poules-jours de PONDEUSES, jamais une moyenne de taux.';


-- ---------------------------------------------------------------------
-- 12. Cheptel par periode : par categorie, et un denominateur qui tient
--
-- LE TAUX DE MORTALITE NE SE RAPPORTE PLUS AU SEUL DEBUT DE PERIODE. Un
-- lot de poussins arrive le 5 du mois donnait un denominateur nul, donc
-- aucun taux -- precisement le mois ou la mortalite est la plus forte.
-- On divise par « effectif de debut + entrees de la periode ».
--
-- LA MEME FORMULE POUR LES DEUX CATEGORIES. Deux formules pour un meme
-- taux divergeraient a la premiere correction.
-- ---------------------------------------------------------------------

drop function if exists public.livestock_by_period(
  uuid, public.period_grain, date, date);

create or replace function public.livestock_by_period(
  p_farm_id  uuid,
  p_grain    public.period_grain,
  p_from     date,
  p_to       date,
  p_category public.livestock_category default null
)
returns table (
  period_start          date,
  period_end            date,
  arrivals              bigint,
  mortalities           bigint,
  cullings              bigint,
  transfers_in          bigint,
  transfers_out         bigint,
  laying_starts         bigint,
  closing_count         integer,
  mortality_rate_percent numeric
)
language sql
stable
set search_path = ''
as $fn$
  select
    s.period_start,
    s.period_end,
    coalesce(sum(e.quantity) filter (where e.event_type = 'arrival'), 0)::bigint,
    coalesce(sum(e.quantity) filter (where e.event_type = 'mortality'), 0)::bigint,
    coalesce(sum(e.quantity) filter (where e.event_type = 'culling'), 0)::bigint,
    coalesce(sum(e.quantity) filter (where e.event_type = 'transfer_in'), 0)::bigint,
    coalesce(sum(e.quantity) filter (where e.event_type = 'transfer_out'), 0)::bigint,
    -- Les deux cotes portent la meme quantite. On compte celui qui
    -- appartient a la categorie demandee, pour que le chiffre soit le
    -- meme quelle que soit la question posee.
    coalesce(sum(e.quantity) filter (
      where e.event_type = case
        when p_category = 'chick' then 'laying_start_out'::public.flock_event_type
        else 'laying_start_in'::public.flock_event_type
      end
    ), 0)::bigint,
    public.farm_population_at(
      p_farm_id, least(s.period_end, p_to), p_category) as closing_count,
    round(
      (coalesce(sum(e.quantity) filter (where e.event_type = 'mortality'), 0)::numeric * 100)
        / nullif(
            public.farm_population_at(
              p_farm_id, s.period_start - 1, p_category)
            + coalesce(sum(e.quantity) filter (
                where e.event_type in ('arrival', 'transfer_in', 'laying_start_in')
              ), 0),
            0
          ),
      2
    ) as mortality_rate_percent
  from app.period_series(p_grain, p_from, p_to) s
  left join public.livestock_events e
    on e.farm_id = p_farm_id
   and e.occurred_on between s.period_start and s.period_end
   and e.occurred_on between p_from and p_to
   and (p_category is null or e.category = p_category)
  group by s.period_start, s.period_end
  order by s.period_start;
$fn$;

comment on function public.livestock_by_period(
  uuid, public.period_grain, date, date, public.livestock_category) is
  'Mouvements de cheptel par periode, pour une categorie ou pour le '
  'total. Le taux de mortalite se rapporte a l''effectif de debut plus '
  'les entrees de la periode.';

grant execute on function public.livestock_by_period(
  uuid, public.period_grain, date, date, public.livestock_category)
  to authenticated;


-- ---------------------------------------------------------------------
-- 13. Aliment par periode : un ratio qui veut encore dire quelque chose
--
-- Un ratio global melangerait 120 g/j de pondeuse et 45 g/j de poussin.
-- Avec une categorie, la consommation ne retient que les articles qui la
-- nourrissent, et les poules-jours que son effectif.
-- ---------------------------------------------------------------------

drop function if exists public.feed_by_period(
  uuid, public.period_grain, date, date);

create or replace function public.feed_by_period(
  p_farm_id  uuid,
  p_grain    public.period_grain,
  p_from     date,
  p_to       date,
  p_category public.livestock_category default null
)
returns table (
  period_start       date,
  period_end         date,
  consumed           numeric,
  purchased          numeric,
  hen_days           bigint,
  per_hen_per_day    numeric
)
language sql
stable
set search_path = ''
as $fn$
  with mouvements as (
    select
      s.period_start,
      s.period_end,
      coalesce(sum(m.quantity) filter (
        where m.movement_type in ('consumption', 'loss')
      ), 0) as consumed,
      coalesce(sum(m.quantity) filter (
        where m.movement_type = 'purchase'
      ), 0) as purchased
    from app.period_series(p_grain, p_from, p_to) s
    left join public.inventory_movements m
      on m.farm_id = p_farm_id
     and m.occurred_on between s.period_start and s.period_end
     and m.occurred_on between p_from and p_to
     and exists (
       select 1 from public.inventory_items i
        where i.id = m.item_id
          and i.category = 'feed'
          and (p_category is null or i.livestock_category = p_category)
     )
    group by s.period_start, s.period_end
  ),
  -- Poules-jours : la somme des effectifs quotidiens. C'est le
  -- denominateur juste d'un ratio « par poule et par jour » quand
  -- l'effectif bouge en cours de periode.
  presence as (
    select
      s.period_start,
      sum(public.farm_population_at(
        p_farm_id, j::date, p_category))::bigint as hen_days
    from app.period_series(p_grain, p_from, p_to) s
    cross join lateral generate_series(
      greatest(s.period_start, p_from),
      least(s.period_end, p_to),
      interval '1 day'
    ) as j
    group by s.period_start
  )
  select
    m.period_start,
    m.period_end,
    m.consumed,
    m.purchased,
    p.hen_days,
    round(m.consumed / nullif(p.hen_days, 0), 4) as per_hen_per_day
  from mouvements m
  join presence p on p.period_start = m.period_start
  order by m.period_start;
$fn$;

comment on function public.feed_by_period(
  uuid, public.period_grain, date, date, public.livestock_category) is
  'Aliment consomme et achete par periode, pour une categorie ou pour le '
  'total. Le ratio se divise par les poules-jours, pas par l''effectif de '
  'fin.';

grant execute on function public.feed_by_period(
  uuid, public.period_grain, date, date, public.livestock_category)
  to authenticated;


-- ---------------------------------------------------------------------
-- 14. Cout par alveole : l'elevage sort du calcul, et s'affiche a cote
--
-- L'alveole ne porte que les depenses pondeuses et communes. Les
-- depenses poussins sortent dans `rearing_cost`, sur la MEME ligne : un
-- seul appel, donc les deux chiffres s'affichent toujours ensemble.
--
-- TODO(PRODUCTION): le cout d'elevage n'est pas amorti. Comptablement, il
-- devrait etre transfere aux pondeuses a la mise en ponte puis amorti sur
-- le cycle de ponte. Le produit n'a pas de comptabilite d'amortissement ;
-- voir docs/architecture/ADR-021-le-cheptel-se-compte-en-deux-categories.md,
-- section « Le cout d'elevage n'est pas amorti ».
-- ---------------------------------------------------------------------

drop function if exists public.production_cost_by_period(
  uuid, public.period_grain, date, date);

create or replace function public.production_cost_by_period(
  p_farm_id uuid,
  p_grain   public.period_grain,
  p_from    date,
  p_to      date
)
returns table (
  period_start   date,
  period_end     date,
  currency       public.currency_code,
  expenses       numeric,
  rearing_cost   numeric,
  total_eggs     bigint,
  trays_produced numeric,
  cost_per_tray  numeric
)
language sql
stable
set search_path = ''
as $fn$
  select
    f.period_start,
    f.period_end,
    f.currency,
    f.expenses,
    r.rearing_cost,
    p.total_eggs,
    round(p.total_eggs::numeric / 30, 2) as trays_produced,
    -- Null, et non zero, quand rien n'a ete produit : un cout par alveole
    -- de zero laisserait croire a une production gratuite.
    round(
      (f.expenses - r.rearing_cost)
        / nullif(p.total_eggs::numeric / 30, 0),
      2
    ) as cost_per_tray
  from public.finance_by_period(p_farm_id, p_grain, p_from, p_to) f
  join public.production_by_period(p_farm_id, p_grain, p_from, p_to) p
    on p.period_start = f.period_start
  cross join lateral (
    select coalesce(sum(x.amount), 0) as rearing_cost
    from public.expenses x
    where x.farm_id = p_farm_id
      and x.currency = f.currency
      and x.status = 'confirmed'
      and x.livestock_category = 'chick'
      and x.incurred_on between greatest(f.period_start, p_from)
                            and least(f.period_end, p_to)
  ) r
  order by f.period_start, f.currency;
$fn$;

comment on function public.production_cost_by_period(
  uuid, public.period_grain, date, date) is
  'Cout par alveole de 30 oeufs, depenses pondeuses et communes '
  'seulement. Le cout d''elevage des poussins sort a cote, jamais fondu '
  'dedans.';

grant execute on function public.production_cost_by_period(
  uuid, public.period_grain, date, date) to authenticated;


-- ---------------------------------------------------------------------
-- 15. L'alerte de collecte manquante ne reclame que des pondeuses
--
-- `farm_populations` rend desormais une ligne par categorie. Laissee
-- telle quelle, la jointure reclamerait une collecte a une ferme qui
-- n'eleve que des poussins -- tous les jours, pour des oeufs qu'aucune
-- bete ne peut pondre.
--
-- La fonction est reecrite en entier : PostgreSQL ne sait pas remplacer
-- une seule jointure dans un corps. Seul ce bloc change.
-- ---------------------------------------------------------------------

create or replace function public.refresh_notifications()
returns integer
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_user     uuid := (select auth.uid());
  v_org      uuid;
  v_role     public.org_role;
  v_today    date;
  v_due      integer;
  v_farms    uuid[];
  v_created  integer := 0;
  v_batch    integer;
begin
  if v_user is null then
    raise exception 'authentification requise'
      using errcode = '42501';
  end if;

  select om.organization_id, om.role
    into v_org, v_role
  from public.organization_members om
  where om.user_id = v_user
    and om.status = 'active'
  order by om.created_at
  limit 1;

  -- Ni membre actif, ni perimetre : rien a signaler. L'equipe plateforme
  -- passe par ici sans rien recevoir, et c'est la frontiere de l'ADR-004.
  if v_org is null then
    return 0;
  end if;

  select (now() at time zone o.timezone)::date, o.receivable_due_days
    into v_today, v_due
  from public.organizations o
  where o.id = v_org;

  v_farms := app.current_user_farm_ids();

  if cardinality(v_farms) = 0 then
    return 0;
  end if;

  -- --- Rupture de stock ------------------------------------------------
  -- Un article sans seuil n'alerte pas : `reorder_threshold` a `null`
  -- signifie explicitement « ne me previens pas pour celui-la ».
  if app.notification_enabled(v_user, v_org, 'inventory_low', 'in_app', v_role)
  then
    insert into public.notifications
      (organization_id, farm_id, user_id, kind, subject_id, occurred_on,
       title, body)
    select
      i.organization_id,
      i.farm_id,
      v_user,
      'inventory_low',
      i.id,
      v_today,
      'Stock bas : ' || i.name,
      'Il reste ' || trim(to_char(coalesce(l.current_quantity, 0), 'FM999999990.###'))
        || ' ' || i.unit || ' sur un seuil de '
        || trim(to_char(i.reorder_threshold, 'FM999999990.###'))
        || ' ' || i.unit || ' a ' || f.name || '.'
    from public.inventory_items i
    join public.farms f on f.id = i.farm_id
    left join public.inventory_levels l
      on l.item_id = i.id and l.farm_id = i.farm_id
    where i.organization_id = v_org
      and i.farm_id = any (v_farms)
      and i.is_active
      and i.reorder_threshold is not null
      and coalesce(l.current_quantity, 0) <= i.reorder_threshold
      and not exists (
        select 1
        from public.notifications n
        where n.user_id = v_user
          and n.kind = 'inventory_low'
          and n.subject_id = i.id
          and n.read_at is null
      )
    on conflict on constraint notifications_once do nothing;

    get diagnostics v_batch = row_count;
    v_created := v_created + v_batch;
  end if;

  -- --- Creance en retard -----------------------------------------------
  if app.notification_enabled(v_user, v_org, 'receivable_overdue', 'in_app',
                              v_role)
  then
    insert into public.notifications
      (organization_id, farm_id, user_id, kind, subject_id, occurred_on,
       title, body)
    select
      b.organization_id,
      b.farm_id,
      v_user,
      'receivable_overdue',
      b.sale_id,
      v_today,
      'Creance en retard : ' || coalesce(b.customer_name, 'client sans nom'),
      trim(to_char(b.outstanding_amount, 'FM999999999990.00')) || ' '
        || b.currency::text || ' restent dus depuis la vente du '
        || to_char(b.occurred_on, 'DD/MM/YYYY') || '.'
    from public.sale_balances b
    where b.organization_id = v_org
      and b.farm_id = any (v_farms)
      and b.outstanding_amount > 0
      and b.occurred_on <= v_today - v_due
      and not exists (
        select 1
        from public.notifications n
        where n.user_id = v_user
          and n.kind = 'receivable_overdue'
          and n.subject_id = b.sale_id
          and n.read_at is null
      )
    on conflict on constraint notifications_once do nothing;

    get diagnostics v_batch = row_count;
    v_created := v_created + v_batch;
  end if;

  -- --- Collecte non saisie ---------------------------------------------
  --
  -- SEPT JOURS EN ARRIERE, PAS UN SEUL. Un agent qui revient apres trois
  -- jours d'absence doit voir les trois trous, pas seulement celui d'hier.
  --
  -- LE JOUR EN COURS EST EXCLU. La collecte se fait quand l'agent ramasse,
  -- sans contrainte d'horaire : signaler l'absence a onze heures du matin
  -- reprocherait un retard qui n'en est pas un.
  --
  -- UNE FERME SANS PONDEUSE NE PRODUIT PAS D'OEUFS. Le filtre porte sur
  -- la categorie `layer` et non sur le total : une ferme qui n'eleve que
  -- des poussins reclamerait sinon une collecte tous les jours, pour des
  -- oeufs qu'aucune bete ne peut pondre (ADR-021).
  if app.notification_enabled(v_user, v_org, 'collection_missing', 'in_app',
                              v_role)
  then
    insert into public.notifications
      (organization_id, farm_id, user_id, kind, subject_id, occurred_on,
       title, body)
    select
      f.organization_id,
      f.id,
      v_user,
      'collection_missing',
      f.id,
      jour::date,
      'Collecte non saisie a ' || f.name,
      'Aucune collecte n a ete enregistree pour la journee du '
        || to_char(jour::date, 'DD/MM/YYYY') || '.'
    from public.farms f
    join public.farm_populations p
      on p.farm_id = f.id
     and p.category = 'layer'
     and p.current_count > 0
    cross join lateral generate_series(v_today - 7, v_today - 1,
                                       interval '1 day') as jour
    where f.organization_id = v_org
      and f.id = any (v_farms)
      and not exists (
        select 1
        from public.egg_collections c
        where c.farm_id = f.id
          and c.collection_date = jour::date
      )
      and not exists (
        select 1
        from public.notifications n
        where n.user_id = v_user
          and n.kind = 'collection_missing'
          and n.subject_id = f.id
          and n.occurred_on = jour::date
      )
    on conflict on constraint notifications_once do nothing;

    get diagnostics v_batch = row_count;
    v_created := v_created + v_batch;
  end if;

  return v_created;
end;
$fn$;

comment on function public.refresh_notifications() is
  'Produit les alertes manquantes pour l''appelant seul, et retourne le '
  'nombre creees. Idempotente : rejouee, elle ne cree rien.';
