-- =====================================================================
-- Politiques RLS.
--
-- Traduction en SQL de la matrice d'acces de `docs/roles-access.md`.
-- C'est ici, et nulle part ailleurs, que se joue la securite reelle :
-- l'interface masque, PostgreSQL refuse.
--
-- Principes suivis dans tout ce fichier :
--
--   * Chaque policy cible explicitement `to authenticated`. Le role `anon`
--     ne correspond a aucune policy, donc n'atteint rien.
--
--   * `(select auth.uid())` plutot que `auth.uid()` : PostgreSQL evalue
--     alors l'appel une fois par requete au lieu d'une fois par ligne.
--
--   * L'absence de policy est une decision, pas un oubli. Aucune policy de
--     suppression sur les evenements ni sur les ecritures financieres :
--     une correction passe par contre-passation, jamais par un DELETE.
--
--   * `app.has_farm_access` et `app.has_org_role` exigent deja un statut
--     `active`. Un membre invite, suspendu ou desactive ne correspond donc
--     a aucune policy, sur aucune table.
--
-- Voir docs/architecture/ADR-002-multi-tenancy-rls.md
--     docs/architecture/ADR-004-acces-support-plateforme.md
-- =====================================================================


-- =====================================================================
-- Fonction d'aide supplementaire
-- =====================================================================

