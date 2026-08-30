# FarmiO — Architecture & Engineering Standards

## 1. Contexte du projet

FarmiO est un **SaaS B2B commercial de gestion de fermes avicoles**

FarmiO permet notamment de gérer :

* le cheptel ;
* les lots ;
* les arrivages ;
* les mortalités ;
* les réformes ;
* la production d'œufs ;
* les collectes quotidiennes ;
* les stocks ;
* la consommation d'aliment ;
* les dépenses ;
* les ventes ;
* les créances ;
* les justificatifs ;
* les indicateurs de performance ;
* les marges ;
* les utilisateurs et leurs permissions ;
* plusieurs fermes par organisation.

Le produit est **payant** et doit être traité comme un véritable produit SaaS de production, et non comme un prototype ou une démonstration.

Le système doit être conçu pour pouvoir évoluer vers :

* plusieurs milliers d'organisations ;
* plusieurs milliers de fermes ;
* plusieurs utilisateurs par organisation ;
* plusieurs appareils par utilisateur ;
* plusieurs pays ;
* plusieurs devises ;
* plusieurs langues ;
* une facturation récurrente ;
* des intégrations tierces.

---

# 2. Produits à maintenir

FarmiO possède trois surfaces principales.

## 2.1 Application SaaS

L'application FarmiO doit être développée avec Flutter et fonctionner sur :

* Web ;
* Android ;
* iOS.

Une seule base de code Flutter doit être utilisée.

Ne jamais créer trois applications indépendantes pour Web, Android et iOS.

## 2.2 Site public

Le site marketing de FarmiO doit être développé séparément avec :

* Next.js ;
* TypeScript ;
* Tailwind CSS.

Il est destiné au :

* SEO ;
* marketing ;
* acquisition ;
* présentation du produit ;
* tarifs ;
* documentation publique ;
* contact ;
* blog.

Le site public n'a pas besoin d'être développé avec Flutter.

## 2.3 Backend

Le backend principal repose sur Supabase.

Technologies :

* PostgreSQL ;
* Supabase Auth ;
* Supabase Storage ;
* Supabase Realtime ;
* Supabase Edge Functions ;
* PostgreSQL Functions ;
* Row Level Security.

---

# 3. Stack technique officielle

## Application

* Flutter
* Dart
* Riverpod pour la gestion d'état
* GoRouter pour la navigation
* Freezed pour les modèles immuables
* json_serializable pour la sérialisation
* Drift pour SQLite
* Dio ou Supabase client selon le besoin

## Backend

* Supabase
* PostgreSQL
* Supabase Auth
* Supabase Storage
* Supabase Realtime
* Edge Functions
* PostgreSQL Functions
* RLS

## Site public

* Next.js
* TypeScript
* Tailwind CSS

## Infrastructure

* GitHub
* GitHub Actions
* Docker lorsque nécessaire
* Cloudflare
* Sentry
* PostHog

## Paiement

Le système de facturation doit être abstrait derrière une couche de service.

Stripe peut être utilisé lorsque pertinent.

Le système doit également pouvoir intégrer ultérieurement des moyens de paiement locaux d'Afrique de l'Ouest.

Ne jamais coupler le cœur métier directement à Stripe.

---

# 4. Principes fondamentaux

## 4.1 Production-first

Tout code doit être considéré comme du code de production.

Ne pas écrire :

* prototypes jetables ;
* hacks temporaires sans justification ;
* architecture volontairement fragile ;
* logique métier directement dans les widgets ;
* accès arbitraires à la base depuis l'UI.

Si une solution temporaire est absolument nécessaire, elle doit être documentée avec :

`TODO(PRODUCTION): ...`

---

# 5. Architecture générale

Architecture cible :

