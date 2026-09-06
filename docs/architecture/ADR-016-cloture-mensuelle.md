# ADR-016 — La clôture mensuelle fige la période, pas le statut

**Statut** : acceptée
**Date** : 2026-09-06
**Liée à** : [ADR-003](ADR-003-evenements-source-de-verite.md), [ADR-010](ADR-010-suivi-par-periode.md), [ADR-015](ADR-015-saisie-sans-limite-vers-le-passe.md)

## Contexte

Aujourd'hui, ce qui fige une écriture financière est **son statut**, pas sa
date. Les policies `expenses_update`, `sales_update` et `payments_update`
exigent `status = 'draft'` : dès qu'une ligne passe en `confirmed`, elle
devient immuable pour toujours.

Trois conséquences, toutes vécues par le gestionnaire :

1. **Il confirme lui-même.** Il détient `finance.create` *et*
   `finance.approve`. Le passage `draft → confirmed` n'est donc pas une
   validation par un tiers : c'est un geste qu'il fait seul, et qui lui
   retire aussitôt le droit de se corriger.
2. **Une faute de frappe coûte une contre-écriture.** Un prix unitaire tapé
   à 1 500 au lieu de 15 000, repéré dix minutes plus tard, ne se corrige
   pas : il faut contre-passer puis ressaisir, et le journal du mois porte
   trois lignes là où il s'est passé une vente.
3. **Rien n'est jamais arrêté.** Symétriquement, une ligne restée en `draft`
   reste modifiable indéfiniment. Le mois de mars peut encore bouger en
   décembre. Le responsable n'a aucun moment où il peut dire « ce mois-ci
   est compté », et donc aucun chiffre sur lequel s'appuyer.

L'[ADR-015](ADR-015-saisie-sans-limite-vers-le-passe.md) avait nommé la
règle qui manquait, en retirant la fenêtre de saisie glissante :

> Ce qui la remplacerait est **la clôture d'exercice** — figer une période
> une fois qu'elle est arrêtée, comptée et déclarée, et n'autoriser au-delà
> qu'une écriture d'ajustement tracée. […] Elle suppose une notion de
> période close, un rôle qui la prononce, et une trace des ajustements.

C'est cette ADR.

## Décision

**Ce qui fige une écriture est la clôture de sa période, prononcée par le
responsable, ferme par ferme et mois par mois.**

Tant que le mois est ouvert, le gestionnaire modifie et annule ses écritures,
confirmées ou non. Une fois le mois clôturé, plus personne n'y écrit — ni
modification, ni annulation, ni saisie nouvelle datée dedans.

### Ce que le statut devient

Le statut cesse de porter le verrou. Il ne dit plus que ce qu'il dit :

| Statut | Sens | Compte dans les totaux |
| --- | --- | --- |
| `draft` | brouillon, en cours de préparation | non |
| `confirmed` | écriture arrêtée par le gestionnaire | oui |
| `cancelled` | annulée : la ligne reste, elle ne compte plus | non |
| `reversed` | contre-passée par une écriture d'ajustement | non |

`finance.approve` garde son sens : faire passer une ligne de brouillon à
confirmée. Il ne l'immobilise plus.

Une exception, et une seule : **`reversed` reste immuable**. Une écriture
contre-passée a une contrepartie qui la référence par `reverses_sale_id` ou
`reverses_expense_id`. En modifier le montant laisserait les deux moitiés
d'une correction se contredire, dans un mois pourtant ouvert. Le statut
garde donc un verrou, mais sur le seul cas où il désigne réellement une
ligne dont un autre enregistrement dépend.

### « Supprimer » se lit `cancelled`

La demande parle de *supprimer* une vente ou une dépense. La suppression
physique reste interdite : `docs/finance-billing.md` l'écrit, et aucune des
trois tables n'a de policy `delete`. Ce n'est pas une réserve de forme — une
ligne effacée emporte avec elle son auteur, son horodatage et son
justificatif, et il devient impossible de dire si elle a existé.

