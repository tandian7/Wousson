# Base de données, multi-tenancy et audit

PostgreSQL est la base principale. Données normalisées suffisamment pour garantir intégrité, traçabilité, cohérence et auditabilité.

## Modèle multi-tenant

```
Organization
├── Users
└── Farms                     <- l'unite de gestion
    ├── livestock_events      arrivages, mortalites, reformes, transferts,
    │                         mises en ponte -- chacun porte sa categorie
    ├── egg_collections       une par jour
    ├── inventory             articles et mouvements
    └── finance               depenses, ventes, encaissements
```

**La ferme porte tout.** Il n'y a ni lot (`flocks`) ni bâtiment (`houses`) : ces deux niveaux ont été retirés le 2026-08-28, voir [ADR-009](architecture/ADR-009-la-ferme-porte-le-cheptel.md). Le raisonnement court : l'éleveur ne pense pas « le lot PONDEUSE-01 du poulailler 2 », et exiger trois objets avant qu'un œuf puisse être enregistré rendait une ferme neuve inutilisable.

Conséquence sur les clés étrangères : elles portent sur **deux** colonnes, `(farm_id, organization_id)`. Les clés à trois colonnes qui garantissaient « le lot appartient bien à cette ferme » n'ont plus d'objet.

**Mais elle compte deux populations.** `livestock_events.category` vaut `chick` ou `layer` — le type `public.livestock_category`, fixe, jamais configurable par organisation. Voir [ADR-021](architecture/ADR-021-le-cheptel-se-compte-en-deux-categories.md). Ce n'est pas le lot qui revient : rien n'est à créer avant de saisir, et une ferme sans poussins ne voit jamais la catégorie.

Deux autres tables la portent, sous le nom `livestock_category` pour ne pas se confondre avec leur propre colonne `category` :

| Table | Colonne | Nullable | Ce que `null` veut dire |
| --- | --- | --- | --- |
| `livestock_events` | `category` | non | — |
| `inventory_items` | `livestock_category` | oui, mais **obligatoire si `category = 'feed'`** | article qui n'est pas de l'aliment |
| `expenses` | `livestock_category` | oui | dépense **commune** à la ferme, jamais répartie |

Toutes les tables métier concernées portent un `organization_id`. Les données d'une organisation ne sont jamais visibles par une autre.

## Row Level Security

RLS activé sur toutes les tables exposées à l'application. Le frontend peut masquer une fonctionnalité ; la sécurité réelle est garantie par PostgreSQL.

Tests obligatoires :

* utilisateur A vers organisation A (autorisé)
* utilisateur A vers organisation B (refusé)
* utilisateur sans permission
* utilisateur désactivé
* utilisateur supprimé
* utilisateur avec rôle limité

Aucune donnée d'une autre organisation ne doit être accessible, quel que soit le chemin d'appel.

## Valeurs calculées

Ne pas stocker de valeur calculée comme source de vérité.

```
Effectif actuel = effectif initial + arrivages - mortalités - réformes
```

Les événements sont conservés pour pouvoir reconstruire l'historique à toute date. Les agrégats (taux de ponte par jour, semaine, mois, année ; marges ; coût par alvéole) sont calculés à partir des événements, jamais saisis à la main.

Ces calculs vivent en base, une seule fois :

| Objet | Ce qu'il rend |
| --- | --- |
| `farm_populations` | effectif courant **par catégorie**, dernier mouvement, date d'éclosion |
| `farm_totals` | effectif courant toutes catégories, pour l'afficher sans second appel |
| `farm_population_at(farm, date, categorie?)` | effectif à une date passée ; sans catégorie, le total |
| `daily_laying_rates` | taux de ponte quotidien, **pondeuses au dénominateur** |
| `production_by_period` et les quatre autres | agrégats jour / semaine / mois / année |

Toutes en `security invoker` : elles lisent avec les droits de l'appelant, donc RLS s'applique. Une vue ou une fonction en `security definer` serait un tunnel à travers l'isolation multi-tenant, invisible à la relecture — c'est l'une des mutations que `npm run test:mutations` injecte délibérément.

Les détails du suivi par période sont dans [`docs/indicateurs.md`](indicateurs.md) et l'[ADR-010](architecture/ADR-010-suivi-par-periode.md).

## La date d'une écriture

Une écriture porte la date de ce qu'elle décrit, pas celle du moment où on la tape : une vente du samedi enregistrée le lundi reste une vente du samedi.

**Aucune date passée n'est refusée. Une date future l'est.** La règle vaut pour les six tables datées : `egg_collections`, `livestock_events`, `inventory_movements`, `expenses`, `sales`, `payments`.

Le passé est ouvert parce qu'une base ne sait pas distinguer une donnée reconstituée d'une donnée relevée : elle ne voit qu'une date. Une fenêtre de rattrapage — 92 jours par défaut, réglable jusqu'à dix ans — a existé jusqu'à l'[ADR-015](architecture/ADR-015-saisie-sans-limite-vers-le-passe.md) ; elle refusait le cahier véritable d'une ferme qui arrive aussi sûrement que le souvenir approximatif, et c'est le premier qu'un client apporte le jour où il s'installe.

Demain reste fermé parce qu'on enregistre ce qui a eu lieu. Une vente datée de demain fait apparaître dans le sélecteur de période un mois qui n'a pas commencé, et une collecte datée de demain fausse le taux de ponte de deux journées à la fois.

`app.enforce_not_in_future` tient la règle, en `before insert or update`, la colonne de date passée en argument du déclencheur. Ce n'est pas une politesse d'interface : la borne ne vivait que dans le calendrier, et un appel direct à l'API posait une collecte en 2030. Une mise à jour qui ne touche pas la date reste acceptée, sinon une créance ancienne deviendrait impossible à solder.

L'écran ferme demain lui aussi, pour l'annoncer plus tôt. Son plancher (`woussonCalendarFloor`, 1<sup>er</sup> janvier 2000) n'est pas une règle métier : `showDatePicker` exige une première date, et le serveur, lui, n'en a plus.

## Audit

Les opérations importantes sont auditables : modification d'un stock, effacement d'une collecte ou d'une mortalité (ADR-028), suppression d'une dépense, modification d'une production, changement de permissions, changement d'abonnement, modification d'une facture.

Le système d'audit doit répondre à :

```
qui
quoi
quand
sur quelle organisation
valeur avant
valeur après
depuis quel appareil si pertinent
```

Colonnes attendues sur les entités sensibles : `created_by`, `updated_by`, `deleted_by`, `created_at`, `updated_at`, `device_id` lorsque pertinent.

## Performance

Le produit reste performant avec de grandes fermes, plusieurs années d'historique, de nombreuses collectes et plusieurs utilisateurs simultanés.

* Jamais de chargement d'une table entière.
* Pagination et filtres systématiques.
* Index PostgreSQL sur les colonnes de filtrage réel (`organization_id`, `farm_id`, dates, `entity_id`).
* Requêtes ciblées, cache lorsque nécessaire.
* Les agrégations longues passent par des vues matérialisées ou des fonctions PostgreSQL, pas par des boucles côté client.

## Migrations

Une migration appliquée en production ne se modifie pas. On en crée une nouvelle. Chaque migration est réversible ou accompagnée d'une procédure de retour documentée.