```text
                         FARMIO
                            |
            +---------------+----------------+
            |               |                |
            v               v                v
        Next.js          Flutter          Flutter
       Site public       Web App        Android / iOS
                            |
                            |
                     Application Core
                            |
                     +------+------+
                     |             |
                     v             v
                  SQLite        Supabase
                  / Drift           |
                     |              |
                     |         +----+-----+
                     |         |          |
                     |         v          v
                     |      PostgreSQL  Storage
                     |         |
                     |         v
                     |        RLS
                     |
                     v
                Sync Engine
```

---

# 6. Architecture Flutter

L'application Flutter doit être organisée par fonctionnalité et non par type technique uniquement.

Structure recommandée :

```text
lib/
├── app/
│   ├── app.dart
│   ├── router.dart
│   └── theme/
│
├── core/
│   ├── auth/
│   ├── database/
│   ├── sync/
│   ├── network/
│   ├── permissions/
│   ├── errors/
│   ├── logging/
│   └── platform/
│
├── features/
│   ├── livestock/
│   │   ├── data/
│   │   ├── domain/
│   │   └── presentation/
│   │
│   ├── production/
│   ├── inventory/
│   ├── finance/
│   ├── reports/
│   ├── organizations/
│   ├── farms/
│   ├── users/
│   └── subscriptions/
│
└── shared/
    ├── widgets/
    ├── models/
    ├── extensions/
    └── utils/
```

Chaque feature doit suivre autant que possible :

```text
presentation
domain
data
```

La logique métier ne doit pas être placée directement dans les widgets.

---

# 7. Web, Android et iOS

Le code métier doit être partagé.

Exemple :

```text
ProductionService
InventoryService
LivestockService
FinanceService
SyncService
```

doivent être communs aux trois plateformes.

Les différences de plateforme doivent être isolées derrière des abstractions.

Exemple :

```text
NotificationService
CameraService
FileService
BiometricService
ConnectivityService
```

avec implémentations adaptées lorsque nécessaire.

Ne jamais dupliquer une feature complète uniquement parce que la plateforme change.

---

# 8. Responsive Design

Flutter Web doit être conçu comme une véritable application desktop/tablette, pas comme une application mobile simplement agrandie.

Les interfaces doivent avoir au minimum trois comportements :

```text
Mobile
Tablet
Desktop/Web
```

Exemple :

```text
Mobile:
BottomNavigation / navigation compacte

Tablet:
Navigation intermédiaire

Desktop:
Sidebar + contenu large
```

Le métier reste identique.

L'UI peut changer selon la taille d'écran.

---

# 9. Design System

Créer un Design System FarmiO centralisé.

Il doit contenir :

* couleurs ;
* typographies ;
* espacements ;
* radius ;
* boutons ;
* champs ;
* tableaux ;
* cartes ;
* modales ;
* badges ;
* notifications ;
* loaders ;
* états vides ;
* états d'erreur ;
* composants de navigation.

Les composants réutilisables doivent être créés avant de multiplier les composants spécifiques.

Éviter les valeurs visuelles hardcodées dans les pages.

---

# 10. Architecture offline-first

C'est une exigence fondamentale de FarmiO.

L'application terrain doit fonctionner sans connexion Internet.

Le réseau ne doit jamais être une condition nécessaire pour enregistrer une opération terrain.

Architecture :

```text
User
 |
 v
Flutter
 |
 v
Domain logic
 |
 v
SQLite / Drift
 |
 v
Sync Queue
 |
 +---- Offline ---> attente
 |
 +---- Online ----> Supabase
```

SQLite est la source locale de travail de l'application mobile.

Supabase est la source centrale.

---

# 11. Sync Engine

Le moteur de synchronisation est une partie critique du produit.

Il doit gérer :

* création offline ;
* modification offline ;
* suppression ;
* retry ;
* idempotence ;
* détection de doublons ;
* conflits ;
* ordre des opérations ;
* reconnexion ;
* reprise après crash ;
* synchronisation partielle ;
* synchronisation complète ;
* erreurs serveur.

