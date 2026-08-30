-- =====================================================================
-- Un geste appartient a un seul role
--
-- Un audit de la navigation mobile a montre trois roles clients aux
-- perimetres presque identiques : 21 entrees pour le responsable, 18 pour
-- le gestionnaire, 9 pour l'agent, et un recouvrement quasi total.
--
-- La cause n'etait pas la navigation, qui refletait fidelement les
-- permissions, mais les policies elles-memes : `farm_manager` et
-- `farm_operator` portaient partout le meme tableau de roles, copie de
-- table en table.
--
-- Le cas le plus net : `egg_collections_insert` n'avait AUCUN controle de
-- role. N'importe quel membre ayant acces a la ferme pouvait enregistrer
-- la collecte du soir.
--
-- NOUVELLE REPARTITION, par geste et non par rang :
--
--   field_agent     produit la donnee de base   collecte, mortalite,
--                                               sortie d'aliment
--   farm_operator   tient les comptes           stocks, ventes, depenses
--   farm_manager    decide et lit               lots, mouvements,
--                                               structure, indicateurs
--
-- Ce fichier RESSERRE des droits. Aucune donnee n'est touchee, aucune
-- colonne modifiee : seules les policies changent. Une migration deja
-- appliquee n'est pas modifiee -- celles-ci sont remplacees par `drop` puis
-- `create`, ce qui laisse une trace dans l'historique.
--
-- Consequence a connaitre : si l'agent est absent, personne ne peut
-- enregistrer la collecte du soir. C'est le prix de la certitude sur
-- l'origine d'une saisie, et c'est une decision produit assumee.
-- =====================================================================


-- ---------------------------------------------------------------------
-- Lots : au responsable seul
--
-- Ouvrir un lot engage la ferme pour une annee. Ce n'est pas une ecriture
-- courante, et le gestionnaire n'a pas a la porter.
-- ---------------------------------------------------------------------
drop policy if exists flocks_insert on public.flocks;
create policy flocks_insert on public.flocks
  for insert to authenticated
  with check (
    app.has_farm_access(farm_id)
    and app.has_org_role(
      organization_id,
      array['farm_manager']::public.org_role[]
    )
  );

drop policy if exists flocks_update on public.flocks;
create policy flocks_update on public.flocks
  for update to authenticated
  using (
    app.has_farm_access(farm_id)
    and app.has_org_role(
      organization_id,
      array['farm_manager']::public.org_role[]
    )
  )
  with check (
    app.has_farm_access(farm_id)
    and app.has_org_role(
      organization_id,
      array['farm_manager']::public.org_role[]
    )
  );


-- ---------------------------------------------------------------------
-- Evenements de cheptel : deux gestes, deux roles
--
--   mortalite               agent terrain, et lui seul
--   arrivage, reforme,      responsable, et lui seul
--   transferts
--
-- La condition sur `event_type` porte la separation : un role ne peut pas
-- ecrire le type de l'autre, meme en forgeant la requete.
-- ---------------------------------------------------------------------
drop policy if exists flock_events_insert on public.flock_events;
create policy flock_events_insert on public.flock_events
  for insert to authenticated
  with check (
    app.has_farm_access(farm_id)
    and (
      -- Le responsable decide des mouvements, jamais des mortalites :
      -- constater une mort est un geste de terrain.
      (
        app.has_org_role(
          organization_id,
          array['farm_manager']::public.org_role[]
        )
        and event_type <> 'mortality'
      )
      or
      -- L'agent ne declare que ce qu'il constate.
      (
        app.has_org_role(
          organization_id,
          array['field_agent']::public.org_role[]
        )
        and event_type = 'mortality'
      )
    )
  );


-- ---------------------------------------------------------------------
-- Collecte du soir : a l'agent terrain, et a lui seul
--
-- C'etait le trou principal : aucune verification de role a l'insertion.
--
-- La mise a jour suit le meme raisonnement. Celui qui a compte est celui
-- qui corrige : le responsable qui reprendrait une saisie effacerait la
-- seule trace de ce que l'agent a reellement vu.
-- ---------------------------------------------------------------------
drop policy if exists egg_collections_insert on public.egg_collections;
create policy egg_collections_insert on public.egg_collections
  for insert to authenticated
  with check (
    app.has_farm_access(farm_id)
    and app.has_org_role(
      organization_id,
      array['field_agent']::public.org_role[]
    )
  );

