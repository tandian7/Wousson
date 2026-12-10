# ADR-053 : Un œuf est bon ou cassé

**Statut** : acceptée
**Date** : 2026-12-10
**Liée à** : [ADR-003](ADR-003-evenements-source-de-verite.md), [ADR-010](ADR-010-suivi-par-periode.md), [ADR-046](ADR-046-le-stock-d-oeufs.md), [ADR-052](ADR-052-saisir-par-whatsapp.md)
**Modifie** : [ADR-046](ADR-046-le-stock-d-oeufs.md), pour le calcul du stock d’œufs

## Contexte

Les œufs sales sont entrés dans Wousson en août 2026. Ils venaient d’une
description de la saisie de l’agent terrain (« avec les cassés et les sales »),
écrite avant le premier essai, et non d’une demande venue du terrain.

Sur le terrain, la distinction n’existe pas : un œuf sale se nettoie et se
vend. Pourtant, chaque collecte la demande, dans l’application comme sur
WhatsApp, où elle coûte une question et une réponse de plus à chaque saisie.

Au 10 décembre 2026, 331 collectes sont enregistrées en production. Une seule
porte des œufs sales : un œuf, le 18 novembre 2026, dans un mois qui n’est pas
clôturé.

## Décision

**Un œuf ramassé est bon ou cassé.** Les œufs bons sont le total moins les
cassés. Ce sont eux qui se vendent. Le stock d’œufs de l’ADR-046 devient : bons
ramassés jusqu’au jour, moins les œufs vendus jusqu’au jour.

**L’œuf sale déjà enregistré redevient bon.** Il n’est pas reversé dans les
cassés : il se serait nettoyé et vendu. La collecte du 18 novembre garde son
total et ses cassés. Le stock d’œufs de sa ferme gagne un œuf à partir de
cette date.

**Aucune collecte n’est réécrite.** L’œuf redevient bon parce que plus aucun
calcul ne lit la colonne, puis il disparaît avec elle. Le réécrire aurait
demandé de passer outre la garde d’abonnement : l’organisation qui le porte
a un abonnement échu, et cette garde ne connaît pas d’exception.

**La notion disparaît partout** : saisie et correction de collecte, affichage
des collectes, suivi par période, stock d’œufs, conversation WhatsApp, site
public en français et en anglais, documentation. Le taux de perte « cassés et
sales » n’était affiché nulle part : il disparaît aussi.

**Le retrait se fait en deux migrations.** L’application Web en ligne envoie la
colonne `dirty` à chaque collecte. Supprimer la colonne avant que la nouvelle
version soit en ligne ferait refuser toutes les collectes pendant la CI, qui
dure environ une heure, puis jusqu’au build de `main`. Une collecte refusée
est une donnée perdue.

1. **Avec ce chantier, avant la fusion** : le stock d’œufs et
   `production_by_period` cessent de lire la colonne. Elle
   reste en base, sans effet. Une valeur envoyée entre-temps par l’ancienne
   version n’est pas refusée : elle est ignorée, et ses œufs comptent comme
   bons, ce qui est la règle désormais.
2. **Dans la PR suivante**, une fois le build de `main` en ligne et la fonction
   WhatsApp redéployée : suppression de la colonne. Les contraintes ne portent
   plus que sur les cassés : jamais négatifs, jamais plus nombreux que le
   total.

**Les migrations déjà appliquées gardent le mot.** Elles ne se modifient pas.
Celle de l’organisation de démonstration, retirée depuis (ADR-031), en fait
partie.

## Conséquences

* Un œuf sale qu’on ne peut pas vendre se déclare cassé.
* La collecte demande quatre nombres au lieu de cinq. Sur WhatsApp, une
  question et une réponse de moins par saisie (ADR-052).
* `production_by_period` ne rend plus de colonne `dirty`. Son type de retour
  change : la fonction est recréée, pas remplacée.
* La première migration se défait sans perte. La seconde non : la colonne
  disparaît, avec les valeurs qu’elle porte encore. Aucun calcul ne les lisait
  plus depuis la première.

## Vérifications

* Tests base : le stock d’œufs ne retranche que les cassés et les ventes ; une
  collecte avec une valeur `dirty` héritée compte ses œufs comme bons ;
  `production_by_period` ne rend plus que les cassés.
* Application : aucun champ, libellé ni affichage d’œufs sales. Le contrôle du
  français et la parité avec le site public restent verts.
* WhatsApp : la conversation passe des cassés au récapitulatif, et le
  récapitulatif ne mentionne plus que les cassés.
