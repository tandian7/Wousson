-- =====================================================================
-- Le gestionnaire absorbe l'agent terrain (ADR-020)
--
-- Le role `field_agent` n'existe pas dans les fermes visees. Celui qui
-- ramasse les oeufs le soir est celui qui note l'achat d'aliment le
-- matin : c'est le gestionnaire. Ses quatre droits exclusifs -- collecte,
-- correction de collecte, mortalite, sortie d'aliment -- passent donc a
-- `farm_operator`.
--
-- CE QUE LA REGLE « UN GESTE APPARTIENT A UN SEUL ROLE » DEVIENT. Elle
-- tient : aucun de ces quatre droits n'est partage entre deux roles. Le
-- responsable n'en gagne aucun. Ce qui disparait est le troisieme role,
-- pas la separation.
--
-- LA VALEUR RESTE DANS LE TYPE. `audit_log.actor_role` porte deja des
-- lignes `field_agent` : un journal n'efface pas ce qui etait vrai. Et
-- PostgreSQL ne sait pas retirer une valeur d'un enum sans recreer le
-- type, donc sans demonter toutes les policies qui le nomment. Elle
-- survit dans le type, et nulle part ailleurs : le garde-fou de la fin de
-- ce fichier refuse toute nouvelle attribution.
-- =====================================================================


-- ---------------------------------------------------------------------
-- 1. Les comptes existants deviennent gestionnaires
--
-- AVANT LE GARDE-FOU, et ce n'est pas un detail d'ordre : le trigger qui
-- suit refuserait ces memes lignes.
--
-- Le trigger d'audit ecrit `permission_change` pour chacune de ces lignes
-- sans qu'on le lui demande. Aucun acteur, `is_platform_actor` a faux :
-- la signature d'une migration.
-- ---------------------------------------------------------------------
update public.organization_members
   set role = 'farm_operator',
       updated_at = now()
 where role = 'field_agent';

-- Seules les invitations encore ouvertes basculent. Une invitation
-- acceptee, revoquee ou expiree est de l'histoire : elle garde le role
-- qu'elle portait, comme le journal d'audit.
update public.invitations
   set role = 'farm_operator'
 where role = 'field_agent'
   and status = 'pending';


-- ---------------------------------------------------------------------
-- 2. La mortalite passe au gestionnaire
--
-- Le responsable garde tout le reste du cheptel et n'obtient pas la
-- mortalite : constater une mort reste un geste de terrain, et c'est
-- desormais le gestionnaire qui est sur le terrain.
-- ---------------------------------------------------------------------
drop policy if exists livestock_events_insert on public.livestock_events;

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
      or app.has_org_role(
        organization_id,
        array['farm_operator']::public.org_role[]
      )
    )
  );

comment on policy livestock_events_insert on public.livestock_events is
  'Le gestionnaire enregistre tout, mortalite comprise ; le responsable '
  'tout sauf la mortalite, qui est un geste de terrain (ADR-020).';


-- ---------------------------------------------------------------------
-- 3. La collecte passe au gestionnaire
--
-- Insertion et correction ensemble : celui qui a compte est celui qui
-- corrige. Les separer laisserait une saisie erronee sans personne pour
-- la reprendre.
-- ---------------------------------------------------------------------
drop policy if exists egg_collections_insert on public.egg_collections;

create policy egg_collections_insert on public.egg_collections
  for insert to authenticated
  with check (
    app.has_farm_access(farm_id)
    and app.has_org_role(
      organization_id,
      array['farm_operator']::public.org_role[]
    )
  );

drop policy if exists egg_collections_update on public.egg_collections;

create policy egg_collections_update on public.egg_collections
  for update to authenticated
  using (
    app.has_farm_access(farm_id)
    and app.has_org_role(
      organization_id,
      array['farm_operator']::public.org_role[]
    )
  )
  with check (
    app.has_farm_access(farm_id)
    and app.has_org_role(
      organization_id,
      array['farm_operator']::public.org_role[]
    )
  );

comment on policy egg_collections_insert on public.egg_collections is
  'La collecte du soir appartient au gestionnaire, et a lui seul (ADR-020).';


-- ---------------------------------------------------------------------
-- 4. La sortie d'aliment passe au gestionnaire
--
-- Le role ne departage plus les types de mouvement : le gestionnaire tient
-- le magasin ET sort l'aliment. `created_by = auth.uid()` est conserve
-- mot pour mot -- on ne signe un mouvement qu'en son propre nom, et cette
-- garantie ne depend d'aucun role.
-- ---------------------------------------------------------------------
drop policy if exists inventory_movements_insert on public.inventory_movements;