drop policy if exists egg_collections_update on public.egg_collections;
create policy egg_collections_update on public.egg_collections
  for update to authenticated
  using (
    app.has_farm_access(farm_id)
    and app.has_org_role(
      organization_id,
      array['field_agent']::public.org_role[]
    )
  )
  with check (
    app.has_farm_access(farm_id)
    and app.has_org_role(
      organization_id,
      array['field_agent']::public.org_role[]
    )
  );


-- ---------------------------------------------------------------------
-- Stocks : le gestionnaire tient, l'agent consomme
--
--   achat, ajustement, perte de stock   gestionnaire
--   consommation                        agent terrain
--
-- Le responsable perd l'ecriture : il consulte l'autonomie en jours et les
-- alertes de rupture, il ne saisit pas les mouvements.
-- ---------------------------------------------------------------------
drop policy if exists inventory_movements_insert on public.inventory_movements;
create policy inventory_movements_insert on public.inventory_movements
  for insert to authenticated
  with check (
    app.has_farm_access(farm_id)
    and (
      (
        app.has_org_role(
          organization_id,
          array['farm_operator']::public.org_role[]
        )
        and movement_type <> 'consumption'
      )
      or
      -- Sortir l'aliment pour les poules est un geste de terrain.
      (
        app.has_org_role(
          organization_id,
          array['field_agent']::public.org_role[]
        )
        and movement_type in ('consumption', 'loss')
      )
    )
  );

drop policy if exists inventory_items_insert on public.inventory_items;
create policy inventory_items_insert on public.inventory_items
  for insert to authenticated
  with check (
    app.has_farm_access(farm_id)
    and app.has_org_role(
      organization_id,
      array['farm_operator']::public.org_role[]
    )
  );

drop policy if exists inventory_items_update on public.inventory_items;
create policy inventory_items_update on public.inventory_items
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


-- ---------------------------------------------------------------------
-- Depenses : le gestionnaire enregistre, le responsable lit
--
-- La LECTURE reste ouverte aux deux : le responsable doit voir ce que sa
-- ferme depense. C'est l'ecriture qui se resserre.
-- ---------------------------------------------------------------------
drop policy if exists expenses_insert on public.expenses;
create policy expenses_insert on public.expenses
  for insert to authenticated
  with check (
    app.has_farm_access(farm_id)
    and app.has_org_role(
      organization_id,
      array['farm_operator']::public.org_role[]
    )
  );

drop policy if exists expenses_update on public.expenses;
create policy expenses_update on public.expenses
  for update to authenticated
  using (
    status = 'draft'
    and app.has_farm_access(farm_id)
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


-- ---------------------------------------------------------------------
-- Ventes et paiements : meme raisonnement que les depenses
--
-- Le controle de parite ne sonde que `expenses` pour `finance.create`. Ces
-- deux tables ne seraient donc pas rattrapees par un test si on les
-- oubliait -- raison de plus pour les traiter ici : une separation qui ne
-- tient que la ou un test regarde n'est pas une separation.
-- ---------------------------------------------------------------------
drop policy if exists sales_insert on public.sales;
create policy sales_insert on public.sales
  for insert to authenticated
  with check (
    app.has_farm_access(farm_id)
    and app.has_org_role(
      organization_id,
      array['farm_operator']::public.org_role[]
    )
  );

drop policy if exists sales_update on public.sales;
create policy sales_update on public.sales
  for update to authenticated
  using (
    status = 'draft'
    and app.has_farm_access(farm_id)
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

drop policy if exists payments_insert on public.payments;
create policy payments_insert on public.payments
  for insert to authenticated
  with check (
    app.has_org_role(
      organization_id,
      array['farm_operator']::public.org_role[]
    )
    and exists (
      select 1
      from public.sales s
      where s.id = payments.sale_id
        and app.has_farm_access(s.farm_id)
    )
  );

drop policy if exists payments_update on public.payments;
create policy payments_update on public.payments
  for update to authenticated
  using (
    status = 'draft'
    and app.has_org_role(
      organization_id,
      array['farm_operator']::public.org_role[]
    )
    and exists (
      select 1
      from public.sales s
      where s.id = payments.sale_id
        and app.has_farm_access(s.farm_id)
    )
  )
  with check (
    app.has_org_role(
      organization_id,
      array['farm_operator']::public.org_role[]
    )
    and exists (
      select 1
      from public.sales s
      where s.id = payments.sale_id
        and app.has_farm_access(s.farm_id)
    )
  );