-- Deux utilisateurs partagent-ils une organisation ?
--
-- Sert a afficher l'auteur d'une saisie. « Collecte creee par Mamadou »
-- doit rester lisible, y compris apres desactivation de Mamadou : c'est
-- le statut de l'utilisateur COURANT qui est verifie, pas celui de la
-- personne consultee.
create or replace function app.shares_organization_with(p_user_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $fn$
  select exists (
    select 1
    from public.organization_members mine
    join public.organization_members theirs
      on theirs.organization_id = mine.organization_id
    where mine.user_id = (select auth.uid())
      and mine.status = 'active'
      and theirs.user_id = p_user_id
  );
$fn$;

comment on function app.shares_organization_with(uuid) is
  'Vrai si l''utilisateur courant partage une organisation avec celui indique.';


-- =====================================================================
-- organizations
--
-- Matrice : administration reservee a la plateforme. Un membre lit son
-- organisation, il ne la modifie pas.
-- =====================================================================

create policy organizations_select on public.organizations
  for select to authenticated
  using (app.is_org_member(id) or app.is_platform_admin());

create policy organizations_update on public.organizations
  for update to authenticated
  using (app.is_platform_admin())
  with check (app.is_platform_admin());

-- Aucune policy d'insertion ni de suppression : la creation d'une
-- organisation passe par la plateforme, hors du canal client.


-- =====================================================================
-- profiles
--
-- Un utilisateur voit son profil et celui des personnes de ses
-- organisations. Il ne modifie que le sien.
--
-- Aucune policy de suppression : `docs/roles-access.md` impose que
-- l'historique reste attribuable apres le depart d'un utilisateur.
-- =====================================================================

create policy profiles_select on public.profiles
  for select to authenticated
  using (
    id = (select auth.uid())
    or app.shares_organization_with(id)
    or app.is_platform_admin()
  );

create policy profiles_update on public.profiles
  for update to authenticated
  using (id = (select auth.uid()))
  with check (id = (select auth.uid()));

-- Aucune policy d'insertion : le profil est cree par le trigger
-- `app.handle_new_user`, qui s'execute avec les droits de son
-- proprietaire et ne depend donc d'aucune policy.


-- =====================================================================
-- organization_members
--
-- Matrice : « Utilisateurs » est reserve au farm_manager et a la
-- plateforme.
--
-- Aucune policy de suppression : un membre qui part passe en statut
-- `disabled`, il n'est jamais efface.
-- =====================================================================

create policy organization_members_select on public.organization_members
  for select to authenticated
  using (app.is_org_member(organization_id) or app.is_platform_admin());

create policy organization_members_insert on public.organization_members
  for insert to authenticated
  with check (
    app.has_org_role(organization_id, array['farm_manager']::public.org_role[])
    or app.is_platform_admin()
  );

create policy organization_members_update on public.organization_members
  for update to authenticated
  using (
    app.has_org_role(organization_id, array['farm_manager']::public.org_role[])
    or app.is_platform_admin()
  )
  with check (
    app.has_org_role(organization_id, array['farm_manager']::public.org_role[])
    or app.is_platform_admin()
  );


-- =====================================================================
-- farms
--
-- Matrice : farm_manager gere, farm_operator consulte, field_agent n'a
-- pas d'entree. Il lui faut malgre tout lire la ferme ou il saisit :
-- `app.has_farm_access` limite cette lecture aux fermes auxquelles il est
-- explicitement rattache.
-- =====================================================================

create policy farms_select on public.farms
  for select to authenticated
  using (app.has_farm_access(id) or app.is_platform_admin());

create policy farms_insert on public.farms
  for insert to authenticated
  with check (
    app.has_org_role(organization_id, array['farm_manager']::public.org_role[])
  );

create policy farms_update on public.farms
  for update to authenticated
  using (
    app.has_farm_access(id)
    and app.has_org_role(organization_id, array['farm_manager']::public.org_role[])
  )
  with check (
    app.has_org_role(organization_id, array['farm_manager']::public.org_role[])
  );

-- Aucune policy de suppression : une ferme porte tout son historique.


-- =====================================================================
-- farm_members : rattachement d'un utilisateur a une ferme
-- =====================================================================

create policy farm_members_select on public.farm_members
  for select to authenticated
  using (app.is_org_member(organization_id) or app.is_platform_admin());

create policy farm_members_insert on public.farm_members
  for insert to authenticated
  with check (
    app.has_org_role(organization_id, array['farm_manager']::public.org_role[])
    or app.is_platform_admin()
  );

create policy farm_members_delete on public.farm_members
  for delete to authenticated
  using (
    app.has_org_role(organization_id, array['farm_manager']::public.org_role[])
    or app.is_platform_admin()
  );


-- =====================================================================
-- invitations
--
-- Visibles du seul farm_manager et de la plateforme : elles portent des
-- adresses de courriel et des roles a attribuer.
--
-- Aucune policy de suppression : une invitation se revoque par son
-- statut, ce qui laisse une trace.
-- =====================================================================

create policy invitations_select on public.invitations
  for select to authenticated
  using (
    app.has_org_role(organization_id, array['farm_manager']::public.org_role[])
    or app.is_platform_admin()
  );

create policy invitations_insert on public.invitations
  for insert to authenticated
  with check (
    app.has_org_role(organization_id, array['farm_manager']::public.org_role[])
    or app.is_platform_admin()
  );

create policy invitations_update on public.invitations
  for update to authenticated
  using (
    app.has_org_role(organization_id, array['farm_manager']::public.org_role[])
    or app.is_platform_admin()
  )
  with check (
    app.has_org_role(organization_id, array['farm_manager']::public.org_role[])
    or app.is_platform_admin()
  );


-- =====================================================================
-- houses : structure de la ferme, donc parametre de ferme
-- =====================================================================

create policy houses_select on public.houses
  for select to authenticated
  using (app.has_farm_access(farm_id));

create policy houses_insert on public.houses
  for insert to authenticated
  with check (
    app.has_farm_access(farm_id)
    and app.has_org_role(organization_id, array['farm_manager']::public.org_role[])
  );

create policy houses_update on public.houses
  for update to authenticated
  using (
    app.has_farm_access(farm_id)
    and app.has_org_role(organization_id, array['farm_manager']::public.org_role[])
  )
  with check (
    app.has_farm_access(farm_id)
    and app.has_org_role(organization_id, array['farm_manager']::public.org_role[])
  );


-- =====================================================================
-- flocks
--
-- Matrice : « Lots » est ferme au field_agent en ecriture. En lecture, il
-- lui faut voir les lots de sa ferme pour saisir une collecte ou une
-- mortalite : c'est la « lecture limitee » de la ligne « Cheptel ».
-- =====================================================================

create policy flocks_select on public.flocks
  for select to authenticated
  using (app.has_farm_access(farm_id));

create policy flocks_insert on public.flocks
  for insert to authenticated
  with check (
    app.has_farm_access(farm_id)
    and app.has_org_role(
      organization_id,
      array['farm_manager', 'farm_operator']::public.org_role[]
    )
  );

create policy flocks_update on public.flocks
  for update to authenticated
  using (
    app.has_farm_access(farm_id)
    and app.has_org_role(
      organization_id,
      array['farm_manager', 'farm_operator']::public.org_role[]
    )
  )
  with check (
    app.has_farm_access(farm_id)
    and app.has_org_role(
      organization_id,
      array['farm_manager', 'farm_operator']::public.org_role[]
    )
  );


-- =====================================================================
-- flock_events
--
-- Matrice : « Mortalites » est ouvert au field_agent. Les reformes et les
-- transferts relevent du farm_operator et du farm_manager.
--
-- Aucune policy de modification ni de suppression. Un evenement errone
-- s'annule par un evenement inverse portant `reverses_event_id`. La regle
-- de l'ADR-003 n'est pas une convention d'equipe : le SGBD l'impose.
-- =====================================================================

create policy flock_events_select on public.flock_events
  for select to authenticated
  using (app.has_farm_access(farm_id));

create policy flock_events_insert on public.flock_events
  for insert to authenticated
  with check (
    app.has_farm_access(farm_id)
    and (
      app.has_org_role(
        organization_id,
        array['farm_manager', 'farm_operator']::public.org_role[]
      )
      or (
        app.has_org_role(
          organization_id,
          array['field_agent']::public.org_role[]
        )
        and event_type = 'mortality'
      )
    )
  );


-- =====================================================================
-- egg_collections
--
-- Matrice : « Collectes » est ouvert aux trois roles clients.
--
-- La correction d'une collecte deja enregistree revient au farm_operator
-- ou au farm_manager : un agent de terrain saisit, il ne reecrit pas les
-- chiffres de la veille.
-- =====================================================================

create policy egg_collections_select on public.egg_collections
  for select to authenticated
  using (app.has_farm_access(farm_id));

create policy egg_collections_insert on public.egg_collections
  for insert to authenticated
  with check (app.has_farm_access(farm_id));

create policy egg_collections_update on public.egg_collections
  for update to authenticated
  using (
    app.has_farm_access(farm_id)
    and app.has_org_role(
      organization_id,
      array['farm_manager', 'farm_operator']::public.org_role[]
    )
  )
  with check (
    app.has_farm_access(farm_id)
    and app.has_org_role(
      organization_id,
      array['farm_manager', 'farm_operator']::public.org_role[]
    )
  );


-- =====================================================================
-- inventory_items
-- =====================================================================

create policy inventory_items_select on public.inventory_items
  for select to authenticated
  using (app.has_farm_access(farm_id));

create policy inventory_items_insert on public.inventory_items
  for insert to authenticated
  with check (
    app.has_farm_access(farm_id)
    and app.has_org_role(
      organization_id,
      array['farm_manager', 'farm_operator']::public.org_role[]
    )
  );

create policy inventory_items_update on public.inventory_items
  for update to authenticated
  using (
    app.has_farm_access(farm_id)
    and app.has_org_role(
      organization_id,
      array['farm_manager', 'farm_operator']::public.org_role[]
    )
  )
  with check (
    app.has_farm_access(farm_id)
    and app.has_org_role(
      organization_id,
      array['farm_manager', 'farm_operator']::public.org_role[]
    )
  );


-- =====================================================================
-- inventory_movements
--
-- Matrice : « Entrees stock » est ferme au field_agent, « Sorties stock »
-- lui est ouvert. Un agent de terrain peut donc declarer une consommation
-- ou une perte, jamais un achat ni une correction d'inventaire.
--
-- Aucune modification ni suppression : contre-passation uniquement.
-- =====================================================================

create policy inventory_movements_select on public.inventory_movements
  for select to authenticated
  using (app.has_farm_access(farm_id));

create policy inventory_movements_insert on public.inventory_movements
  for insert to authenticated
  with check (
    app.has_farm_access(farm_id)
    and (
      app.has_org_role(
        organization_id,
        array['farm_manager', 'farm_operator']::public.org_role[]
      )
      or (
        app.has_org_role(
          organization_id,
          array['field_agent']::public.org_role[]
        )
        and movement_type in ('consumption', 'loss')
      )
    )
  );


-- =====================================================================
-- Finances : expenses, sales, payments, attachments
--
-- Matrice : le field_agent n'accede pas aux finances. Il ne lit meme pas.
--
-- La modification n'est possible que tant que l'ecriture est en `draft`.
-- La clause `using` porte sur la ligne AVANT modification : des qu'une
-- ecriture est confirmee, annulee ou contre-passee, elle devient
-- immuable. Le passage `draft` vers `confirmed` reste possible, puisque
-- c'est l'ancienne valeur qui est testee.
--
-- Aucune policy de suppression, sur aucune des trois tables :
-- `docs/finance-billing.md` interdit la suppression physique d'une
-- transaction financiere.
-- =====================================================================

create policy expenses_select on public.expenses
  for select to authenticated
  using (
    app.has_farm_access(farm_id)
    and app.has_org_role(
      organization_id,
      array['farm_manager', 'farm_operator']::public.org_role[]
    )
  );

create policy expenses_insert on public.expenses
  for insert to authenticated
  with check (
    app.has_farm_access(farm_id)
    and app.has_org_role(
      organization_id,
      array['farm_manager', 'farm_operator']::public.org_role[]
    )
  );

create policy expenses_update on public.expenses
  for update to authenticated
  using (
    status = 'draft'
    and app.has_farm_access(farm_id)
    and app.has_org_role(
      organization_id,
      array['farm_manager', 'farm_operator']::public.org_role[]
    )
  )
  with check (
    app.has_farm_access(farm_id)
    and app.has_org_role(
      organization_id,
      array['farm_manager', 'farm_operator']::public.org_role[]
    )
  );


create policy sales_select on public.sales
  for select to authenticated
  using (
    app.has_farm_access(farm_id)
    and app.has_org_role(
      organization_id,
      array['farm_manager', 'farm_operator']::public.org_role[]
    )
  );

create policy sales_insert on public.sales
  for insert to authenticated
  with check (
    app.has_farm_access(farm_id)
    and app.has_org_role(
      organization_id,
      array['farm_manager', 'farm_operator']::public.org_role[]
    )
  );

create policy sales_update on public.sales
  for update to authenticated
  using (
    status = 'draft'
    and app.has_farm_access(farm_id)
    and app.has_org_role(
      organization_id,
      array['farm_manager', 'farm_operator']::public.org_role[]
    )
  )
  with check (
    app.has_farm_access(farm_id)
    and app.has_org_role(
      organization_id,
      array['farm_manager', 'farm_operator']::public.org_role[]
    )
  );


-- Les paiements ne portent pas de `farm_id` : ils sont rattaches a une
-- vente, dont la ferme fait foi.
create policy payments_select on public.payments
  for select to authenticated
  using (
    app.has_org_role(
      organization_id,
      array['farm_manager', 'farm_operator']::public.org_role[]
    )
    and exists (
      select 1
      from public.sales s
      where s.id = payments.sale_id
        and app.has_farm_access(s.farm_id)
    )
  );

create policy payments_insert on public.payments
  for insert to authenticated
  with check (
    app.has_org_role(
      organization_id,
      array['farm_manager', 'farm_operator']::public.org_role[]
    )
    and exists (
      select 1
      from public.sales s
      where s.id = payments.sale_id
        and app.has_farm_access(s.farm_id)
    )
  );

create policy payments_update on public.payments
  for update to authenticated
  using (
    status = 'draft'
    and app.has_org_role(
      organization_id,
      array['farm_manager', 'farm_operator']::public.org_role[]
    )
  )
  with check (
    app.has_org_role(
      organization_id,
      array['farm_manager', 'farm_operator']::public.org_role[]
    )
  );


create policy attachments_select on public.attachments
  for select to authenticated
  using (
    app.has_org_role(
      organization_id,
      array['farm_manager', 'farm_operator']::public.org_role[]
    )
  );

create policy attachments_insert on public.attachments
  for insert to authenticated
  with check (
    app.has_org_role(
      organization_id,
      array['farm_manager', 'farm_operator']::public.org_role[]
    )
  );

-- Un justificatif televerse par erreur doit pouvoir etre retire. Le
-- fichier n'est pas l'ecriture comptable : c'est la piece qui l'appuie.
create policy attachments_delete on public.attachments
  for delete to authenticated
  using (
    app.has_org_role(
      organization_id,
      array['farm_manager', 'farm_operator']::public.org_role[]
    )
  );


-- =====================================================================
-- Abonnements
--
-- Matrice : « Abonnement » est en consultation pour farm_manager et
-- farm_operator, ferme au field_agent.
--
-- Aucune policy d'ecriture : le statut d'un abonnement est determine par
-- le backend, a partir des webhooks du fournisseur de paiement. Le client
-- n'en est jamais la source de verite.
-- =====================================================================

create policy plans_select on public.plans
  for select to authenticated
  using (is_active or app.is_platform_admin());

-- Le site public affiche les tarifs sans authentification.
create policy plans_select_anon on public.plans
  for select to anon
  using (is_active);


create policy subscriptions_select on public.subscriptions
  for select to authenticated
  using (
    app.has_org_role(
      organization_id,
      array['farm_manager', 'farm_operator']::public.org_role[]
    )
    or app.is_platform_admin()
  );

create policy subscription_events_select on public.subscription_events
  for select to authenticated
  using (
    app.has_org_role(organization_id, array['farm_manager']::public.org_role[])
    or app.is_platform_admin()
  );


-- =====================================================================
-- sync_operations
--
-- Un agent de terrain doit voir l'etat de SES saisies : combien sont en
-- attente, depuis quand, et pourquoi l'une a echoue. Les responsables
-- voient toute la file de l'organisation, pour le support.
-- =====================================================================

create policy sync_operations_select on public.sync_operations
  for select to authenticated
  using (
    app.is_org_member(organization_id)
    and (
      user_id = (select auth.uid())
      or app.has_org_role(
        organization_id,
        array['farm_manager', 'farm_operator']::public.org_role[]
      )
    )
  );

create policy sync_operations_insert on public.sync_operations
  for insert to authenticated
  with check (
    app.is_org_member(organization_id)
    and user_id = (select auth.uid())
  );

create policy sync_operations_update on public.sync_operations
  for update to authenticated
  using (
    app.is_org_member(organization_id)
    and user_id = (select auth.uid())
  )
  with check (
    app.is_org_member(organization_id)
    and user_id = (select auth.uid())
  );


-- =====================================================================
-- audit_log
--
-- Lecture reservee au farm_manager et a la plateforme.
--
-- Aucune policy d'ecriture, de modification ni de suppression, pour
-- personne. Le journal est alimente cote serveur. Un journal d'audit
-- qu'un utilisateur peut ecrire ou effacer ne prouve rien.
-- =====================================================================

create policy audit_log_select on public.audit_log
  for select to authenticated
  using (
    app.has_org_role(organization_id, array['farm_manager']::public.org_role[])
    or app.is_platform_admin()
  );
