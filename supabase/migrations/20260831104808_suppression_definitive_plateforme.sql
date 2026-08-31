-- =====================================================================
-- Suppression definitive d'une ferme ou d'une organisation.
--
-- RESERVEE A L'EQUIPE WOUSSON. Aucun role client n'y a acces : ni un
-- responsable, ni un gestionnaire, ni un agent. Le controle est fait par
-- la fonction, pas par l'interface.
--
-- POURQUOI CES FONCTIONS EXISTENT ALORS QUE LE PRODUIT NE SUPPRIME RIEN.
-- La regle « rien ne se supprime » protege les saisies d'une exploitation
-- vivante : une erreur se corrige, un membre se desactive, une ferme se
-- ferme. Elle ne dit rien du cas ou l'objet lui-meme n'aurait jamais du
-- exister -- un client de test, une organisation creee deux fois, une
-- demande d'effacement. Fermer ces objets les laisserait dans la console
-- pour toujours.
--
-- LES CLES ETRANGERES DISENT NON. La plupart des enfants d'une ferme sont
-- en `on delete restrict` : PostgreSQL refuse de supprimer une ferme qui
-- porte des collectes. C'est voulu, et ces fonctions ne le contournent
-- pas par une contrainte differee : elles vident les enfants dans l'ordre
-- des dependances, explicitement. Ce qui se supprime est donc ecrit ici,
-- ligne par ligne, et se relit.
--
-- LA TRACE SURVIT. `audit_log.organization_id` est en `on delete set
-- null` et `farm_id` ne porte aucune cle etrangere : l'entree ecrite
-- avant la suppression reste lisible apres. On sait qui a supprime quoi,
-- et quand, meme quand l'objet n'existe plus.
-- =====================================================================


-- ---------------------------------------------------------------------
-- app.purge_farm_contents
--
-- Vide une ferme sans la supprimer. Isole ici parce que les deux
-- fonctions publiques en ont besoin, et qu'un ordre de suppression
-- duplique finit toujours par diverger.
--
-- L'ORDRE N'EST PAS ARBITRAIRE. Il suit le graphe reel des cles
-- etrangeres, releve sur la base :
--
--   payments            -> sales               (restrict)
--   sales               -> farms               (restrict)
--   expenses            -> inventory_movements (restrict), farms
--   inventory_movements -> inventory_items     (restrict), farms
--   inventory_items     -> farms               (restrict)
--   egg_collections     -> farms               (restrict)
--   livestock_events    -> farms               (restrict)
--
-- `attachments` suit ses parents en cascade, `farm_members` et
-- `invitations` suivent la ferme.
-- ---------------------------------------------------------------------
create or replace function app.purge_farm_contents(p_farm_id uuid)
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
begin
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

comment on function app.purge_farm_contents(uuid) is
  'Vide les enregistrements d''une ferme dans l''ordre des dependances. Usage interne.';

revoke all on function app.purge_farm_contents(uuid) from public;


-- ---------------------------------------------------------------------
-- public.delete_farm
--
-- Supprime definitivement une ferme et tout ce qu'elle porte.
--
-- LE NOM EST EXIGE EN CLAIR. Le second argument doit reproduire le nom
-- de la ferme. Ce n'est pas une securite -- l'appelant le lit a l'ecran
-- -- c'est un cran d'arret : on ne supprime pas une ferme en cliquant
-- distraitement dans une liste.
-- ---------------------------------------------------------------------
create or replace function public.delete_farm(
  p_farm_id uuid,
  p_confirm_name text
)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_farm public.farms%rowtype;
begin
  if not app.is_platform_admin() then
    raise exception 'reserve a l''equipe plateforme' using errcode = '42501';
  end if;

  select * into v_farm from public.farms where id = p_farm_id;

  if not found then
    raise exception 'ferme introuvable' using errcode = '22023';
  end if;

  if btrim(coalesce(p_confirm_name, '')) is distinct from btrim(v_farm.name) then
    raise exception
      'le nom saisi ne correspond pas a la ferme' using errcode = '22023';
  end if;

  -- LA TRACE D'ABORD. Ecrite tant que la ferme existe encore, et
  -- conservee ensuite : `farm_id` ne porte aucune cle etrangere.
  insert into public.audit_log (
    actor_user_id, is_platform_actor, organization_id, farm_id,
    action, entity_type, entity_id, before_data
  )
  values (
    (select auth.uid()), true, v_farm.organization_id, v_farm.id,
    'delete', 'farm', v_farm.id, to_jsonb(v_farm)
  );

  perform app.purge_farm_contents(p_farm_id);
  delete from public.farms where id = p_farm_id;

  return jsonb_build_object(
    'farm_id', v_farm.id,
    'farm_name', v_farm.name,
    'organization_id', v_farm.organization_id
  );
