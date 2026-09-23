# ADR-026 : Ce que voit l'équipe Wousson, et ce qu'elle fait

**Statut** : acceptée
**Date** : 2026-09-23
**Remplace** : rien
**Complète** : [ADR-004](ADR-004-acces-support-plateforme.md)
**Liée à** : [ADR-016](ADR-016-cloture-mensuelle.md), [ADR-023](ADR-023-inscription-en-libre-service.md), [ADR-025](ADR-025-organisation-de-demonstration.md)

## Contexte

Tant que l'équipe Wousson ouvrait chaque client, elle le connaissait :
elle l'avait eu au téléphone, avait créé sa ferme, savait s'il saisissait.
Avec l'inscription en libre-service (ADR-023), les clients entrent sans
elle. Elle ne sait plus qui a commencé, qui a décroché, qui abuse de
l'essai.

L'ADR-004 fixe déjà une frontière : `platform_admin` n'a **aucune** policy
sur les tables d'exploitation, et interroger `egg_collections` lui rend
zéro ligne. Elle prévoit un accès de support par une Edge Function
tracée, décidé par l'admin seul, sur motif et ticket.

Le site promet que « l'équipe Wousson n'a aucun accès direct » aux données
d'exploitation. Cette ADR dit ce que l'équipe peut voir sans rompre cette
promesse, et comment elle agit sur un compte.

## Décision

**L'équipe Wousson voit le compte, la facturation et l'usage. Elle ne voit
pas la ferme.**

### Le pilotage : des dates et des comptages, jamais de valeurs

Une fonction `platform_activity()`, `security definer`, réservée à
`app.platform_admins`, rend par organisation :

| Rend | Exemple |
| --- | --- |
| création, abonnement, échéance | inscrite le 02/10, essai jusqu'au 16/10 |
| nombre de fermes, de membres | 1 ferme, 2 membres |
| dernière connexion d'un membre | le 21/10 |
| première et dernière saisie, par type | première collecte le 03/10, dernière le 20/10 |
| nombre de saisies sur 7 et 30 jours, par type | 6 collectes, 1 mortalité |

**Elle ne rend aucune valeur** : ni œufs, ni effectif, ni montant, ni
prix, ni nom de client, ni note. Savoir qu'un client saisit ou ne saisit
plus suffit pour le relancer ; ce qu'il produit et ce qu'il gagne ne
regarde pas l'équipe Wousson.

Elle ignore l'organisation de démonstration (ADR-025).

« Activé » veut dire **une première collecte enregistrée**, lu en base,
jamais déclaré par un écran : c'est la condition que l'assistant d'accueil
vise (ADR-023).

C'est une fonction et non une policy : une policy ouvrirait les lignes,
la fonction ne rend que ce qu'elle calcule. Le chemin qu'interdit
l'ADR-004 reste fermé.

### L'accès de support : le client l'accorde

Quand un diagnostic exige de lire des données d'exploitation, **le
responsable l'accorde lui-même, depuis l'application** :

* en lecture seule ;
* pour une durée bornée, 24 heures par défaut, 7 jours au plus ;
* révocable à tout moment par lui ;
* avec un motif qu'il lit avant d'accepter.

Une table `support_grants` le consigne, sans policy d'écriture pour
l'équipe Wousson : elle ne peut ni se l'accorder, ni le prolonger.
La lecture passe par l'Edge Function de l'ADR-004, qui vérifie en plus
qu'un accord est en cours, et écrit chaque lecture dans `audit_log` avec
`is_platform_actor = true`. Le responsable voit ces lignes.

L'ADR-004 permettait à l'admin de s'ouvrir l'accès sur un motif et un
ticket. **L'accord du client devient une condition.** C'est ce qui garde
vraie la promesse du site.

**Rien de cela n'est construit maintenant.** Comme le voulait l'ADR-004,
la fonction s'écrit au premier besoin réel. Cette ADR fixe la forme
qu'elle prendra ce jour-là.

### La suspension

L'équipe Wousson peut suspendre une organisation, pour abus ou faux
compte. **Une suspension met en lecture seule, elle ne supprime rien et
ne coupe pas la lecture.**

