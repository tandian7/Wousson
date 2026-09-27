# ADR-033 : Le responsable choisit la devise, tant que rien n’est chiffré

**Statut** : acceptée
**Date** : 2026-09-27
**Liée à** : [ADR-016](ADR-016-cloture-mensuelle.md), [ADR-019](ADR-019-fournisseurs-de-paiement-interchangeables.md), [ADR-023](ADR-023-inscription-en-libre-service.md)

## Contexte

Chaque organisation porte une devise (`organizations.default_currency`,
GNF par défaut). Chaque saisie la reprend, et chaque montant enregistré
garde la sienne. Seule l’équipe plateforme pouvait la changer, en SQL :
`set_operational_settings` s’arrêtait volontairement à deux colonnes.

Depuis l’inscription en libre-service (ADR-023), des fermes hors de
Guinée arrivent : Sénégal, Côte d’Ivoire, Cameroun, ou une diaspora qui
compte en euros. Elles se retrouvent en GNF sans pouvoir en sortir.

Wousson ne convertit jamais un montant. Une ferme qui passerait du GNF au
franc CFA en cours de route aurait des dépenses dans une devise et des
ventes dans l’autre : sa marge et son coût par alvéole ne voudraient plus
rien dire, et rien ne le signalerait.

## Décision

**Le responsable choisit la devise dans ses réglages d’exploitation,
parmi cinq : GNF, XOF, XAF, EUR, USD.** XOF est le franc CFA d’Afrique
de l’Ouest, XAF celui d’Afrique centrale. Ce sont deux monnaies
distinctes, d’où deux entrées. La liste est une contrainte de la colonne :
en ajouter une se fait par une migration.

**Le choix se verrouille au premier montant.** Dès qu’une dépense, une
vente, un règlement ou un achat de stock chiffré existe dans
l’organisation, `set_organization_currency` refuse, et l’écran affiche le
sélecteur éteint avec la raison. Un changement après coup passe par le
support, qui décide avec le client du sort des montants existants.
L’application ne tranche jamais cela seule.

**Tout montant nouveau est dans la devise de l’organisation.** Un
déclencheur refuse l’insertion d’un montant dans une autre devise. Il lit
la ligne de l’organisation en `for share`, ce qui le sérialise avec le
changement de devise, qui la verrouille en `for update`. Deux appareils,
l’un qui change la devise, l’autre qui saisit une dépense avec l’ancienne
restée en mémoire : l’un des deux attend l’autre, et le second reçoit un
refus explicite. Jamais de mélange silencieux.

**L’euro et le dollar ont des centimes.** Les montants s’affichent et se
saisissent avec deux décimales dans ces devises, sans décimale en GNF,
XOF et XAF. La base stockait déjà `numeric(14, 2)` : seul l’affichage
arrondissait.

**L’abonnement n’en dépend pas.** Sa devise se déduit des tarifs publiés
et du fournisseur (ADR-019), pas de la devise de l’organisation.

## Conséquences

* Une organisation déjà chiffrée garde sa devise. Les données existantes
  ne bougent pas.
* Le gestionnaire ne la change pas : le réglage exige
  `organizations.settings`, comme le délai des créances.
* Un appareil resté sur l’ancienne devise voit sa saisie refusée avec un
  message qui demande de recharger l’application. C’est voulu : mieux vaut
  un refus qu’un montant faux.
* Choisir la devise dès l’inscription reste possible plus tard. Tant
  qu’aucun montant n’est saisi, le réglage suffit.