end;
$fn$;

comment on function public.delete_farm(uuid, text) is
  'Supprime definitivement une ferme et ses enregistrements. Equipe plateforme uniquement. Le nom doit etre confirme.';

revoke all on function public.delete_farm(uuid, text) from public;
grant execute on function public.delete_farm(uuid, text) to authenticated;


-- ---------------------------------------------------------------------
-- public.delete_organization
--
-- Supprime definitivement une organisation, ses fermes et tout leur
-- contenu.
--
-- LES COMPTES SURVIVENT. Un utilisateur n'est pas supprime : seule son
-- appartenance disparait, par cascade sur `organization_members`. Son
-- compte d'authentification reste, et il pourra etre reinvite ailleurs.
-- Effacer des comptes depuis cette fonction irait au-dela de ce qu'on
-- demande, et emporterait des personnes membres de plusieurs clients.
-- ---------------------------------------------------------------------
create or replace function public.delete_organization(
  p_organization_id uuid,
  p_confirm_name text
)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_org public.organizations%rowtype;
  v_farm record;
  v_farms integer := 0;
  v_members integer := 0;
begin
  if not app.is_platform_admin() then
    raise exception 'reserve a l''equipe plateforme' using errcode = '42501';
  end if;

  select * into v_org from public.organizations where id = p_organization_id;

  if not found then
    raise exception 'organisation introuvable' using errcode = '22023';
  end if;

  if btrim(coalesce(p_confirm_name, '')) is distinct from btrim(v_org.name) then
    raise exception
      'le nom saisi ne correspond pas a l''organisation' using errcode = '22023';
  end if;

  select count(*) into v_farms
    from public.farms where organization_id = p_organization_id;

  select count(*) into v_members
    from public.organization_members where organization_id = p_organization_id;

  insert into public.audit_log (
    actor_user_id, is_platform_actor, organization_id,
    action, entity_type, entity_id, before_data
  )
  values (
    (select auth.uid()), true, v_org.id,
    'delete', 'organization', v_org.id,
    to_jsonb(v_org) || jsonb_build_object('farms', v_farms, 'members', v_members)
  );

  -- Chaque ferme est videe avant que la cascade de l'organisation ne
  -- tente de l'emporter : sans cela, les `restrict` des enfants
  -- bloqueraient la suppression entiere.
  for v_farm in
    select id from public.farms where organization_id = p_organization_id
  loop
    perform app.purge_farm_contents(v_farm.id);
  end loop;

  -- Le reste suit en cascade : farms, attachments, invitations,
  -- mortality_causes, organization_members, subscriptions,
  -- subscription_events.
  delete from public.organizations where id = p_organization_id;

  return jsonb_build_object(
    'organization_id', v_org.id,
    'organization_name', v_org.name,
    'farms_deleted', v_farms,
    'members_removed', v_members
  );
end;
$fn$;

comment on function public.delete_organization(uuid, text) is
  'Supprime definitivement une organisation, ses fermes et leurs enregistrements. Equipe plateforme uniquement. Le nom doit etre confirme.';

revoke all on function public.delete_organization(uuid, text) from public;
grant execute on function public.delete_organization(uuid, text) to authenticated;