Ce que le gestionnaire obtient est **l'annulation** : la ligne passe en
`cancelled`, sort de tous les totaux, et reste visible dans le journal,
barrée, avec qui l'a annulée et quand. Du point de vue du chiffre, c'est une
suppression. Du point de vue de la trace, ce n'en est pas une. La seule
différence perceptible est que la ligne ne disparaît pas de l'écran, et c'est
exactement ce qu'on veut préserver.

### La clôture couvre les six tables datées, pas les trois financières

C'est le point le moins évident de cette ADR, et il n'est pas négociable.

`production_cost_by_period` divise les dépenses confirmées du mois par les
alvéoles **produites** le même mois. Le coût par alvéole d'un mois clôturé
dépend donc de `egg_collections`. Si la clôture ne verrouillait que
`expenses`, `sales` et `payments`, une collecte saisie en retard dans un mois
« validé » déplacerait son coût de production et sa marge après validation.
Un bilan qui bouge après avoir été arrêté n'est pas un bilan.

La clôture ferme donc, pour la ferme et le mois concernés, les six tables
datées : `egg_collections`, `livestock_events`, `inventory_movements`,
`expenses`, `sales`, `payments`. Ce sont exactement celles que
`app.enforce_not_in_future` couvre déjà — le déclencheur nouveau se pose au
même endroit, avec le même argument de colonne.

Elle s'appelle donc **clôture de période**, même si le geste se prononce
depuis le bilan financier.

## Modèle

```sql
create table public.period_closures (
  id              uuid primary key default gen_random_uuid(),
  organization_id uuid not null,
  farm_id         uuid not null,
  period_month    date not null,       -- toujours le 1er du mois
  closed_at       timestamptz not null default now(),
  closed_by       uuid references auth.users (id),
  note            text,
  unique (organization_id, farm_id, period_month)
);
```

**L'absence de ligne vaut mois ouvert.** On ne pré-crée rien : un mois sans
ligne de clôture est ouvert, y compris un mois de 2019 où la ferme n'existait
pas. Pré-créer une ligne par mois et par ferme reviendrait à stocker une
période vide, ce que l'[ADR-010](ADR-010-suivi-par-periode.md) refuse déjà
pour les agrégats.

**Aucun total n'est figé à la clôture.** La tentation est là — photographier
le chiffre validé — et il faut y résister : puisque plus rien ne peut être
écrit dans le mois, l'agrégat se recalcule à l'identique pour toujours. Un
total stocké serait un second exemplaire du même chiffre, avec la seule
propriété de pouvoir diverger. C'est l'[ADR-003](ADR-003-evenements-source-de-verite.md).

Un encaissement d'aujourd'hui sur une vente de juillet n'y change rien : il
est daté d'aujourd'hui, il compte dans le mois courant. Le total de ventes de
juillet ne bouge pas ; la créance, elle, se solde — et c'est le comportement
attendu.

## Le verrou est serveur

Un déclencheur, pas une clause d'interface :

```sql
create or replace function app.enforce_period_open() returns trigger …
```

* **`insert`** : refusé si le mois de la date est clôturé pour cette ferme.
* **`update`** : refusé si le mois de l'**ancienne** ligne est clôturé, et
  refusé si la **nouvelle** date tombe dans un mois clôturé — sans quoi on
  déplacerait une écriture dans un mois arrêté.
* **`delete`** : sans objet sur les tables financières, qui n'en ont pas.

Les `payments` ne portent pas de `farm_id` : leur ferme se lit sur leur vente,
comme le fait déjà `payments_select`.

La règle vit là et nulle part ailleurs. L'écran l'annonce plus tôt — le
sélecteur de mois marque les mois clos, les boutons *Modifier* et *Annuler*
disparaissent — mais un appel direct à l'API se heurte au déclencheur. C'est
la priorité 1 du projet, et c'est la leçon que l'ADR-015 avait déjà tirée sur
les dates futures.

