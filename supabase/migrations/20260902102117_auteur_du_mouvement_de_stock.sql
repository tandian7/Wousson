-- Qui a saisi ce mouvement de stock.
--
-- `created_by` existe depuis la creation de la table, et personne ne l'a
-- jamais rempli : aucun defaut, aucun declencheur, et le client ne l'envoie
-- pas. La colonne est donc restee nulle sur toutes les lignes, et
-- l'historique d'un article ne dit pas qui l'a bouge.
--
-- LE DEFAUT PLUTOT QUE LE CLIENT. Une valeur envoyee par l'application
-- serait une affirmation du client sur sa propre identite -- exactement ce
-- que `docs/roles-access.md` refuse. `auth.uid()` est lu par PostgreSQL
-- dans le jeton verifie : personne ne peut signer a la place d'un autre.
--
-- LES LIGNES EXISTANTES RESTENT NULLES. Deviner l'auteur d'un mouvement
-- passe serait inventer une trace d'audit. L'interface affiche « — » pour
-- celles-la, et le nom pour les suivantes.
alter table public.inventory_movements
  alter column created_by set default auth.uid();

comment on column public.inventory_movements.created_by is
  'Auteur de la saisie, pose par defaut depuis le jeton verifie. Nul sur les mouvements anterieurs a cette migration.';
