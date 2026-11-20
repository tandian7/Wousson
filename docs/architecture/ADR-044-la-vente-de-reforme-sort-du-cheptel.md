# ADR-044 : La vente de réforme sort les bêtes du cheptel

**Statut** : acceptée
**Date** : 2026-11-19
**Liée à** : [ADR-003](ADR-003-evenements-source-de-verite.md), [ADR-021](ADR-021-le-cheptel-se-compte-en-deux-categories.md), [ADR-037](ADR-037-un-arrivage-se-corrige-s-annule-s-efface.md)

## Contexte

L’essai du 18 novembre 2026 a vendu 5 poules de réforme, et l’effectif est
resté à 1 047 pondeuses. La vente et le cheptel ne se parlaient pas. Aucun
écran ne proposait non plus de réforme seule : le bouton de sortie ne
connaissait que le transfert.

## Décision

**La vente de réforme porte le nombre de bêtes qui quittent le cheptel.**
`sales.culled_count` est une colonne distincte de la quantité vendue, parce
qu’une réforme se vend à la pièce comme au kilo. L’écran recopie la quantité
tant qu’elle se compte en poules et que personne n’a touché au champ. Pour une
nouvelle vente de réforme, ce nombre est obligatoire.

**Un seul geste, une seule transaction.** Le déclencheur
`sales_sync_culling` écrit l’événement `culling` (pondeuses) avant que la
vente n’existe. Si l’effectif passait alors sous zéro, la vente est refusée
avec lui, par la garde de l’ADR-037. Corriger la vente corrige la réforme ;
l’annuler rend les bêtes ; la rétablir les ressort.

**Le lien appartient au serveur.** `sales.culling_event_id` est posé par le
déclencheur. Le client ne peut ni le poser ni le défaire. La colonne ne porte
pas de clé étrangère : le déclencheur efface l’événement pendant la mise à
jour de la vente qui le désigne, et PostgreSQL refuserait l’action en cascade.

**La réforme sans vente vit dans Mouvements** : bêtes consommées, données. Le
bouton « Réforme » y rejoint le transfert et la mise en ponte.

## Conséquences

* Les réformes vendues avant cette décision n’ont pas de nombre de bêtes. Elles
  restent telles quelles ; les corriger demande de saisir ce nombre.
* Une réforme de poussins par la vente n’est pas prévue : une « poule de
  réforme » est une pondeuse.

## Vérifications

`supabase/tests/retours-essai.test.mjs` : 100 pondeuses, vente de 5, puis
95 ; correction à 8, puis 92 ; annulation, puis 100 ; rétablissement, puis
92 ; vente de 500 refusée ; une vente d’œufs ne sort aucune bête.
