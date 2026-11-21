# ADR-047 : La collecte déduit la ration

**Statut** : acceptée
**Date** : 2026-11-21
**Liée à** : [ADR-012](ADR-012-alertes-calculees-a-la-demande.md), [ADR-036](ADR-036-l-achat-d-aliment-entre-en-stock.md), [ADR-045](ADR-045-le-cout-suit-la-consommation.md)

## Contexte

`CLAUDE.md` promet une « consommation d’aliment déductible automatiquement
d’un ratio ». Or le stock d’aliment ne baissait que si la consommation était
saisie à la main, comme l’a constaté l’essai du 21 novembre 2026. Depuis
l’ADR-045, une consommation oubliée est aussi une charge oubliée : la marge
est trop belle.

La pile n’a pas d’ordonnanceur (ADR-012) : aucune tâche ne peut déduire la
ration chaque soir.

## Décision

**La collecte, geste quotidien, porte la déduction.** Quand un membre
enregistre la collecte d’un jour, chaque aliment pondeuse actif de la ferme qui
déclare sa ration sort de « ration × pondeuses comptées ce jour-là », daté du
jour de la collecte. Les pondeuses comptées sont la même base que le taux de
ponte.

**La déduction ne double jamais une saisie.** Si une consommation de cet
aliment existe déjà ce jour-là, manuelle ou automatique, rien n’est déduit.

**Elle ne refuse jamais la collecte.** Elle est plafonnée au stock disponible,
et un stock vide ne sort rien. Perdre un comptage d’œufs à cause de l’aliment
serait le mauvais arbitrage.

**Elle se voit et se corrige.** Le mouvement porte
`source = 'auto_feed_ratio'` et une note qui dit son calcul, plafond compris.
L’historique l’affiche « Ration automatique ». Il se corrige ou s’annule comme
tout mouvement (ADR-036).

## Conséquences

* Les poussins ne ramassent pas d’œufs : leur aliment reste en saisie manuelle.
* Supprimer une collecte (ADR-028) ne rend pas la ration : la sortie se corrige
  depuis la fiche du mouvement.
* Un jour sans collecte n’a pas de déduction. L’alerte « Collecte non saisie »
  le signale déjà.

## Vérifications

`supabase/tests/retours-essai.test.mjs` : avec 100 pondeuses, une collecte sort
10 kg à 0,1 kg de ration, marqués automatiques. Un aliment à 1 kg de ration et
5 kg de stock ne sort que 5 kg, et la note le dit. Une consommation déjà saisie
n’est pas doublée, et un stock vide ne sort rien.
