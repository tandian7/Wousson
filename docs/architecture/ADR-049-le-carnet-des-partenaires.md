# ADR-049 : Le carnet des partenaires

**Statut** : acceptée
**Date** : 2026-11-23
**Liée à** : [ADR-016](ADR-016-cloture-mensuelle.md), [ADR-027](ADR-027-le-responsable-distribue-les-gestes.md), [ADR-036](ADR-036-l-achat-d-aliment-entre-en-stock.md), [ADR-044](ADR-044-la-vente-de-reforme-sort-du-cheptel.md), [ADR-048](ADR-048-le-justificatif-suit-la-depense.md)

## Contexte

Un client n’existe aujourd’hui que comme texte libre sur chaque vente
(`customer_name`, `customer_phone`), et un fournisseur comme texte sur chaque
dépense (`supplier`). Le gestionnaire retape le nom à chaque saisie. « Mamadou »
et « mamadou » font deux débiteurs dans l’écran Créances, et rien ne relie un
client à ses achats.

La relance des créances et les exports ont besoin d’un client identifié. Une
créance qu’on ne peut rattacher à personne ne se relance pas.

Deux défauts du code actuel pèsent sur la décision :

* Une vente et son règlement partent en deux écritures séparées. Le serveur ne
  sait jamais, au moment de la vente, qu’elle est à crédit. Si le règlement
  échoue, la vente reste en créance sans que personne le voie.
* La garde de clôture (ADR-016) refuse toute modification d’une ligne d’un mois
  clos, quelle que soit la colonne modifiée.

## Décision

### Une fiche par partenaire, à l’organisation

**Une table `contacts`**, portée par l’organisation et non par la ferme : un
client qui achète dans deux fermes reste une seule personne, avec un seul reste
dû. Une fiche porte un nom, un téléphone, une localité et des notes. Elle est
cliente, fournisseuse, ou les deux.

**Le téléphone est au format international** (`+` suivi de 7 à 15 chiffres),
vérifié par une contrainte. L’écran propose l’indicatif du pays de
l’organisation. Si deux fiches ont le même numéro, l’écran prévient sans
bloquer : au téléphone familial ou de boutique, deux personnes partagent souvent
un numéro.

**Lire le carnet demande la lecture des finances.** Une fiche contient des
données personnelles. Elle est commune à toute l’organisation, mais son
historique et son reste dû ne montrent que les fermes que le membre voit :
`sale_balances` filtre déjà par ferme.

**Écrire demande le bloc Ventes ou le bloc Dépenses**, depuis le carnet ou
directement depuis le formulaire. Archiver et fusionner sont réservés au
responsable.

### La saisie rattache, et copie

**Ventes et dépenses reçoivent un `contact_id` facultatif.** À la saisie, la
vente copie le nom et le téléphone de la fiche dans `customer_name` /
`customer_phone`, et la dépense copie le nom dans `supplier`. Ces copies sont ce
qu’imprime la pièce. Renommer une fiche ne réécrit pas une vente passée.
L’historique de la fiche passe par `contact_id` et montre tout, quel que soit le
nom écrit à l’époque.

**Le prix proposé est le dernier pratiqué** avec ce client pour le même type de
vente. Il reste modifiable. Une moyenne mélangerait les anciens tarifs.

**La recherche se fait dans l’application.** Elle charge le carnet de
l’organisation, déjà filtré par RLS, et filtre à chaque lettre tapée, sans
tenir compte des accents ni des majuscules. Elle porte aussi sur le téléphone.
Une organisation compte quelques dizaines à quelques centaines de fiches : ni
extension ni appel réseau par lettre. Un index s’ajoutera quand un client
dépassera quelques milliers de fiches.

### Une vente à crédit nomme son client

