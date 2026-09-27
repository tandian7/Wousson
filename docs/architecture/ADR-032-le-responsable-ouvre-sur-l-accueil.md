# ADR-032 : Le responsable ouvre sur l’accueil, qui porte l’argent du mois

**Statut** : acceptée
**Date** : 2026-09-27
**Liée à** : [ADR-005](ADR-005-navigation-par-role.md), [ADR-007](ADR-007-navigation-web-groupee.md), [ADR-010](ADR-010-suivi-par-periode.md), [ADR-012](ADR-012-alertes-calculees-a-la-demande.md), [ADR-021](ADR-021-le-cheptel-se-compte-en-deux-categories.md), [ADR-027](ADR-027-le-responsable-distribue-les-gestes.md)

## Contexte

Le responsable avait trois onglets : Effectif, Finances, Production. Chacun
répondait à une question, mais aucun ne disait si la journée allait bien :
il fallait ouvrir les trois pour le savoir. Marges, Bilan et Créances
n’étaient atteignables qu’en touchant un indicateur précis. L’aliment et
son stock n’avaient plus aucun écran chez lui depuis la suppression de
`/dashboard`.

L’ancien tableau de bord avait été retiré parce qu’il empilait les quatre
dimensions sans hiérarchie. Le besoin, lui, n’a pas disparu : on veut une
seule vue qui réponde à « est-ce que tout va bien ? ».

## Décision

**La barre du responsable devient Accueil, Cheptel, Ponte, Argent, Compte.**

* **Accueil** (`/home`, `reports.read`) répond à « est-ce que tout va
  bien ? ». On y trouve le taux de ponte du dernier jour collecté et sa
  tendance sur sept jours, les œufs du jour, le cheptel par catégorie,
  l’argent du mois et les alertes non lues (ADR-012). L’argent du mois,
  ce sont les ventes, les dépenses, la marge, les créances et le coût
  d’une alvéole. Le bilan n’y figure pas : il se clôt une fois par mois,
  et se trouve dans « Autres fonctionnalités ». Chaque chiffre ouvre sa
  liste, sur le mois en cours. L’écran ne produit aucun chiffre : tous
  viennent des fonctions d’agrégat déjà en place (ADR-010).
* **Cheptel** (`/livestock`) et **Ponte** (`/production`) sont les écrans
  existants, inchangés.
* **Argent** ouvre la liste des ventes (`/sales`).

**L’écran « Vue d’ensemble » (`/finance`) disparaît.** Ses indicateurs
sont passés dans l’accueil : le garder aurait montré deux fois les mêmes
chiffres, à un onglet d’écart.

**Le stock d’aliment devient un écran à part** (`/stock-aliment`,
`inventory.read`) : ce qui reste, et combien de jours cela tient, par
catégorie nourrie (ADR-021). Le responsable n’avait plus aucun écran pour
le lire. Il se trouve dans « Autres fonctionnalités » et, sur grand écran,
dans le bloc Ferme.

**Aucun onglet Collecte chez le responsable.** Celui qui porte le bloc
Collecte (ADR-027), l’éleveur seul notamment, le trouve dans « Autres
fonctionnalités » et dans la barre latérale. La navigation seule change :
ses droits restent ceux de ses blocs.

Sur grand écran (ADR-007), Accueil ouvre la barre latérale, dans un
groupe sans titre. Suivent trois blocs : **Ferme** (cheptel, ponte, aliment),
**Finances** et **Organisation** (fermes et utilisateurs). Dans le bloc
Finances, Ventes et Dépenses exigent désormais `finance.read`, comme
Créances : le responsable y lit les listes qu’il ouvre sur téléphone.
Un membre sans bloc Ventes ni Dépenses les voit en lecture, ce que la
base lui permet déjà (ADR-027).

Hors ce point, le gestionnaire ne change pas.

## Conséquences

* La disposition `farmManagerOperating` disparaît. La phrase de l’ADR-027
  « le responsable qui s’attribue la collecte voit Collecte en premier »
  ne tient plus.
* `/history` et `/collection` se rattachent à l’onglet Ponte. `/collection` reste dans « Autres fonctionnalités »
  (`alwaysInExtras`), sans quoi le responsable qui porte le bloc la
  perdrait.
* Dépenses, Créances, Marges et Bilan se rattachent à l’accueil.
* L’accueil lit plusieurs sources. Si l’une échoue, seule sa carte le
  dit, sans vider les autres ni afficher un zéro à la place.

## Vérifications

* `navigation_layout_test.dart` : cinq onglets, Accueil en premier, et
  aucun onglet Collecte, même quand le responsable porte le bloc.
* La surface du responsable est listée entrée par entrée. Sans le bloc,
  `/collection` n’y figure pas ; avec lui, elle y figure.
