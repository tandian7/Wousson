# ADR-040 : L’équipe Wousson ouvre sur un tableau de bord

**Statut** : acceptée
**Date** : 2026-11-13
**Complète** : [ADR-026](ADR-026-ce-que-voit-l-equipe-wousson.md)
**Liée à** : [ADR-004](ADR-004-acces-support-plateforme.md), [ADR-005](ADR-005-navigation-par-role.md), [ADR-038](ADR-038-stripe-pilote-le-cycle.md)

## Contexte

Depuis l’inscription en libre-service (ADR-023) et le paiement par carte
(ADR-038, remplacée par l’ADR-054), les clients entrent et paient sans que l’équipe Wousson les
voie passer. Sa console liste les organisations, les fermes et les
abonnements un par un ; elle ne dit nulle part combien de clients sont
entrés ce mois-ci, combien ont commencé à saisir, ni ce que Wousson a
encaissé.

L’ADR-026 a fixé ce que l’équipe peut voir : le compte, la facturation et
l’usage, jamais la ferme. Elle prévoyait un pilotage par organisation,
qui n’a pas été construit.

## Décision

**L’administrateur Wousson ouvre sur un tableau de bord global.** Une
fonction `platform_dashboard()`, `security definer`, réservée à
`app.platform_admins`, rend en un appel :

| Bloc | Ce qu’il rend |
| --- | --- |
| Clients | organisations, nouvelles sur 30 jours et sur les 30 précédents, activées, actives sur 7 et 30 jours, payantes, fermes ouvertes, membres actifs |
| Abonnements | en essai, actifs, en relance, en lecture seule, sans abonnement ; essais finissant sous 7 jours, résiliations programmées |
| Ventes | par devise : revenu mensuel récurrent, encaissé ce mois-ci, le mois dernier, au total ; les dix derniers règlements |
| Douze mois | inscriptions et encaissements par mois, mois vides compris |
| Usage | nombre de saisies sur 30 jours, par type |

**Les seuls montants sont ceux que Wousson encaisse.** Ils viennent de
`subscription_payments`, la facturation de Wousson, pas de la comptabilité
d’une ferme. Tout le reste est un comptage. Aucune valeur d’exploitation
ne sort : ni œufs, ni effectif, ni montant d’une vente. La frontière de
l’ADR-026 ne bouge pas.

**C’est une fonction, pas une policy.** Une policy ouvrirait les lignes ;
la fonction ne rend que ce qu’elle calcule (ADR-004).

**L’état d’un abonnement se lit comme le verrou d’écriture le lit.** Un
essai échu reste `trialing` dans la table. Le tableau de bord le compte
« en lecture seule », parce que `app.organization_write_locked` le dit
fermé. Chaque organisation a un état, et un seul.

**Rien n’est converti.** Une ligne par devise encaissée (ADR-033).

**Le revenu mensuel récurrent** est le dernier règlement encaissé de
chaque abonnement ouvert, ramené au mois. Un abonnement prolongé à la main
par l’équipe, sans règlement, n’y entre pas.

**Rien n’est stocké.** Tout est calculé à la demande (ADR-003, ADR-010).
Les mois sont ceux du calendrier UTC.

### Navigation

Le tableau de bord devient le premier onglet de l’administrateur, donc son
écran d’ouverture : Pilotage, Clients, Fermes, Paiement, Compte. La barre
ne tient que cinq onglets (ADR-005). Le Support, ouvert lors d’un
incident, quitte la barre pour « Autres fonctionnalités » ; il reste dans
le groupe Plateforme de la barre latérale.

La route porte `organizations.manage`, comme le reste de la console.
Aucune permission nouvelle.

## Conséquences

**Le « pilotage » de l’ADR-026 existe, sous forme globale.** Le détail par
organisation (première et dernière saisie de chaque client) reste à
construire quand il faudra relancer un client précis.

**Le calcul parcourt les tables de saisie à chaque ouverture.** C’est
acceptable au volume actuel. S’il devient lent, la réponse est un index
sur `created_at`, pas un agrégat stocké.

## Vérifications

* `platform_dashboard()` refuse un responsable, un gestionnaire et un
  visiteur anonyme.
* Aucune clé rendue ne porte une valeur d’exploitation.
* Un règlement encaissé entre dans le mois en cours, le total, le revenu
  récurrent et les derniers règlements.
* Un essai échu passe des abonnements ouverts aux comptes en lecture
  seule.
* La somme des états d’abonnement égale le nombre d’organisations.