**`record_sale` écrit la vente et son règlement dans une transaction.** Elle
refuse une vente qui laisse un reste dû sans `contact_id`. Une vente payée en
totalité garde le client facultatif : un client de passage ne doit pas ralentir
la saisie. Les déclencheurs existants (stock d’œufs, réforme, clôture,
abonnement) s’appliquent à l’insertion qu’elle fait, comme aujourd’hui. Le
formulaire de vente passe par elle. L’insertion directe dans `sales` reste
permise pour une vente sans reste dû.

La garde ne vaut qu’à la création. Une vente déjà enregistrée sans fiche reste
valide, et l’écran propose de la rattacher.

### Rattacher ne change aucun montant

**`contact_id` se modifie même dans un mois clos.** La garde de clôture laisse
passer une modification qui ne touche que `contact_id` et les colonnes de suivi
(`updated_at`, `updated_by`, `version`). Le journal d’audit garde la trace. C’est
la même logique que la pièce jointe ajoutée après la clôture (ADR-048) : sans
elle, la fusion échouerait dès qu’une vente tombe dans un mois clos, et
l’historique d’un client resterait incomplet.

**Créer une fiche depuis « clients trouvés dans vos ventes » rattache les ventes
qui portent exactement ce nom**, sans tenir compte des majuscules ni des espaces
superflus. Sinon, la fiche afficherait zéro reste dû alors que l’écran Créances
montre la dette sous ce nom. Les noms approchants (« Mamadou D. ») se
rattachent ensuite par une fusion. Rien ne se fait par migration : écrire
automatiquement dans des données réelles fabriquerait des doublons.

**La fusion est définitive.** `merge_contacts` fait passer ventes et dépenses de
la fiche absorbée à la fiche conservée, réunit les rôles et les notes, puis
efface la fiche absorbée. Le tout se fait dans une transaction, avec une trace
dans `audit_log`.

**Une fiche se retire selon son usage.** Une fiche jamais rattachée s’efface.
Une fiche rattachée s’archive : elle sort des suggestions et reste dans
l’historique.

### Ce que montre une fiche

* **Client** : historique des achats, total acheté, reste dû par ferme, date du
  dernier achat, prix moyen de l’alvéole.
* **Fournisseur** : historique des dépenses et, pour l’aliment entré en stock
  (ADR-036), le prix moyen et le dernier prix au kg.

Chaque chiffre se calcule à la lecture, à partir des ventes, des règlements et
des mouvements de stock. Rien n’est stocké sur la fiche.

## Conséquences

* Le carnet entre dans le groupe Finances, à côté de Ventes, Dépenses et
  Créances, avec une page par fiche.
* L’import depuis les contacts du téléphone est reporté : il demanderait un
  paquet de plus, une permission examinée par les stores, et n’existe pas sur le
  Web.
* L’alerte de hausse de prix fournisseur est reportée. Si elle vient, elle
  suivra l’ADR-012, avec un seuil réglable.
* Les ventes et dépenses anciennes sans fiche restent telles quelles. Le reste
  dû d’une vente sans fiche apparaît dans Créances sous son nom écrit, comme
  aujourd’hui.

## Vérifications

Tests base :

* Une fiche se crée avec le bloc Ventes ou le bloc Dépenses, pas sans. Un
  membre d’une autre organisation ne la lit pas.
* Un téléphone mal formé est refusé.
* `record_sale` sans fiche et avec un reste dû est refusée. Payée en totalité,
  elle passe. La vente et son règlement sont écrits ensemble, ou pas du tout.
* `contact_id` se modifie sur une vente d’un mois clos. Le montant, lui, reste
  refusé.
* La création depuis un nom rattache les ventes de ce nom, et seulement
  celles-là.
* La fusion fait passer toutes les ventes et dépenses, efface la fiche absorbée
  et laisse sa trace dans le journal. Un gestionnaire ne fusionne pas.
* Une fiche rattachée ne s’efface pas, elle s’archive.
* Le reste dû d’une fiche, ferme par ferme, égale celui de `sale_balances`.

Côté application : la recherche trouve « Ibrâhîm » en tapant « ibr », et le
formulaire préremplit le téléphone et le dernier prix.