Elle vit dans `organizations` (`suspended_at`, `suspension_reason`), pas
dans l'abonnement : une suspension n'est pas un impayé, et un règlement
qui prolonge l'abonnement ne doit pas la lever sans que personne l'ait
décidé. `app.organization_write_locked` la lit en plus de l'échéance.
Le message levé dit « compte suspendu », pas « abonnement échu ».

Poser ou lever une suspension exige un motif et s'écrit dans `audit_log`.

### Remises et remboursements

Aucun mécanisme nouveau tant que le paiement en ligne est suspendu.
Une remise est une prolongation plus longue par `set_subscription(...,
'manual')` ; un remboursement se fait hors plateforme et marque le
règlement `refunded`. Un code promo n'aurait rien à quoi s'appliquer.

### Export et suppression

**L'export est au responsable, en libre-service.** Un export CSV de toute
son organisation, construit par l'application à partir de ce que ses
policies lui ouvrent déjà : aucune fonction serveur, aucun droit nouveau.

**La suppression se demande, elle ne se décide pas à la place du
client.**

1. Le responsable la demande depuis Paramètres, avec son mot de passe.
   `organizations.deletion_requested_at` est posé.
2. Pendant 30 jours, il peut l'annuler. Tous les membres voient un
   bandeau.
3. Passé ce délai, l'équipe Wousson exécute `delete_organization`, qui
   existe déjà. La fonction refuse désormais une organisation dont la
   suppression n'a pas été demandée, ou dont le délai court encore.

La suppression porte sur l'organisation entière, jamais sur une partie :
retirer un mois ou une ferme d'une comptabilité en fausserait le reste.
La trace de l'acte survit dans `audit_log`, comme aujourd'hui.

**L'équipe Wousson ne supprime jamais une organisation de sa propre
initiative**, même inactive depuis longtemps.

**Une seule exception : l'organisation qui n'a rien saisi.** Un client de
test, un doublon, une inscription abandonnée avant tout geste. Si aucune
table d'exploitation ne porte la moindre ligne pour elle (ni collecte, ni
événement de cheptel, ni mouvement, ni vente, ni dépense, ni règlement,
ni clôture), `delete_organization` l'accepte sans demande ni délai, avec
un motif, comme aujourd'hui. Il n'y a rien à perdre : ce qui disparaît
n'est qu'une coquille. Le contrôle est fait par la fonction, au moment de
la suppression, pas par la console. L'organisation de démonstration n'est
jamais concernée.

### Les grands comptes

L'accompagnement d'une organisation à plusieurs fermes est un service,
pas un plan. `provision_organization` reste pour ouvrir un tel client à
sa place. Le produit n'a qu'un plan (ADR-023).

## Conséquences

**La promesse du site reste vraie**, et elle se vérifie : une ligne
`is_platform_actor` sans accord en cours serait une faute visible.

**L'équipe Wousson pilote à l'aveugle sur les chiffres**, et c'est voulu.
Elle sait qu'un client décroche, pas pourquoi ; pour le savoir, elle lui
parle.

**`delete_organization` change de contrat.** Elle ne supprime plus sur
simple décision de l'équipe, sauf quand l'organisation n'a rien saisi.
Une organisation de test qui a servi à des essais de saisie se supprime
donc comme une autre : son responsable la demande, ou elle attend.

## Vérifications

* `platform_activity()` refuse tout appelant hors `app.platform_admins`,
  et aucune colonne rendue ne porte une valeur d'exploitation.
* Une organisation suspendue refuse l'écriture et garde la lecture ; un
  `set_subscription` ne lève pas la suspension.
* `delete_organization` refuse une organisation sans demande, ou dont la
  demande a moins de 30 jours ; le responsable peut annuler sa demande.
* Elle accepte sans demande une organisation sans aucune saisie, et la
  refuse dès qu'une seule ligne d'exploitation existe, quelle que soit la
  table. Elle refuse toujours l'organisation de démonstration.
* Un gestionnaire ne peut ni demander ni annuler une suppression.
