-- On ne signe un mouvement de stock qu'en son propre nom.
--
-- La migration precedente pose `created_by` par defaut a `auth.uid()`, et
-- l'ecran d'historique affiche ce nom comme l'auteur de la saisie. Mais un
-- defaut ne s'applique qu'a la colonne absente : rien n'empechait un appel
-- de la fournir. Verifie sur la base -- l'agent terrain inserait une
-- consommation portant l'identifiant du gestionnaire, et l'historique
-- l'affichait comme si celui-ci l'avait saisie.
--
-- La colonne devient une trace plutot qu'une declaration : elle est posee
-- par PostgreSQL depuis le jeton verifie, et le contrat refuse toute autre
-- valeur. Omettre la colonne reste le geste normal ; c'est ce que fait
-- l'application, et le defaut la remplit.
--
-- Les mouvements ne s'updatent ni ne se suppriment -- aucune policy ne
-- l'autorise, une correction passe par un mouvement inverse -- donc fermer
-- l'insertion suffit a fermer la falsification.
drop policy if exists inventory_movements_insert on public.inventory_movements;

create policy inventory_movements_insert on public.inventory_movements
  for insert to authenticated
  with check (
    created_by = (select auth.uid())
    and app.has_farm_access(farm_id)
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

comment on column public.inventory_movements.created_by is
  'Auteur de la saisie, pose par defaut depuis le jeton verifie et refuse '
  's''il en designe un autre. Nul sur les mouvements anterieurs au defaut.';
