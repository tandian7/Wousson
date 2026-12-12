# Architecture

## Vue d'ensemble

```
                         WOUSSON
                            |
            +---------------+----------------+
            |               |                |
            v               v                v
        Next.js          Flutter          Flutter
       Site public       Web App        Android / iOS
                            |
                     Application Core
                            |
                            v
                         Supabase
                            |
                       +----+-----+
                       |          |
                       v          v
                   PostgreSQL  Storage
                       |
                       v
                      RLS
```

**PostgreSQL/Supabase est la seule source de données de l'application.** Il n'y a pas de base locale : voir [ADR-008](architecture/ADR-008-supabase-source-unique.md).

Conséquence assumée : sans réseau, l'application ne fonctionne pas. Les écrans le disent — un état de chargement, une erreur avec un bouton de reprise — au lieu d'afficher un vide qui ressemble à « rien à voir ici ». Distinguer ces trois états est la responsabilité de `CurrentFarmGuard` et de chaque écran métier.

## Stack officielle

**Application**

* Flutter, Dart
* Riverpod (état)
* GoRouter (navigation)
* `supabase_flutter` (accès aux données, Auth)
* `uuid` (clés d'idempotence, générées avant tout appel)

Aucune étape de génération de code : ni `build_runner`, ni `freezed`, ni
`drift_dev`. Les modèles sont écrits à la main avec un constructeur
`fromRow` — ils sont peu nombreux, et la lecture d'une ligne PostgREST est
l'endroit où une erreur silencieuse coûte le plus cher.

**Backend**

* Supabase : PostgreSQL, Auth, Storage, Realtime, Edge Functions
* PostgreSQL Functions
* Row Level Security

**Site public**

* Next.js, TypeScript, Tailwind CSS
* Accueil, fonctionnalités, à propos, centre d'aide, guide, informations légales, notes de plateforme
* Le contenu vit dans `apps/web/src/content/`, typé et versionné avec le code. Les pages le lisent, elles ne l'écrivent pas — voir [`apps/web/README.md`](../apps/web/README.md)
* Le site ne parle jamais à Supabase et ne porte aucune donnée métier

**Infrastructure**

* GitHub, GitHub Actions
* Docker lorsque nécessaire
* Cloudflare
* Sentry (erreurs), PostHog (produit)

**Paiement**

Abstrait derrière une couche de service. Paddle (Merchant of Record, cartes) est le seul fournisseur en service (ADR-054). Le domaine métier ne dépend jamais directement de l'API d'un fournisseur.

## Structure Flutter

Organisation par fonctionnalité, pas uniquement par type technique.

```
lib/
├── app/
│   ├── app.dart
│   ├── router.dart
│   └── theme/
│
├── core/
│   ├── auth/
│   ├── identity/
│   ├── permissions/
│   ├── errors/
│   ├── logging/
│   └── platform/
│
├── features/
│   ├── livestock/          effectif de la ferme, mortalites, arrivages
│   │   ├── data/
│   │   ├── domain/
│   │   └── presentation/
│   ├── production/         collecte du jour
│   ├── insights/           suivi par periode : jour, semaine, mois, annee
│   ├── inventory/
│   ├── finance/
│   ├── platform/
│   ├── farms/
│   ├── profile/
│   └── users/
│
└── shared/
    ├── widgets/
    ├── models/
    ├── extensions/
    └── utils/
```

Chaque feature suit `presentation` / `domain` / `data`. La logique métier n'est jamais placée directement dans les widgets.

## Code partagé entre plateformes

Communs aux trois plateformes :

```
ProductionService
InventoryService
LivestockService
FinanceService
SyncService
```

Les différences de plateforme sont isolées derrière des abstractions :

```
NotificationService
CameraService
FileService
BiometricService
ConnectivityService
```

Une implémentation par plateforme lorsque nécessaire, jamais une feature dupliquée.

## Responsive

Flutter Web est une véritable application desktop et tablette, pas une application mobile agrandie. Trois comportements minimum :

| Largeur | Navigation |
| --- | --- |
| < 900 px | Barre basse, 4 ou 5 onglets |
| 900 – 1199 px | Rail latéral compact |
| >= 1200 px | Sidebar verticale groupée par domaine, contenu large |

Le critère est **la largeur disponible, jamais la plateforme**. Pas de
`kIsWeb` : une tablette Android en paysage mérite la sidebar, une fenêtre de
navigateur réduite mérite la barre basse.

Le métier reste identique quelle que soit la taille d'écran. Seule l'UI
change — et c'est vérifié : `test/app/navigation_layout_test.dart` compare la
surface atteignable de chaque rôle, qui ne dépend pas de la largeur. Voir
[ADR-007](architecture/ADR-007-navigation-web-groupee.md).

## Scalabilité

Pas de microservices prématurés. L'architecture initiale (Flutter, Next.js, Supabase, PostgreSQL, Storage, Edge Functions) reste modulaire. Si un composant devient un goulot d'étranglement, il pourra être extrait plus tard : Report Worker, Notification Worker, Billing Service. Ne pas créer ces services avant un besoin réel.

Les agrégats par période sont calculés à la demande, sans vue matérialisée. À une collecte par ferme et par jour, la somme directe est instantanée. On mesurera avant de décider d'autre chose — voir [ADR-010](architecture/ADR-010-suivi-par-periode.md).

Le système doit pouvoir évoluer vers plusieurs milliers d'organisations et de fermes, plusieurs utilisateurs par organisation, plusieurs appareils par utilisateur, plusieurs pays, devises et langues, une facturation récurrente et des intégrations tierces.

## Documentation des décisions

Les décisions structurantes sont consignées en ADR, dans
`docs/architecture/`, et **écrites avant d'être implémentées**. Une décision
remplacée n'est pas supprimée : elle est marquée comme telle et garde son
raisonnement, qui reste le meilleur point de départ le jour où la question
se rouvre. C'est le cas de l'ADR-006.

Voir [l'index des ADR](architecture/README.md).
