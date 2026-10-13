# ADR-036 : L’achat d’aliment entre en stock par la dépense, et un mouvement se corrige sans s’effacer

**Statut** : acceptée
**Date** : 2026-10-13
**Liée à** : [ADR-003](ADR-003-evenements-source-de-verite.md), [ADR-016](ADR-016-cloture-mensuelle.md), [ADR-021](ADR-021-le-cheptel-se-compte-en-deux-categories.md), [ADR-027](ADR-027-le-responsable-distribue-les-gestes.md), [ADR-033](ADR-033-le-responsable-choisit-la-devise.md), [ADR-034](ADR-034-stocks-et-sorties-sur-une-page.md)

## Contexte

Un sac d’aliment acheté se saisissait deux fois : une dépense dans
Argent, puis une entrée « Achat » dans Stocks. Rien ne reliait les deux.
Une saisie oubliée faussait soit le stock, soit la marge. Une saisie
doublée faussait l’autre, et rien ne le signalait.

`expenses.inventory_movement_id` existait depuis la première migration,
avec une contrainte d’unicité, mais aucun code ne le posait.

Trois autres manques :

* Il n’existait pas de « stock initial ». Un article démarrait par un
  « Achat » qui n’en était pas un, et rien n’empêchait de le refaire.
* Un mouvement ne se corrigeait pas. Il se contre-passait en entier puis
  se ressaisissait. La trace disait deux choses fausses avant de dire la
  vraie.
* Une sortie d’aliment se rattachait à la catégorie que l’article nourrit
  (ADR-021). Un même sac donné une fois aux poussins était compté pour les
  pondeuses.

### Ce que le coût par alvéole lit réellement

`production_cost_by_period` divise les **dépenses confirmées** de la
période, pondeuses et communes, par les alvéoles produites. Il ne lit pas
`inventory_movements.unit_cost`. Ce coût unitaire est affiché, il n’entre
dans aucun calcul.

Relier l’achat au stock ne change donc pas la formule, et ne peut pas
compter deux fois le même sac : la dépense est comptée une fois, comme
avant, et le mouvement n’est jamais valorisé.

## Décision

### L’achat d’aliment passe par Dépenses

**Une dépense de catégorie Aliment désigne un article et une quantité.**
Elle est enregistrée et confirmée en un geste, comme toute dépense depuis
l’ADR-016. Il n’y a pas de brouillon. Dans la même transaction,
`record_feed_purchase` écrit la dépense et une entrée de stock `purchase`.
L’entrée porte `expense_id`, et la dépense désigne l’entrée par
`inventory_movement_id`. Un index partiel n’admet qu’une entrée initiale
par dépense. L’unicité de `inventory_movement_id`, déjà présente, n’admet
qu’une dépense par entrée. Le `operation_id` de la feuille rend l’appel
rejouable : un second envoi rend la dépense déjà écrite.

**Le serveur convertit, le client affiche.** La saisie se fait en
conditionnements : `package_count` × `package_size` dans `package_unit`.
Par exemple 10 sacs × 50 kg, ou 1,5 tonne sans contenant. Le serveur
calcule le facteur vers l’unité de l’article et refuse toute conversion
entre dimensions : un kilogramme ne devient jamais un litre. Seuls
kg ↔ tonne passent d’une unité à l’autre. Les autres unités ne se
convertissent qu’en elles-mêmes. La dépense garde le conditionnement, le
facteur et la quantité finale.

**Le coût unitaire est le montant divisé par la quantité reçue**, arrondi
à quatre décimales, dans la devise de l’organisation (ADR-033). Aucune
méthode de valorisation n’est introduite : ni FIFO, ni coût moyen, ni
dernier prix.

**Le champ « Rattachée à » reste une affectation financière.** Il ne choisit
pas de stock : la ferme n’en a qu’un.

### Ce qui est déjà en base ne bouge pas

Aucune ligne existante n’est réécrite. Les anciennes dépenses d’aliment
n’ont ni article ni quantité, et une modification ne peut pas leur en
ajouter : les colonnes d’achat ne se posent qu’à la création, par
`record_feed_purchase`. Une ancienne dépense se corrige donc comme avant,
sans jamais produire de mouvement. Les anciens « Achat » saisis à la main
restent dans l’historique, avec l’origine « Manuel ».

### Une dépense liée se corrige par Dépenses, jamais par Stocks

Un déclencheur refuse toute modification directe d’une dépense liée. Le
chemin passe par deux fonctions :

* `correct_feed_purchase` écrit la différence de quantité dans un
  mouvement correctif, d’entrée ou de sortie, qui porte `expense_id` et
  `corrects_movement_id`. Une correction du seul montant ne touche pas au
  stock. Chaque correction est tracée dans `audit_log`, avec la ligne
  d’avant.
* `cancel_feed_purchase` passe la dépense en `cancelled`, enregistre sa
  justification et écrit un mouvement inverse de l’effet net actuel.
  Une dépense liée ne se rétablit pas : un « Rétablir » ferait rentrer en
  stock une marchandise déjà ressortie. Les autres dépenses gardent leur
  annulation réversible.