create policy inventory_movements_insert on public.inventory_movements
  for insert to authenticated
  with check (
    created_by = (select auth.uid())
    and app.has_farm_access(farm_id)
    and app.has_org_role(
      organization_id,
      array['farm_operator']::public.org_role[]
    )
  );

comment on policy inventory_movements_insert on public.inventory_movements is
  'Le gestionnaire enregistre tous les mouvements de stock, consommation '
  'comprise, et les signe de son propre identifiant (ADR-020).';


-- ---------------------------------------------------------------------
-- 5. Les alertes cessent de nommer l'agent
--
-- La collecte manquante s'adresse a qui peut y remedier : le gestionnaire
-- la saisit, le responsable la reclame.
-- ---------------------------------------------------------------------
create or replace function app.notification_audience(
  p_kind public.notification_kind
)
returns public.org_role[]
language sql
immutable
set search_path = ''
as $fn$
  select case p_kind
    when 'inventory_low' then
      array['farm_manager', 'farm_operator']::public.org_role[]
    when 'receivable_overdue' then
      array['farm_manager', 'farm_operator']::public.org_role[]
    when 'collection_missing' then
      array['farm_manager', 'farm_operator']::public.org_role[]
  end;
$fn$;

comment on function app.notification_audience(public.notification_kind) is
  'Roles concernes par une alerte. Sert de defaut et de garde-fou.';


-- ---------------------------------------------------------------------
-- 6. Le rattachement ne connait plus que deux roles
--
-- Meme regle qu'avant, avec un role de moins : le gestionnaire travaille
-- DANS une ferme, le responsable arbitre ENTRE ses fermes.
-- ---------------------------------------------------------------------
create or replace function app.guard_invitation_scope()
returns trigger
language plpgsql
set search_path = ''
as $fn$
begin
  if new.role = 'farm_operator' and new.farm_id is null then
    raise exception
      'un gestionnaire doit etre rattache a une ferme'
      using errcode = 'check_violation',
            hint = 'Choisissez la ferme de rattachement avant d''inviter.';
  end if;

  if new.role = 'farm_manager' and new.farm_id is not null then
    raise exception
      'un responsable couvre toute l''organisation, pas une ferme'
      using errcode = 'check_violation',
            hint = 'Laissez la ferme vide pour un responsable.';
  end if;

  return new;
end;
$fn$;

comment on function app.guard_invitation_scope() is
  'Le role decide du rattachement : ferme obligatoire pour le '
  'gestionnaire, interdite pour le responsable.';


-- ---------------------------------------------------------------------
-- 7. Le role retire ne s'attribue plus
--
-- POURQUOI UN TRIGGER ET NON UNE CONTRAINTE. Un `check` porterait sur
-- toutes les lignes, y compris les invitations acceptees ou expirees que
-- l'etape 1 laisse deliberement intactes. Le trigger ne juge que ce qui
-- s'ecrit maintenant.
--
-- POURQUOI PAS SEULEMENT COTE DART. `CLAUDE.md` interdit de traiter le
-- frontend comme une couche de securite. `create_invitation` prend un
-- `public.org_role` en parametre et le type accepte toujours la valeur :
-- sans ce garde-fou, un appel direct recreerait un agent, avec un role
-- que plus aucune policy ne reconnait -- donc un compte qui ouvre un
-- produit vide sans message.
-- ---------------------------------------------------------------------
create or replace function app.guard_retired_role()
returns trigger
language plpgsql
set search_path = ''
as $fn$
begin
  if new.role = 'field_agent' then
    raise exception
      'le role agent terrain n''existe plus'
      using errcode = '22023',
            hint = 'Le gestionnaire de ferme a repris ses attributions.';
  end if;

  return new;
end;
$fn$;

comment on function app.guard_retired_role() is
  'Refuse toute nouvelle attribution de `field_agent`. La valeur reste '
  'dans le type pour le journal d''audit, elle n''ouvre plus rien (ADR-020).';

-- Une fonction de trigger ne s'appelle pas directement.
revoke all on function app.guard_retired_role()
  from public, anon, authenticated;

drop trigger if exists organization_members_guard_retired_role
  on public.organization_members;
create trigger organization_members_guard_retired_role
  before insert or update of role on public.organization_members
  for each row execute function app.guard_retired_role();

drop trigger if exists invitations_guard_retired_role on public.invitations;
create trigger invitations_guard_retired_role
  before insert or update of role on public.invitations
  for each row execute function app.guard_retired_role();