## Qui clôture, et sous quelles conditions

Permission nouvelle : **`finance.close`**, accordée au seul responsable
(`farm_manager`). Le gestionnaire ne l'a pas — c'est le sens même de la
demande. L'agent terrain n'a aucun accès aux finances.

La clôture passe par une fonction `public.close_period(p_farm_id, p_month)`,
`security definer`, qui vérifie trois choses :

1. **L'appelant est responsable de cette organisation**, et la ferme est dans
   son périmètre.
2. **Le mois est révolu.** On ne clôture septembre qu'à partir du 1er octobre.
   Sans cette garde, un responsable qui clôture le 2 septembre tue son mois
   en cours — et comme il n'y a pas de réouverture, il le tue pour de bon.
3. **Aucun mois antérieur portant des données n'est resté ouvert.** Clôturer
   septembre en laissant août ouvert produirait un verrou en gruyère : le
   bilan de septembre serait arrêté pendant qu'un mois plus ancien continue
   de bouger. La fonction refuse, en nommant le mois à clôturer d'abord.

La clôture écrit dans `audit_log` : `entity_type = 'period_closure'`,
l'acteur, la ferme, le mois.

**Aucune réouverture.** La demande dit « verrouillage définitif », et c'est le
choix le plus solide : un verrou qu'on peut lever n'est pas un verrou, c'est
une préférence. Ce qui rattrape une erreur découverte après clôture est
l'écriture d'ajustement — une dépense ou une contre-écriture datée du mois
courant, qui porte sa raison. Elle est visible, elle est datée du jour où on
l'a comprise, et elle ne réécrit pas un passé déjà déclaré.

## La vue mensuelle du responsable

Un écran *Bilan mensuel*, ouvert par `reports.read`, qui réutilise le
`PeriodSelector` et `finance_by_period` / `production_cost_by_period`
existants — pas un second chemin de calcul.

Pour un mois et une ferme, il montre : ventes, encaissements, dépenses
détaillées par catégorie, marge, coût par alvéole, créances restant dues,
et le nombre de lignes encore en brouillon. Ces dernières comptent : clôturer
un mois qui porte des brouillons les fige à jamais hors des totaux, et le
responsable doit le voir avant de prononcer.

En bas, si le mois est révolu et ouvert : **Clôturer le mois**, avec un
récapitulatif de ce qui sera figé et un avertissement que l'action est
définitive. Si le mois est clos : la date de clôture et son auteur.

**L'export PDF du bilan n'est pas livré, et il attend une décision.**
`pdf` et `printing` sont déjà dans l'arbre, mais la machinerie des pièces
(`BusinessDocument`, `buildDocumentPdf`) est bâtie pour un document
commercial numéroté : un émetteur, un client, des lignes avec prix
unitaires, deux signatures. Un bilan mensuel n'a ni contrepartie, ni numéro
émis par `app.next_document_number`, et ses sections ne sont pas des lignes
de facture. L'y forcer distordrait un modèle qui sert correctement quatre
pièces. Ce qu'il faut est une seconde mise en page — en-tête et pied
partagés, corps différent — et c'est un travail distinct de celui de la
clôture.

> **Le mot « personnalisable » de la demande est lu ici comme : le
> responsable choisit sa ferme, son mois, et déplie le détail qui
> l'intéresse.** Si l'intention était plutôt de composer l'écran — choisir
> quels blocs apparaissent, dans quel ordre —, c'est une autre fonctionnalité,
> et elle mérite d'être décidée à part.

## Les neuf questions

