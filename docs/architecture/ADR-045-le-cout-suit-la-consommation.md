# ADR-045 : Le coût de l’alvéole et la marge suivent la consommation

**Statut** : acceptée
**Date** : 2026-11-19
**Revient sur** : le calcul de [ADR-010](ADR-010-suivi-par-periode.md) (marge = ventes − dépenses)
**Liée à** : [ADR-021](ADR-021-le-cheptel-se-compte-en-deux-categories.md), [ADR-036](ADR-036-l-achat-d-aliment-entre-en-stock.md)

## Contexte

Le coût de l’alvéole divisait les dépenses payées de la période par les
alvéoles produites. Dans l’essai du 18 novembre 2026, un achat de 200 kg
d’aliment à 1 000 000 GNF a porté le coût à 35 088 GNF l’alvéole ce
jour-là. Le lendemain, il est retombé à zéro. La marge du jour valait
−200 000 GNF alors que l’aliment dormait en stock. Coût et marge suivaient la
caisse, pas la production.

Depuis l’ADR-036, l’achat d’aliment entre en stock avec son prix unitaire, et
chaque sortie porte son motif. Tout ce qu’il faut pour valoriser la
consommation existe déjà en base.

## Décision

**L’achat d’aliment est du stock, pas une charge.** La charge naît quand
l’aliment sort, consommé ou perdu. Elle est valorisée au **coût moyen
pondéré** des entrées de l’article à la date de la sortie : achats, stock
initial et transferts reçus, chacun pour sa quantité nette de ses corrections.

**Une seule valorisation, deux lecteurs.** `app.feed_outflow_value` rend la
part pondeuses et commune, la part poussins, et la quantité sortie sans aucun
prix connu. Deux fonctions la lisent :

* `finance_by_period.margin` = ventes − (dépenses payées − achats d’aliment)
  − aliment sorti. Les autres colonnes ne changent pas. `expenses` reste la
  caisse. Accueil, indicateurs, bilan et tendance lisent cette colonne : la
  marge change partout à la fois.
* `production_cost_by_period` détaille `feed_cost`, `other_costs`,
  `production_cost`, `rearing_cost`, `feed_purchases`, `unvalued_feed` et
  `operating_margin`. Le coût par alvéole se calcule sur `production_cost`,
  aliment pondeuses et commun plus autres dépenses pondeuses et communes,
  comme l’exige l’ADR-021.

**L’écran dit sur quoi repose le chiffre.** Le détail de la marge montre
« Aliment consommé », « Autres dépenses », « Élevage des poussins », puis la
caisse à part : dépenses payées et achats d’aliment entrés en stock. De
l’aliment sorti sans prix connu est compté à zéro, et l’écran le signale.

## Conséquences

* **Les mois déjà clos changent d’affichage.** La clôture fige les saisies,
  pas le calcul (ADR-016). Un mois clos avec un achat d’aliment montre
  désormais une marge plus haute qu’avant.
* **Un aliment non distribué dans l’application n’entre jamais en charge.** La
  marge suppose que les sorties sont saisies. La feuille de sortie propose la
  ration du jour pour le faciliter. La déduction automatique reste à décider,
  faute d’ordonnanceur (ADR-012).
* Le coût d’élevage n’est toujours pas amorti (TODO de l’ADR-021).

## Vérifications

`supabase/tests/retours-essai.test.mjs` : 100 kg de stock initial à 5 000,
200 kg achetés 1 200 000, puis 60 kg consommés. La caisse vaut 1 230 000,
l’aliment consommé 340 000, le coût de production 370 000, soit 12 333,33
par alvéole sur 30 alvéoles.

## Amendement du 12 décembre 2026 (recette)

Un coût par alvéole inconnu ne s’affiche plus 0,00. Dès que de l’aliment
pondeuse ou commun est sorti sans prix connu sur la période,
`production_cost_by_period.cost_per_tray` est nul, et les écrans disent
« Non calculé ». La marge garde sa règle : l’aliment sans prix y compte à
zéro, et l’écran le signale. L’aliment des poussins ne touche pas l’alvéole.
Migration `20261212173000`, vérifications dans
`supabase/tests/retours-recette.test.mjs`.