Chaque opération synchronisable doit avoir un identifiant unique.

Exemple :

```text
operation_id
device_id
organization_id
user_id
entity_type
entity_id
operation_type
payload
client_created_at
server_created_at
status
attempt_count
last_error
version
```

Une opération ne doit jamais être exécutée deux fois à cause d'un retry.

Toutes les opérations critiques doivent être idempotentes.

---

# 12. Source de vérité

PostgreSQL/Supabase est la source de vérité globale.

SQLite est la source locale de travail.

Ne jamais considérer les deux comme deux bases indépendantes.

Les données doivent pouvoir être réconciliées.

---

# 13. Multi-tenant SaaS

FarmiO est un SaaS multi-tenant.

Le concept principal est :

```text
Organization
    |
    +-- Users
    |
    +-- Farms
          |
          +-- Poultry houses
          |
          +-- Flocks
          |
          +-- Production
          |
          +-- Inventory
          |
          +-- Finance
```

Les données d'une organisation ne doivent jamais être visibles par une autre organisation.

Toutes les tables métier concernées doivent avoir un `organization_id`.

---

# 14. Row Level Security

RLS doit être activé sur toutes les tables exposées à l'application.

Ne jamais faire confiance uniquement au frontend pour empêcher l'accès aux données.

Le frontend peut masquer une fonctionnalité.

La sécurité réelle doit être garantie par PostgreSQL/RLS.

Tester systématiquement :

* utilisateur A → organisation A ;
* utilisateur A → organisation B ;
* utilisateur sans permission ;
* utilisateur désactivé ;
* utilisateur supprimé ;
* utilisateur avec rôle limité.

Aucune donnée d'une autre organisation ne doit être accessible.

---

# 15. Organisation et rôles

Les rôles doivent être séparés des permissions métier.

Exemple :

```text
owner
admin
manager
accountant
farm_manager
field_agent
viewer
```

Ne jamais écrire :

```text
if role == "admin"
```

partout dans l'application.

Utiliser un système centralisé de permissions.

Exemple conceptuel :

```text
production.read
production.create
production.update
production.delete

inventory.read
inventory.create
inventory.update

finance.read
finance.create
finance.approve

users.manage
billing.manage
```

---

# 16. Base de données

PostgreSQL est la base principale.

Les données métier doivent être normalisées suffisamment pour garantir :

* intégrité ;
* traçabilité ;
* cohérence ;
* auditabilité.

Ne pas stocker inutilement des valeurs calculées comme source de vérité.

Exemple :

```text
Effectif actuel =
Effectif initial
+ arrivages
- mortalités
- réformes
```

Les événements doivent être conservés afin de pouvoir reconstruire l'historique.

---

# 17. Audit

Les opérations importantes doivent être auditables.

Exemples :

* modification d'un stock ;
* suppression d'une dépense ;
* modification d'une production ;
* changement de permissions ;
* changement d'abonnement ;
* modification d'une facture.

Créer un système d'audit permettant de savoir :

```text
qui
quoi
quand
sur quelle organisation
avant
après
depuis quel appareil si pertinent
```

---

# 18. Finances

Les données financières sont sensibles.

Toute opération financière importante doit être :

* traçable ;
* idempotente ;
* validée ;
* auditable.

Ne jamais supprimer physiquement une transaction financière importante sans stratégie d'audit.

Privilégier les statuts :

```text
draft
confirmed
cancelled
reversed
```

plutôt que des suppressions irréversibles.

---

# 19. Abonnements

FarmiO est un SaaS payant.

Les informations d'abonnement doivent être stockées dans la base.

Exemple :

```text
subscriptions
plans
subscription_events
payments
```

Ne jamais considérer le frontend comme la source de vérité du statut d'abonnement.

Le backend doit déterminer :

```text
active
trialing
past_due
cancelled
expired
```

Les limites de plan doivent également être contrôlées côté serveur.

---

# 20. Paiements

