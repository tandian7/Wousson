# ADR-037 : Un arrivage se corrige, s’annule ou s’efface, sans que l’effectif passe sous zéro

**Statut** : acceptée
**Date** : 2026-10-14
**Liée à** : [ADR-003](ADR-003-evenements-source-de-verite.md), [ADR-016](ADR-016-cloture-mensuelle.md), [ADR-021](ADR-021-le-cheptel-se-compte-en-deux-categories.md), [ADR-027](ADR-027-le-responsable-distribue-les-gestes.md), [ADR-028](ADR-028-effacer-une-collecte-ou-une-mortalite.md)

## Contexte

Un gestionnaire a saisi 40 morts comme un arrivage : l’effectif a monté
de 40 au lieu de baisser. Rien ne permettait de reprendre cette ligne.
L’ADR-028 avait laissé l’arrivage de côté, parce qu’effacer un arrivage
peut rendre l’effectif négatif : effacer 3 000 poussins arrivés, dont
2 000 ont déjà été mis en ponte, laisse −2 000 poussins.

## Décision

**Trois gestes sur un arrivage, mois ouvert.**

| Geste | Effet | Mise en place initiale |
| --- | --- | --- |
| Modifier | nombre, date, éclosion, note ; la ligne est réécrite | oui |
| Annuler | la ligne reste, barrée, et ne compte plus nulle part | non |
| Supprimer | la ligne sort de la base, comme une mortalité (ADR-028) | non |

La mise en place initiale porte l’éclosion, donc l’âge du cheptel : elle
se corrige, mais ne disparaît pas.

**L’effectif ne passe jamais sous zéro, et c’est PostgreSQL qui le
refuse.** Après chaque geste, la base recalcule l’effectif de la
catégorie à chaque date portant un événement, depuis la plus ancienne
date touchée. Si l’un d’eux devient négatif, le geste est refusé :
« l’effectif des poussins passerait à −120 le 03/10/2026 ». C’est le
contrôle que la mise en ponte fait déjà.

Un historique déjà négatif, une mortalité saisie avant son arrivage par
exemple, ne bloque pas toute correction. La base compare le point bas
d’avant et d’après le geste : seul un geste qui l’aggrave sous zéro est
refusé. Augmenter un arrivage passe donc toujours.

**Annuler, c’est `cancelled_at`.** Les fonctions qui comptent
(`farm_populations`, `farm_totals`, `farm_population_at`,
`livestock_by_period`) ignorent la ligne annulée. Une annulation ne se
défait pas : il reste à saisir l’arrivage à nouveau.

**Mêmes personnes que pour saisir un arrivage** : le responsable, ou le
porteur du bloc Collecte (ADR-027). L’application lit
`livestock.movement.create`, la permission qui ouvre déjà l’arrivage.

**La modification et l’annulation passent par des fonctions**,
`correct_livestock_arrival` et `cancel_livestock_arrival`. La table n’a
toujours aucune policy `update`. La suppression passe par la policy
`delete` de l’ADR-028, élargie aux arrivages hors mise en place.

**Chaque geste laisse une ligne dans `audit_log`** : l’ancienne version
dans `before_data`, pour la modification, l’annulation et la
suppression.

## Ce que cette décision ne fait pas

**Ni mortalité, ni réforme, ni transfert ne se modifient.** La mortalité
s’efface déjà (ADR-028). Le transfert et la mise en ponte écrivent deux
lignes liées, et la réforme touche aux ventes : chacun demanderait sa
propre décision.

**Deux appareils simultanés ne sont pas sérialisés.** Une mortalité
saisie au moment exact où un arrivage est baissé peut passer les deux
contrôles. Le risque est celui de toute saisie de cheptel aujourd’hui.

## Les neuf questions

| Question | Réponse |
| --- | --- |
| Multi-tenant | Les fonctions lisent l’organisation de l’arrivage et vérifient la ferme de l’appelant. |
| Idempotent | Réécrire les mêmes valeurs ne change rien. Annuler une ligne déjà annulée rend l’annulation existante. |
| RLS | Aucune policy `update`. La policy `delete` est élargie, sous la même condition de rôle. |
| Web / Android / iOS | Un menu sur chaque arrivage de l’écran Cheptel. |
| Testable | La garde se teste en transaction annulée. |
| Auditable | `audit_log` garde la version d’avant chaque geste. |
| Abonnements | Les déclencheurs d’abonnement et de clôture couvrent déjà `update` et `delete`. |
| Réseau tombé | L’écran dit que rien n’a changé. La ligne reste telle quelle tant que le serveur n’a pas répondu. |
| Deux appareils | Voir plus haut : non sérialisé, comme toute saisie de cheptel. |
