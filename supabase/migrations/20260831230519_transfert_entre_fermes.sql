-- =====================================================================
-- Un transfert entre fermes s'enregistre en une fois, ou pas du tout
--
-- CE N'ETAIT PAS UNE FONCTIONNALITE INCOMPLETE, C'ETAIT UNE PORTE MURE.
-- `livestock_events_transfer_consistency` exige `transfer_group_id` ET
-- `counterpart_farm_id` sur tout transfert. L'application n'ecrivait ni
-- l'un ni l'autre : toute tentative repartait en 23514. L'ecran proposait
-- le geste, la feuille se remplissait, et l'enregistrement echouait.
--
-- UN TRANSFERT EST DEUX EVENEMENTS DANS DEUX FERMES. Les saisir
-- separement, c'est accepter qu'un envoi jamais recu reste invisible :
-- l'effectif de l'organisation baisse sans que personne puisse dire ou
-- sont passees les poules. Ici les deux cotes naissent ensemble, portent
-- le meme `transfer_group_id`, et se designent l'un l'autre.
--
-- POURQUOI UNE FONCTION ET NON DEUX INSERTIONS. La policy d'insertion
-- exige `app.has_farm_access(farm_id)` : celui qui envoie n'a pas
-- forcement acces a la ferme qui recoit, et devrait pourtant l'inscrire.
-- Une fonction `security definer` est la seule facon d'ecrire les deux
-- cotes sans ouvrir l'ecriture croisee a tout le monde -- et elle verifie
-- elle-meme ce que la policy verifiait.
-- =====================================================================

create or replace function public.record_farm_transfer(
  p_from_farm    uuid,
  p_to_farm      uuid,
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
    raise exception 'une ferme ne se transfere pas a elle-meme'
      using errcode = '22023';
  end if;

  if p_quantity is null or p_quantity <= 0 then
    raise exception 'la quantite transferee doit etre positive'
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
    raise exception 'ce geste n appartient pas a votre role'
      using errcode = '42501';
  end if;

  -- ON N'ENVOIE QUE DEPUIS UNE FERME OU L'ON TRAVAILLE. La ferme qui
  -- recoit, elle, n'a qu'a etre de la meme organisation : c'est le sens
  -- meme d'un transfert, et l'exiger dans le perimetre de l'appelant
  -- rendrait impossible d'envoyer vers une ferme qu'il ne suit pas.
  if not (p_from_farm = any (app.current_user_farm_ids())) then
    raise exception 'ferme d origine hors de votre perimetre'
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
  -- creer un second. Sans cela, une poignee de poules serait comptee
  -- deux fois dans les deux fermes.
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

  -- ON N'ENVOIE PAS PLUS DE POULES QU'IL N'Y EN A. Sans ce controle,
  -- l'effectif de la ferme d'origine passerait sous zero -- ce qui n'a
  -- aucun sens et se propagerait a tous les taux qui en dependent.
  select coalesce(p.current_count, 0)
    into v_present
  from public.farm_populations p
  where p.farm_id = p_from_farm;

  if coalesce(v_present, 0) < p_quantity then
    raise exception 'la ferme d origine ne compte que % poules',
      coalesce(v_present, 0)
      using errcode = '22023';
  end if;

  -- LES DEUX COTES, DANS LA MEME INSTRUCTION. Une seule reussit ou
  -- aucune : c'est ce qui rend un envoi sans reception impossible.
  insert into public.livestock_events
    (organization_id, farm_id, event_type, quantity, occurred_on,
     transfer_group_id, counterpart_farm_id, notes, operation_id, created_by)
  values
    (v_org, p_from_farm, 'transfer_out', p_quantity, p_occurred_on,
     v_group, p_to_farm, p_notes, p_operation_id, v_user),
    (v_org, p_to_farm, 'transfer_in', p_quantity, p_occurred_on,
     v_group, p_from_farm, p_notes, gen_random_uuid(), v_user);

  return jsonb_build_object('transfer_group_id', v_group, 'created', true);
end;
$fn$;

comment on function public.record_farm_transfer(
  uuid, uuid, integer, date, uuid, text) is
  'Enregistre les deux cotes d''un transfert entre fermes sous un meme '
  'groupe. Idempotente sur operation_id.';

revoke all on function public.record_farm_transfer(
  uuid, uuid, integer, date, uuid, text) from public, anon;
grant execute on function public.record_farm_transfer(
  uuid, uuid, integer, date, uuid, text) to authenticated;


-- ---------------------------------------------------------------------
-- Le retrouver
--
-- L'index disparu avec les lots (ADR-009) n'avait pas ete refait. Sans
-- lui, retrouver le vis-a-vis d'un transfert balaie toute la table.
-- ---------------------------------------------------------------------
create index if not exists livestock_events_transfer_group_idx
  on public.livestock_events (transfer_group_id)
  where transfer_group_id is not null;


-- ---------------------------------------------------------------------
-- Supprimer une ferme qui a transfere
--
-- DEFAUT REVELE PAR LES TESTS CI-DESSUS, et qui n'existait pas avant eux
-- faute d'un seul transfert en base : `counterpart_farm_id` porte une cle
-- etrangere `on delete restrict`. Une ferme ayant envoye ou recu des
-- poules ne pouvait plus etre supprimee -- la fonction repartait en
-- violation de cle, apres avoir deja vide la moitie des tables.
--
-- LE COTE SURVIVANT DEVIENT UN ARRIVAGE, il ne disparait pas. Les poules
-- recues sont bien la : effacer l'evenement ferait fondre l'effectif
-- d'une ferme qui n'a rien demande. On perd d'ou elles viennent -- la
-- ferme d'origine est effacee, il n'y a plus d'ou -- on ne perd pas
-- combien elles sont.
--
-- L'INVERSE, UN `transfer_out` DONT LA DESTINATION DISPARAIT, s'efface :
-- il decrit un depart vers un lieu qui n'existe plus, et le garder ferait
-- baisser un effectif au profit de personne.
-- ---------------------------------------------------------------------
create or replace function app.purge_farm_contents(p_farm_id uuid)
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
begin
  -- Les entrees venues de la ferme qui part : elles restent, sous forme
  -- d'arrivage sans provenance.
  update public.livestock_events
     set event_type = 'arrival',
         transfer_group_id = null,
         counterpart_farm_id = null,
         notes = coalesce(notes || ' ', '')
                 || '(ferme d''origine supprimee)'
   where counterpart_farm_id = p_farm_id
     and event_type = 'transfer_in';

  -- Les sorties vers la ferme qui part : elles s'effacent avec elle.
  delete from public.livestock_events
   where counterpart_farm_id = p_farm_id
     and event_type = 'transfer_out';

  delete from public.payments p
    using public.sales s
    where p.sale_id = s.id and s.farm_id = p_farm_id;

  delete from public.sales where farm_id = p_farm_id;
  delete from public.expenses where farm_id = p_farm_id;
  delete from public.inventory_movements where farm_id = p_farm_id;
  delete from public.inventory_items where farm_id = p_farm_id;
  delete from public.egg_collections where farm_id = p_farm_id;
  delete from public.livestock_events where farm_id = p_farm_id;
end;
$fn$;