Le système de paiement doit être abstrait.

Exemple :

```text
PaymentProvider
    |
    +-- Stripe
    +-- LocalMobileMoney
    +-- FutureProvider
```

Le domaine métier FarmiO ne doit pas dépendre directement des APIs Stripe.

Les webhooks de paiement doivent être :

* authentifiés ;
* idempotents ;
* journalisés ;
* rejouables.

---

# 21. Storage

Supabase Storage peut être utilisé pour :

* justificatifs ;
* factures ;
* photos ;
* documents.

Les fichiers ne doivent pas être considérés comme publics par défaut.

Les URLs temporaires/signées doivent être utilisées lorsque nécessaire.

Les permissions d'accès doivent respecter l'organisation.

---

# 22. Sécurité

Principes obligatoires :

* aucune clé secrète dans Flutter ;
* aucune clé service Supabase dans le frontend ;
* RLS obligatoire ;
* validation côté serveur ;
* contrôle des permissions côté serveur ;
* rate limiting lorsque nécessaire ;
* logs des opérations sensibles ;
* protection des webhooks ;
* chiffrement en transit ;
* gestion sécurisée des secrets.

La `service_role key` Supabase ne doit jamais être embarquée dans l'application.

---

# 23. Observabilité

Sentry doit être intégré dans :

* Flutter ;
* Web ;
* Edge Functions lorsque pertinent.

Les erreurs doivent contenir suffisamment de contexte pour diagnostiquer :

* organisation ;
* utilisateur ;
* version application ;
* plateforme ;
* opération ;
* synchronisation.

Ne jamais envoyer de données personnelles ou financières inutiles dans les logs.

---

# 24. Product Analytics

PostHog peut être utilisé pour analyser l'utilisation du produit.

Exemples :

```text
farm_created
flock_created
production_recorded
inventory_updated
report_viewed
subscription_started
subscription_cancelled
```

Ne pas envoyer de données sensibles comme événements analytics.

---

# 25. Tests

Le projet doit avoir plusieurs niveaux de tests.

## Unit tests

Tester :

* calculs ;
* règles métier ;
* permissions ;
* synchronisation ;
* validation.

## Widget tests

Tester les composants Flutter importants.

## Integration tests

Tester les parcours critiques :

```text
connexion
création ferme
création lot
saisie production
saisie offline
synchronisation
facturation
```

## Tests RLS

Tester explicitement l'isolation entre organisations.

## Tests Web

Utiliser Playwright lorsque pertinent.

---

# 26. CI/CD

Chaque Pull Request doit déclencher automatiquement :

```text
format
lint
static analysis
unit tests
integration tests lorsque pertinent
build
```

Aucune fonctionnalité importante ne doit être fusionnée si les tests échouent.

Les secrets ne doivent jamais être commités.

---

# 27. Git

Utiliser :

```text
main
```

comme branche de production.

Les fonctionnalités utilisent :

```text
feature/production-collection
feature/inventory-alerts
feature/subscription
```

Les corrections :

```text
fix/sync-duplicate
fix/stock-calculation
```

Ne pas maintenir :

```text
web
android
ios
```

comme branches permanentes.

Web, Android et iOS doivent être construits depuis la même base de code Flutter.

---

# 28. Gestion des versions

L'application doit avoir une version unique :

```text
MAJOR.MINOR.PATCH
```

Exemple :

```text
1.4.0
```

Cette version doit être visible dans :

* Flutter Web ;
* Android ;
* iOS ;
* logs ;
* Sentry.

Une fonctionnalité doit être développée et testée sur les plateformes concernées avant release.

---

# 29. Feature Flags

Les fonctionnalités expérimentales doivent utiliser des feature flags plutôt que des forks de code.

Exemple :

```text
advanced_finance
new_dashboard
mobile_money
multi_currency
```

Cela permet de déployer du code sans nécessairement activer immédiatement la fonctionnalité pour tous les clients.