Corriger ou annuler un achat déjà consommé est refusé : le stock
deviendrait négatif (ADR-034).

### Les motifs manuels

**Entrée** : stock initial, correction en hausse, transfert entrant.
« Achat » n’est plus proposé, et le serveur refuse un `purchase` écrit par
un client.

**Sortie** : consommation, perte, correction en baisse, transfert
sortant.

**Le stock initial est une correction en hausse marquée `is_opening`.**
Il n’est permis que sur un article qui n’a encore aucun mouvement, et un
index partiel n’en admet qu’un par article. Un article existant, déjà
mouvementé, est donc considéré comme initialisé, sans migration de
données. Un stock revenu à zéro ou un stock initial annulé ne redonnent
pas le droit d’en refaire un.

*Pourquoi pas une valeur d’enum `opening` ?* Elle obligeait à recréer
`inventory_movement_type` et à reprendre six endroits qui listent les
entrées : la vue des niveaux, la numérotation des bons, la garde de stock
et `feed_by_period`. Le drapeau ne change aucun de ces calculs : un stock
initial est une entrée.

**La justification est obligatoire** sur les corrections, les pertes et
les transferts. Une contrainte `not valid` l’impose aux lignes nouvelles,
sans juger les anciennes. Le coût unitaire reste facultatif. Absent, il
reste nul et ne vaut jamais zéro.

**La consommation porte une destination** : pondeuses, poussins ou
commune. L’écran la préremplit avec la catégorie de l’article.
`feed_by_period` la préfère quand elle est posée. Les anciennes sorties,
qui n’en ont pas, restent lues par l’article.

**`feed_by_period` compte l’effet net.** Une correction ou une annulation
compte avec son mouvement d’origine, à sa date et dans sa destination.
Une consommation du 10, corrigée le 13, reste une consommation du 10.
Cela touche aussi les contre-passations écrites avant cette décision :
une sortie annulée ne compte plus comme consommée. Les chiffres
d’aliment des périodes concernées baissent d’autant, et ils deviennent
justes. Le stock, lui, ne bouge pas : la vue des niveaux reste une simple
somme.

### Corriger et annuler un mouvement manuel

`correct_stock_movement` reçoit la quantité réelle. Il compare cette
quantité à l’effet net actuel du mouvement (l’original plus ses
corrections) et écrit la différence dans un mouvement qui porte
`corrects_movement_id`. `cancel_stock_movement` écrit l’inverse de l’effet
net, avec `reverses_movement_id`. Un index unique n’admet qu’une
annulation par mouvement. Les deux fonctions exigent une justification,
verrouillent le mouvement d’origine, sont rejouables par `operation_id`
et refusent tout mouvement venu d’une dépense.

Un client ne pose plus lui-même `reverses_movement_id`,
`corrects_movement_id` ni `expense_id`.

Le mouvement correctif est daté du jour : c’est un fait d’aujourd’hui.
Le reporter à la date d’origine changerait après coup un stock déjà lu,
et heurterait un mois clos.

### Les droits

Aucune permission nouvelle. Corriger ou annuler un mouvement manuel
relève du bloc Stocks : `inventory.update`, qui n’ouvrait jusque-là aucun
geste. Saisir, corriger ou annuler un achat d’aliment relève du bloc
Dépenses : `expenses.create` et `expenses.approve` (ADR-027). Le serveur
le vérifie dans chaque fonction, avec la ferme.

## Ce que cette décision ne fait pas

* **Pas de brouillon** pour la dépense d’aliment : enregistrer veut dire
  « reçu ».
* **Pas de panier** : une dépense, un article.
* **Pas de déduction automatique** des rations : la consommation se saisit.
* **Pas de conversion entre dimensions** : il n’existe ni densité ni poids
  au litre.
* **Pas de recalcul des coûts passés** : le coût par alvéole garde sa
  formule.

## Les neuf questions

| Question | Réponse |
| --- | --- |
| Multi-tenant | Chaque fonction vérifie la ferme et le bloc, puis écrit l’organisation de la ligne. Clés composites inchangées. |
| Idempotent | `operation_id` sur chaque appel. Index uniques sur l’entrée initiale d’une dépense, l’annulation d’un mouvement et le stock initial. |
| RLS | Inchangées. Les écritures liées passent par des fonctions `security definer`, et le client ne peut plus les écrire directement. |
| Web / Android / iOS | Une feuille Flutter. |
| Testable | Tout se vérifie en transaction annulée : `achat-aliment.test.mjs`. |
| Auditable | Rien ne s’efface. Corrections et annulations sont des mouvements liés. Une dépense liée corrigée laisse sa ligne d’avant dans `audit_log`. |
| Abonnements | Les déclencheurs d’abonnement des deux tables s’appliquent. |
| Réseau tombé | La feuille l’affiche. Un nouvel essai rejoue le même `operation_id`. |
| Deux appareils | Verrou sur la dépense ou sur le mouvement d’origine, puis sur l’article (ADR-034). Le second relit l’effet net laissé par le premier. |