| Question | Réponse |
| --- | --- |
| Multi-tenant | `organization_id` sur `period_closures`, RLS par ferme comme les autres tables. |
| Idempotent | `unique (organization_id, farm_id, period_month)`. Une clôture rejouée retrouve sa ligne et renvoie la même réponse. |
| RLS | Lecture : responsable et gestionnaire — le gestionnaire doit pouvoir lire *pourquoi* il ne peut plus écrire. Écriture : aucune policy, la fonction `security definer` est le seul chemin. |
| Web / Android / iOS | Un écran, un appel RPC. Rien de spécifique à une plateforme. |
| Testable | Le déclencheur se teste table par table en transaction annulée ; la parité `finance.close` est vérifiée par `permission-parity.mjs`. |
| Auditable | La clôture est journalisée. Les écritures annulées restent en base avec leur auteur. |
| Abonnements | Aucun lien. Une organisation en lecture seule ne clôture pas, comme elle n'écrit rien d'autre. |
| Réseau tombé | La clôture échoue et le dit. Elle n'est jamais présentée comme faite. |
| Deux appareils | Le second trouve la ligne existante et affiche « déjà clôturé le … par … ». Pas d'erreur, pas de double. |

## Conséquences

**Le gestionnaire se corrige.** C'est la demande, et c'est le gain immédiat :
une erreur du 3 se répare le 4 sans laisser trois lignes dans le journal.

**Le responsable dispose d'un chiffre arrêté.** Un mois clôturé ne bougera
plus, et le coût par alvéole qu'il affiche aujourd'hui est celui qu'il
affichera dans deux ans.

**Un mois clôturé trop tôt est un mois perdu.** Les gardes — mois révolu,
ordre séquentiel, écran d'avertissement — réduisent le risque ; elles ne
l'annulent pas. C'est le prix du « définitif », assumé.

**L'agent terrain est concerné.** Une collecte oubliée dans un mois clos ne
rentre plus. L'écran doit le dire clairement — « septembre est clôturé,
contactez votre responsable » — et non échouer avec un message de base de
données.

**Les policies `*_update` perdent `status = 'draft'`.** C'est le changement
le plus discret et le plus lourd de cette ADR : jusqu'ici, une écriture
confirmée était immuable, et du code a pu être écrit en s'appuyant dessus.
`finance_repository.dart` documente explicitement l'ancienne règle.

**Une vente devient corrigeable, donc elle doit rester couverte.**
`payments_within_sale_total` interdisait qu'un règlement dépasse sa vente ;
il suffisait tant que le total ne pouvait plus bouger sous les règlements.
Il ne suffit plus. Sans garde symétrique, corriger une vente de 3 000 000 à
1 000 000 alors que 2 000 000 sont encaissés produirait une créance négative
que rien ne signale, et l'annuler détacherait l'argent reçu de toute vente
comptée — `sale_balances` ne retient que les ventes confirmées.
`app.guard_sale_covers_payments` referme les deux cas. Ce n'est pas un
supplément à la décision : c'est ce que la décision coûte.

**La suppression définitive passe outre le verrou, et elle seule.**
`app.purge_farm_contents` relabellise les transferts entrants de la ferme qui
disparaît, y compris dans un mois clos de la ferme qui reste ; sans
exemption, supprimer une ferme échouerait dès qu'une autre a clos un mois.
L'exemption n'ouvre rien : l'[ADR-004](ADR-004-acces-support-plateforme.md)
refuse à la plateforme tout accès RLS aux données d'exploitation, et aucune
policy ne lui ouvre ces six tables.

**Un client sur un ancien build** ne verra ni les mois clos ni les boutons
de correction ; ses écritures dans un mois clos échoueront côté serveur, avec
un message brut. Le verrou tient, l'ergonomie non.

## Ce qui ferait revenir sur cette décision

Une exigence de réouverture venue d'un comptable réel — un exercice
redressé, une régularisation fiscale qui impose de reprendre un mois déclaré.
Elle ne se règlerait pas en levant le verrou, mais en ajoutant une
**réouverture tracée**, réservée au responsable, journalisée, et suivie d'une
nouvelle clôture. C'est une ADR de plus, pas une exception glissée dans
celle-ci.