---

# 30. Performance

Le produit doit rester performant avec :

* grandes fermes ;
* beaucoup de lots ;
* plusieurs années d'historique ;
* nombreuses collectes ;
* plusieurs utilisateurs simultanés.

Ne jamais charger inutilement toute une table.

Utiliser :

* pagination ;
* filtres ;
* index PostgreSQL ;
* requêtes ciblées ;
* cache lorsque nécessaire.

---

# 31. Scalabilité

Ne pas introduire prématurément des microservices.

Architecture initiale :

```text
Flutter
Next.js
Supabase
PostgreSQL
Storage
Edge Functions
```

Cette architecture doit rester modulaire.

Si un composant devient un goulot d'étranglement, il pourra être extrait plus tard.

Exemples :

```text
Sync Worker
Report Worker
Notification Worker
Billing Service
```

Ne pas créer ces services avant d'avoir un besoin réel.

---

# 32. Documentation

Toute décision d'architecture importante doit être documentée.

Créer :

```text
docs/
├── architecture/
├── database/
├── sync/
├── security/
├── billing/
└── deployment/
```

Les décisions importantes peuvent utiliser des ADR :

```text
docs/architecture/ADR-001-offline-first.md
docs/architecture/ADR-002-multi-tenancy.md
```

---

# 33. Règles spécifiques au développement avec Claude Code

Avant de modifier le code :

1. Comprendre l'architecture existante.
2. Identifier les modules concernés.
3. Vérifier les modèles et migrations existants.
4. Vérifier les règles RLS concernées.
5. Vérifier les impacts offline/synchronisation.
6. Vérifier les impacts Web/Android/iOS.
7. Vérifier les tests existants.
8. Implémenter la solution la plus simple compatible avec l'architecture.

Ne pas réécrire une partie importante du projet sans nécessité.

Ne pas créer de nouvelle dépendance lorsqu'une dépendance existante peut résoudre proprement le problème.

Ne pas dupliquer la logique métier.

Ne pas contourner RLS.

Ne pas mettre de logique métier importante directement dans les widgets.

Ne pas modifier une migration déjà appliquée en production : créer une nouvelle migration.

---

# 34. Règle fondamentale de développement

Avant chaque fonctionnalité, répondre mentalement à ces questions :

```text
1. Est-ce multi-tenant ?
2. Est-ce offline ?
3. Est-ce idempotent ?
4. Est-ce sécurisé par RLS ?
5. Est-ce compatible Web + Android + iOS ?
6. Est-ce testable ?
7. Est-ce auditable si nécessaire ?
8. Est-ce compatible avec les abonnements/permissions ?
9. Que se passe-t-il si le réseau tombe ?
10. Que se passe-t-il si deux appareils font la même opération ?
```

Une fonctionnalité n'est pas considérée comme terminée tant que ces points pertinents n'ont pas été traités.

---

# 35. Priorité absolue

Pour FarmiO, l'ordre de priorité est :

1. Exactitude des données
2. Sécurité
3. Offline et synchronisation
4. Intégrité financière
5. Multi-tenancy
6. Maintenabilité
7. Performance
8. UX
9. Nouvelles fonctionnalités

Une fonctionnalité spectaculaire mais qui peut perdre des données est considérée comme un échec.

---

# 36. Principe final

FarmiO n'est pas un prototype.

Toute décision technique doit être prise en considérant que le code peut rester en production pendant plusieurs années.

L'objectif est :

```text
UNE base de code Flutter
        +
UNE architecture métier
        +
UNE base PostgreSQL
        +
UNE synchronisation offline fiable
        +
UNE isolation multi-tenant stricte
        +
UNE infrastructure observable
        =
UN vrai produit SaaS maintenable
```

Ne pas optimiser uniquement pour la vitesse de développement initiale.

Optimiser pour la capacité à faire évoluer FarmiO sans devoir réécrire le produit.
