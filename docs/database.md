# Base de données, multi-tenancy et audit

PostgreSQL est la base principale. Données normalisées suffisamment pour garantir intégrité, traçabilité, cohérence et auditabilité.

## Modèle multi-tenant

```
Organization
├── Users
└── Farms                     <- l'unite de gestion
    ├── livestock_events      arrivages, mortalites, reformes, transferts
    ├── egg_collections       une par jour
    ├── inventory             articles et mouvements
    └── finance               depenses, ventes, encaissements
```

**La ferme porte tout.** Il n'y a ni lot (`flocks`) ni bâtiment (`houses`) : ces deux niveaux ont été retirés le 2026-08-28, voir [ADR-009](architecture/ADR-009-la-ferme-porte-le-cheptel.md). Le raisonnement court : l'éleveur ne pense pas « le lot PONDEUSE-01 du poulailler 2 », et exiger trois objets avant qu'un œuf puisse être enregistré rendait une ferme neuve inutilisable.

Conséquence sur les clés étrangères : elles portent sur **deux** colonnes, `(farm_id, organization_id)`. Les clés à trois colonnes qui garantissaient « le lot appartient bien à cette ferme » n'ont plus d'objet.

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
| `farm_populations` | effectif courant, dernier mouvement, date d'éclosion |
| `farm_population_at(farm, date)` | effectif à une date passée |
| `daily_laying_rates` | taux de ponte quotidien |
| `production_by_period` et les quatre autres | agrégats jour / semaine / mois / année |

Toutes en `security invoker` : elles lisent avec les droits de l'appelant, donc RLS s'applique. Une vue ou une fonction en `security definer` serait un tunnel à travers l'isolation multi-tenant, invisible à la relecture — c'est l'une des mutations que `npm run test:mutations` injecte délibérément.

Les détails du suivi par période sont dans [`docs/indicateurs.md`](indicateurs.md) et l'[ADR-010](architecture/ADR-010-suivi-par-periode.md).

## Fenêtre de saisie

Une écriture porte la date de ce qu'elle décrit, pas celle du moment où on la tape : une vente du samedi enregistrée le lundi reste une vente du samedi. Jusqu'où cette date peut remonter est un réglage d'organisation, `organizations.backfill_days` — 92 jours par défaut, borné entre 7 jours et 10 ans, modifiable par le responsable dans *Réglages → Exploitation*.

Une seule fenêtre gouverne **toutes** les tables datées : `egg_collections`, `livestock_events`, `inventory_movements`, `expenses`, `sales`, `payments`. Elle compte aujourd'hui — sept jours signifient « cette journée et les six précédentes ».

`app.enforce_backfill_window` la tient, en `before insert or update`, sur les six tables. Ce n'est pas une politesse d'interface : sans déclencheur, un appel direct à l'API posait une vente en 2016, et l'année 2016 restait pour toujours dans le sélecteur de période. Une mise à jour qui ne touche pas la date reste acceptée, sinon une créance sortie de la fenêtre deviendrait impossible à solder.

L'écran borne le calendrier avec la même règle (`backfillEarliestDay`), pour ne jamais proposer une date que le serveur refusera.

## Audit

Les opérations importantes sont auditables : modification d'un stock, suppression d'une dépense, modification d'une production, changement de permissions, changement d'abonnement, modification d'une facture.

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
