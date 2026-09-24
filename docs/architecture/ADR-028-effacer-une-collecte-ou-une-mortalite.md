# ADR-028 : Une collecte ou une mortalité s’efface, et le journal le garde

**Statut** : acceptée
**Date** : 2026-09-24
**Liée à** : [ADR-003](ADR-003-evenements-source-de-verite.md), [ADR-016](ADR-016-cloture-mensuelle.md), [ADR-025](ADR-025-organisation-de-demonstration.md), [ADR-027](ADR-027-le-responsable-distribue-les-gestes.md)

## Contexte

Une collecte saisie deux fois sur le mauvais jour, une mortalité tapée
« 200 » au lieu de « 20 », des saisies faites pour montrer l'application au
gestionnaire : aujourd'hui, rien de cela ne s'enlève. La collecte se
corrige, mais ne disparaît pas. La mortalité ne se corrige pas du tout :
l'ADR-003 prévoyait un événement inverse portant `reverses_event_id`, que
l'application n'a jamais proposé.

L'exploitant ne veut pas d'une contre-écriture. Pour lui, une collecte
fantôme est une ligne en trop dans son historique, et une mortalité inverse
est une deuxième ligne fausse qui corrige la première.

## Décision

**La collecte d'œufs et la mortalité s'effacent réellement.** La ligne sort
de la base, et donc de tous les calculs.

| Condition | Où elle est tenue |
| --- | --- |
| Deux tables seulement : `egg_collections`, et `livestock_events` de type `mortality` | policy `delete` |
| Celui qui porte le bloc Collecte, ou un responsable | policy `delete` |
| Le mois n'est pas clôturé (ADR-016) | déclencheur `before delete` |
| L'abonnement n'est pas échu | déclencheur `before delete` |
| La démonstration ne s'efface pas (ADR-025) | personne n'en est membre |

**Chaque effacement laisse une ligne dans `audit_log`**, avec le contenu
effacé dans `before_data`. La saisie disparaît de l'application ; le fait
qu'elle a existé, qui l'a effacée et quand ne disparaissent pas. Le
journal reste lisible par le responsable.

Le responsable efface même sans le bloc Collecte : il ne saisit pas
forcément, mais c'est lui qui nettoie ce qu'un membre a mal saisi.

### Pourquoi ces deux gestes, et pas les autres

Effacer une mortalité ne peut qu'augmenter l'effectif ; effacer une
collecte ne touche ni l'effectif ni les stocks. Aucun des deux ne peut
rendre un autre chiffre impossible.

Un arrivage, une réforme, une mise en ponte ou un transfert, si. Effacer
l'arrivage de 3 000 poussins d'une ferme qui en a déjà mis 2 000 en ponte
rend l'effectif négatif. Ils restent hors de cette décision.

Les ventes et dépenses ne sont pas concernées : elles s'annulent déjà
(ADR-016), et une vente peut avoir émis une facture numérotée.

### La plateforme passe outre

La suppression définitive d'une ferme ou d'une organisation efface aussi
ses collectes et ses événements. Le déclencheur la laisse passer, comme
`assert_period_open` le fait déjà : l'ADR-004 ne lui ouvre aucune policy,
elle n'atteint ces lignes que par ses fonctions de suppression. Ces
effacements n'écrivent pas une ligne d'audit par saisie : la suppression
trace déjà son propre geste.

## Conséquences

* L'ADR-003 reste vraie pour tout le reste : l'effectif se calcule depuis
  les événements, et aucun agrégat n'est stocké. Ce qui change est qu'un
  événement faux peut cesser d'exister.
* Un effacement ne se défait pas. L'écran demande confirmation, et le
  contenu reste lisible dans le journal pour qui voudrait le ressaisir.
* Si le réseau tombe, l'écran dit que rien n'a été effacé. La ligne reste
  affichée tant que le serveur n'a pas répondu.
