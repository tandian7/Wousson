# ADR-027 : Le responsable distribue les gestes, par blocs

**Statut** : acceptée
**Date** : 2026-09-23
**Remplace** : [ADR-024](ADR-024-le-responsable-peut-aussi-saisir.md)
**Liée à** : [ADR-005](ADR-005-navigation-par-role.md), ~~[ADR-011](ADR-011-le-responsable-saisit-la-collecte.md)~~, [ADR-016](ADR-016-cloture-mensuelle.md), [ADR-020](ADR-020-le-gestionnaire-absorbe-l-agent.md), [ADR-023](ADR-023-inscription-en-libre-service.md)

## Contexte

Les droits sont fixés par le produit : un responsable qui décide, un
gestionnaire qui fait tout le reste (ADR-020). Le terrain est plus varié.
Une ferme emploie un ramasseur qui ne touche pas à la caisse, une autre un
vendeur qui ne compte pas les œufs, une troisième un fils qui fait tout.
Aujourd'hui, la seule façon de confier la collecte à quelqu'un est de lui
confier aussi les ventes, les dépenses et les stocks.

L'ADR-020 l'avait prévu : « le besoin ne sera pas de remettre
`field_agent`, ce sera un rôle restreint, défini par ce que son titulaire
ne doit pas faire ».

L'ADR-024, qui laissait le responsable saisir lui-même par un drapeau,
était un cas particulier de ce besoin. Elle n'a jamais été déployée : on
la remplace avant qu'elle n'existe en production.

## Décision

**Le responsable attribue à chaque membre, lui compris, des blocs de
gestes.** Un bloc regroupe tous les gestes d'un même domaine ; ils se
combinent librement.

| Bloc | Gestes | Tables et fonctions |
| --- | --- | --- |
| **Collecte et cheptel** | collecte et sa correction, mortalité, mise en ponte, réforme, transfert | `egg_collections`, `livestock_events`, `record_laying_start`, `record_farm_transfer` |
| **Aliment et stocks** | entrée, sortie, perte, inventaire, articles | `inventory_items`, `inventory_movements` |
| **Ventes et encaissements** | vente, encaissement, confirmation | `sales`, `payments` |
| **Dépenses** | dépense, confirmation | `expenses` |

Un bloc s'attribue en entier. Pas de case par geste : trente cases ne se
lisent pas sur un téléphone, ne se testent pas dans toutes leurs
combinaisons, et produisent des droits incohérents (« confirme une vente
qu'il ne peut pas saisir »).

### Ce qui ne se délègue jamais

Gérer les membres et leurs blocs, clôturer un mois, l'abonnement, les
réglages de l'exploitation. Ils restent au **rôle** responsable. Donner la
clôture à celui qui saisit lui permettrait de figer ses propres chiffres
(ADR-016) ; donner la gestion des membres permettrait de s'attribuer des
blocs. Pour partager ces gestes, on nomme un second responsable.

### Les rôles restent

`farm_manager` et `farm_operator` ne changent pas. Le rôle dit **qui
décide** ; les blocs disent **qui fait quoi**.

* Un responsable a les gestes de décision, plus les blocs qu'il s'attribue.
  L'éleveur seul se les attribue tous à l'inscription.
* Un gestionnaire n'a que ses blocs. Sans aucun bloc, il lit et ne saisit
  rien : c'est un associé, un comptable.

### La lecture ne change pas

Tout membre actif lit aujourd'hui les collectes, le cheptel, les stocks,
les ventes et les dépenses de ses fermes. **Les blocs portent sur
l'écriture seulement.** Cacher les finances à un ramasseur serait une
restriction de lecture, sur d'autres policies : une décision à part, si le
besoin se présente.

### En base

* `public.member_duty` : type énuméré `collection`, `inventory`, `sales`,
  `expenses`.
* `organization_members.duties member_duty[] not null default '{}'`.
* `invitations.duties member_duty[]` : les blocs sont choisis à
  l'invitation et posés à l'acceptation.
* `app.has_duty(organization_id, duty)` : membre actif qui porte ce bloc.
  **Les policies d'écriture des six tables et les deux fonctions du
  tableau passent de `has_org_role(..., farm_operator)` à `has_duty`.**
* Les policies et fonctions réservées au responsable gardent
  `has_org_role(..., farm_manager)`.
* Les blocs d'un membre ne changent que par un responsable de son
  organisation, et s'écrivent `permission_change` dans `audit_log`.

### Dans l'application

`finance.create` et `finance.approve` couvraient les ventes et les
dépenses à la fois. Ils se scindent en `sales.create`, `sales.approve`,
`expenses.create` et `expenses.approve`. Chaque bloc correspond à un
ensemble fixe de permissions, défini une fois dans `PermissionMatrix` ;
les droits d'un membre sont ceux de son rôle, plus ceux de ses blocs.

La navigation suit les permissions, comme depuis l'ADR-005 : le ramasseur
ne voit que Collecte et Compte ; le responsable qui s'attribue la
collecte voit Collecte en premier.

Le responsable attribue les blocs depuis l'écran Utilisateurs, et à
l'invitation.

## Conséquences

**Ce qui existe ne perd rien.** Chaque gestionnaire actuel et chaque
invitation de gestionnaire en attente reçoivent les quatre blocs : ils
font exactement ce qu'ils faisaient. Les responsables n'en reçoivent
aucun : ils ne saisissaient rien.

**La règle « un geste appartient à un seul rôle » devient « un geste
appartient à un bloc ».** Ce qui la fondait tient toujours : le bloc
Collecte ne s'obtient pas par le rôle responsable, il s'attribue à une
personne, et `created_by` dit qui a compté.

**Le contrat de parité se fait par profil**, et plus par rôle : un
responsable sans bloc, un responsable avec les quatre, un gestionnaire
avec les quatre, un gestionnaire par bloc, un gestionnaire sans bloc.
Chaque bloc est ainsi éprouvé seul.

**Ordre de déploiement**, comme pour l'ADR-020 : `db push`, puis le build.
Un ancien build lit encore le rôle seul : un gestionnaire y garde tous ses
onglets, et la base refuse ce que ses blocs n'autorisent pas.

## Vérifications

* Chaque bloc ouvre ses gestes, et ceux-là seulement ; un gestionnaire sans
  bloc est refusé partout en écriture et lit comme avant.
* Un responsable avec le bloc Collecte saisit la collecte et la mise en
  ponte ; sans lui, les deux sont refusées.
* Un gestionnaire ne modifie pas ses propres blocs ; un responsable ne
  modifie pas ceux d'une autre organisation.
* Les gestionnaires existants ont les quatre blocs après la migration.
* La parité passe pour chaque profil.
