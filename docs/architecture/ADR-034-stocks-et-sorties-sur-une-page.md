# ADR-034 : Stocks réunit l’inventaire et les sorties, et le stock ne passe jamais sous zéro

**Statut** : acceptée
**Date** : 2026-10-13
**Liée à** : [ADR-003](ADR-003-evenements-source-de-verite.md), [ADR-005](ADR-005-navigation-par-role.md), [ADR-007](ADR-007-navigation-web-groupee.md), [ADR-027](ADR-027-le-responsable-distribue-les-gestes.md)

## Contexte

Le gestionnaire tenait l’aliment sur deux écrans. **Stocks** (`/inventory`)
listait les articles et leurs niveaux. **Aliment** (`/feed`) listait les
sorties d’aliment et portait le bouton « Sortie ». Pour savoir ce qu’il
restait après avoir sorti, il fallait changer de page. Les deux écrans
relèvent pourtant du même bloc de gestes, `inventory` (ADR-027), qui
ouvre à la fois `inventory.create` et `inventory.consume`.

Rien n’empêchait non plus un stock de devenir négatif. Seul le compteur de
la feuille Aliment plafonnait la quantité, en silence. Une perte saisie
depuis Stocks, ou deux appareils qui sortent le même sac au même moment,
passaient sans contrôle, et `inventory_levels` affichait « −30 kg ».

## Décision

**Une seule page, Stocks, à `/inventory`.** En haut, trois chiffres :
articles, alertes de stock, sorties des sept derniers jours. Dessous,
deux blocs de même largeur, côte à côte sur un grand écran et l’un sous
l’autre ailleurs : l’inventaire avec « + Article », et l’historique des
sorties d’aliment avec « + Sortie ». L’entrée Aliment disparaît, et
`/feed` renvoie vers `/inventory`. Aucun accès ne change : les deux pages
demandaient déjà le même bloc.

**L’historique lit les mouvements, pas une seconde liste.** Les sorties
viennent de `inventory_movements`, filtrées par motif et par période côté
serveur. Le niveau de chaque article reste la somme de ses mouvements
(ADR-003). Une sortie enregistrée relit les deux blocs.

**« + Sortie » demande un motif** : consommation, perte, ajustement ou
transfert, les quatre sorties que le schéma connaît déjà. La consommation
reste le choix par défaut.

**Le stock ne passe jamais sous zéro, et c’est PostgreSQL qui le refuse.**
Un déclencheur sur `inventory_movements` verrouille la ligne de l’article,
recalcule son niveau, et refuse toute sortie qui le rendrait négatif :
« stock insuffisant : % disponible, % demandé ». L’écran le dit avant
l’envoi, avec les deux chiffres. Le verrou sérialise deux sorties
simultanées sur le même article : la seconde relit le niveau laissé par la
première.

Une contre-passation d’entrée est une sortie comme une autre. Annuler un
achat déjà consommé est refusé : le stock deviendrait faux.

**Une sortie s’enregistre une seule fois.** La feuille garde le même
`operation_id` d’un essai à l’autre. Si la réponse se perd et que
l’utilisateur réessaie, la contrainte d’unicité retrouve la ligne déjà
écrite au lieu d’en créer une seconde.

### Mise en page, révisée le 2026-10-13 avant tout déploiement

Les deux blocs ne sont plus de même largeur. L’inventaire prend 62 % à
gauche. Le panneau de droite prend 38 % : sans article choisi, il montre
l’historique de toute la ferme (entrées et sorties, ADR-036). Avec un
article choisi, il montre son niveau, Entrée et Sortie, ses
informations et son historique filtré. « Tous les articles » retire le
filtre. Le détail ne s’ouvre plus en feuille : sur un écran étroit, le
panneau passe sous l’inventaire et la page descend jusqu’à lui.

Entrée et Sortie reviennent sur chaque ligne : la page sert surtout à
saisir. En dessous de 900 px de tableau, ce sont deux icônes à infobulle.
Le titre « Stocks » reste celui de la barre du shell. La page commence
par son sous-titre et « + Article ».

## Ce que cette décision ne fait pas

**Pas de temps réel entre appareils.** La page se relit après chaque
opération faite sur l’appareil, et en tirant vers le bas. Écouter Realtime
sur `inventory_movements`, comme la Ponte le fait sur les collectes
(ADR-030), demanderait sa propre publication. Ce sera une décision à part.

**Les stocks déjà négatifs ne sont pas corrigés.** La garde ne réécrit
rien. Un article déjà sous zéro refuse toute nouvelle sortie tant qu’une
entrée ou un ajustement ne l’a pas remis à niveau. C’est le comportement
voulu : sortir d’un stock vide n’a pas de sens.

## Les neuf questions

| Question | Réponse |
| --- | --- |
| Multi-tenant | Aucune table nouvelle. Le déclencheur lit l’article de la ligne insérée, déjà filtrée par RLS. |
| Idempotent | `unique (organization_id, operation_id)`, et un `operation_id` stable par feuille ouverte. |
| RLS | Inchangées. Le déclencheur s’ajoute aux policies, il ne les remplace pas. |
| Web / Android / iOS | Une page Flutter. Deux colonnes au-delà d’une largeur de contenu, une seule en dessous. |
| Testable | La garde se teste en transaction annulée. La page a ses tests de widgets. |
| Auditable | Les mouvements restent immuables. Une erreur se contre-passe. |
| Abonnements | Inchangé : une organisation en lecture seule n’écrit aucun mouvement. |
| Réseau tombé | La sortie échoue et le dit. Elle n’est jamais présentée comme faite. |
| Deux appareils | Le verrou sur l’article les sérialise. Le second est refusé s’il ne reste plus assez. |
