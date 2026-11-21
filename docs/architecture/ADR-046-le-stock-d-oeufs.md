# ADR-046 : On ne vend pas plus d’œufs qu’il n’en a été ramassé

**Statut** : acceptée
**Date** : 2026-11-21
**Liée à** : [ADR-003](ADR-003-evenements-source-de-verite.md), [ADR-037](ADR-037-un-arrivage-se-corrige-s-annule-s-efface.md)

## Contexte

L’essai du 21 novembre 2026 a pu saisir la vente de 5 000 alvéoles contre
58 ramassées. La vente ignorait la collecte : aucun stock d’œufs n’existait.

## Décision

**Le stock d’œufs est un calcul, pas une table** (ADR-003). Stock d’un jour =
œufs vendables ramassés jusqu’à ce jour (total, moins les cassés et les sales),
moins les œufs vendus jusqu’à ce jour. Une alvéole compte 30 œufs, une vente à
l’unité compte chaque œuf. Une vente d’œufs dans une autre unité (kilo,
carton) n’est pas convertie : elle n’est pas comptée, plutôt que comptée faux.

**PostgreSQL refuse une vente qui rend le stock négatif, à sa date ou plus
tard.** Vendre le 10 ce qui est déjà vendu le 12 laisserait le 12 sans œufs.
La garde prend donc le point bas à partir de la date de la vente, comme celle
du cheptel (ADR-037). Un historique déjà négatif ne bloque pas tout : seule une
vente qui l’aggrave sous zéro est refusée. Au 21 novembre 2026, aucune ferme
n’a d’historique négatif.

**La garde ne s’applique qu’à la saisie d’un membre.** Les écritures système
(import, jeux d’essai) passent, comme pour les autres gardes de saisie. Corriger
ou supprimer une collecte n’est jamais refusé.

**La feuille de vente le dit avant l’envoi.** `egg_stock(ferme, jour)` rend les
œufs disponibles, et la feuille les affiche en alvéoles. Elle prévient dès
qu’une saisie les dépasse.

## Conséquences

* On ne peut plus enregistrer une vente avant la collecte qui l’alimente. C’est
  voulu : la collecte du jour se saisit d’abord.
* Les œufs achetés à un tiers pour être revendus n’existent pas dans le modèle.
  À décider si un client en a besoin.

## Vérifications

`supabase/tests/retours-essai.test.mjs` : sur 90 œufs ramassés, 60 se vendent
et 60 de plus sont refusés (message chiffré). Une vente datée d’avant la
collecte est refusée, une vente au kilo passe. Le stock se lit : 30. Il reste
illisible pour une autre organisation.
