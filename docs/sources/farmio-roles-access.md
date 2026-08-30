# FarmiO — User Roles & Access Control

## 1. Principe général

FarmiO utilise un modèle de rôles volontairement simple.

Le produit ne doit PAS commencer avec un système de dizaines de rôles ou de permissions complexes.

Les rôles officiels de FarmiO sont :

1. `platform_admin` — Admin FarmiO
2. `farm_manager` — Responsable ferme
3. `farm_operator` — Gestionnaire ferme
4. `field_agent` — Agent terrain

Ces rôles doivent rester simples, compréhensibles et stables.

Si de nouveaux besoins apparaissent plus tard, le système doit pouvoir évoluer vers des permissions plus granulaires sans nécessiter une refonte complète.

---

# 2. Séparation plateforme / client

Il existe deux niveaux distincts.

## Niveau 1 — Plateforme FarmiO

```text
FarmiO
└── Platform Admin
````

Le `platform_admin` appartient à FarmiO et administre la plateforme.

## Niveau 2 — Organisations clientes

```text
Organisation cliente
│
├── Responsable ferme
├── Gestionnaire ferme
└── Agent terrain
```

Les utilisateurs clients ne doivent jamais être considérés comme des administrateurs de la plateforme FarmiO.

Un responsable ou gestionnaire de ferme ne peut accéder qu'aux données des organisations/fermes auxquelles il est autorisé.

---

# 3. Platform Admin — Admin FarmiO

Role:

```text
platform_admin
```

L'Admin FarmiO est un utilisateur interne de la plateforme.

Il peut :

* créer des organisations ;
* créer des fermes ;
* créer ou inviter des utilisateurs ;
* attribuer les rôles ;
* activer/désactiver les comptes ;
* gérer les organisations ;
* gérer les abonnements ;
* consulter les informations nécessaires au support ;
* intervenir sur la configuration d'une organisation lorsque nécessaire.

Il peut accéder aux données des organisations uniquement dans le cadre des fonctions d'administration/support prévues par le produit.

## Important

Le `platform_admin` ne doit pas être utilisé comme rôle d'un utilisateur client.

Un client ne doit jamais obtenir `platform_admin`.

Les accès administratifs de la plateforme doivent être séparés des accès métier des fermes.

---

# 4. Responsable ferme

Role:

```text
farm_manager
```

Le Responsable ferme est le principal utilisateur métier chargé du pilotage de la ferme.

Sa mission principale est :

> Comprendre la performance de la ferme et prendre les décisions opérationnelles.

## Accès

Le Responsable ferme peut consulter :

* dashboard ;
* KPIs ;
* cheptel ;
* production ;
* mortalité ;
* réformes ;
* stocks ;
* consommation d'aliment ;
* ventes ;
* dépenses ;
* finances ;
* rapports ;
* historique.

## Gestion

Il peut notamment :

* créer et gérer les lots ;
* consulter/modifier les informations du cheptel ;
* consulter les productions ;
* consulter les stocks ;
* consulter les finances ;
* gérer les paramètres opérationnels de la ferme ;
* consulter les rapports ;
* superviser les activités des autres utilisateurs.

## Utilisateurs

Le Responsable ferme peut gérer les utilisateurs de sa ferme lorsque cette fonctionnalité est activée.

Il ne peut pas :

* accéder à une autre organisation ;
* modifier les paramètres globaux de FarmiO ;
* gérer les comptes `platform_admin` ;
* modifier les paramètres techniques de la plateforme.

---

# 5. Gestionnaire ferme

Role:

```text
farm_operator
```

Le Gestionnaire ferme est responsable de la gestion opérationnelle et administrative quotidienne.

Sa mission principale est :

> Enregistrer les mouvements de la ferme et assurer le suivi des stocks et des finances.

## Finance

Le Gestionnaire ferme peut :

* créer des dépenses ;
* modifier des dépenses selon les règles définies ;
* joindre des justificatifs ;
* enregistrer des ventes ;
* enregistrer des paiements ;
* suivre les créances ;
* consulter les factures ;
* consulter les rapports financiers.

## Stocks

Le Gestionnaire ferme peut :

* enregistrer les entrées de stock ;
* enregistrer les sorties ;
* effectuer des inventaires ;
* enregistrer les achats d'aliment ;
* consulter les niveaux de stock ;
* effectuer les ajustements autorisés.

## Mouvements du cheptel

Le Gestionnaire ferme peut enregistrer :

* ventes ;
* réformes ;
* transferts ;
* sorties autorisées ;
* autres mouvements prévus par le produit.

## Restrictions

Le Gestionnaire ferme ne peut pas :

* gérer les comptes FarmiO ;
* accéder aux autres organisations ;
* modifier les paramètres globaux de la plateforme ;
* modifier les permissions de l'Admin FarmiO.

---

# 6. Agent terrain

Role:

```text
field_agent
```

L'Agent terrain est un utilisateur destiné principalement à la saisie opérationnelle sur le terrain.

Son interface doit être volontairement simple.

Sa mission principale est :

> Saisir rapidement les données de terrain, y compris sans connexion Internet.

## Fonctionnalités principales

L'Agent terrain peut :

* enregistrer les collectes d'œufs ;
* enregistrer les mortalités ;
* enregistrer les données de production ;
* enregistrer la consommation d'aliment lorsque cette fonctionnalité est activée ;
* enregistrer certains mouvements autorisés ;
* consulter ses saisies récentes ;
* consulter l'état de synchronisation.

## Offline

L'Agent terrain est le principal utilisateur du mode offline.

Toutes les saisies autorisées doivent pouvoir être effectuées sans connexion Internet.

Exemple :

```text
Agent terrain
    │
    ▼
Flutter
    │
    ▼
SQLite / Drift
    │
    ▼
Sync Queue
    │
    ├── Offline → attente
    │
    └── Online → Supabase
```

Une perte de connexion ne doit jamais provoquer la perte d'une saisie confirmée par l'utilisateur.

## Restrictions

L'Agent terrain ne peut pas :

* accéder aux finances ;
* modifier les dépenses ;
* enregistrer les paiements ;
* gérer les utilisateurs ;
* modifier les paramètres de la ferme ;
* gérer les abonnements ;
* accéder aux données d'autres fermes/organisations.

---

# 7. Matrice des accès

La matrice initiale officielle est :

| Fonction           | Platform Admin | Responsable ferme | Gestionnaire ferme |  Agent terrain  |
| ------------------ | :------------: | :---------------: | :----------------: | :-------------: |
| Administrer FarmiO |        ✓       |         ✗         |          ✗         |        ✗        |
| Organisations      |        ✓       |         ✗         |          ✗         |        ✗        |
| Fermes             |        ✓       |         ✓         |    Consultation    |        ✗        |
| Utilisateurs       |        ✓       |         ✓*        |          ✗         |        ✗        |
| Dashboard          |        ✓       |         ✓         |          ✓         |        ✗        |
| KPIs               |        ✓       |         ✓         |          ✓         |        ✗        |
| Cheptel            |     Support    |         ✓         |          ✓         | Lecture limitée |
| Lots               |     Support    |         ✓         |          ✓         |        ✗        |
| Production         |     Support    |         ✓         |          ✓         |        ✓        |
| Collectes          |     Support    |         ✓         |          ✓         |        ✓        |
| Mortalités         |     Support    |         ✓         |          ✓         |        ✓        |
| Stocks             |     Support    |         ✓         |          ✓         |        ✓*       |
| Entrées stock      |     Support    |         ✓         |          ✓         |        ✗        |
| Sorties stock      |     Support    |         ✓         |          ✓         |        ✓*       |
| Dépenses           |     Support    |         ✓         |          ✓         |        ✗        |
| Ventes             |     Support    |         ✓         |          ✓         |        ✗        |
| Paiements          |     Support    |         ✓         |          ✓         |        ✗        |
| Créances           |     Support    |         ✓         |          ✓         |        ✗        |
| Rapports           |     Support    |         ✓         |          ✓         |        ✗        |
| Abonnement         |        ✓       |    Consultation   |    Consultation    |        ✗        |
| Paramètres ferme   |        ✓       |         ✓         |          ✗         |        ✗        |

`*` = fonctionnalité à préciser selon les règles métier.

Le terme `Support` signifie que l'Admin FarmiO peut intervenir dans le cadre des fonctions d'administration et de support prévues par la plateforme. Cela ne doit pas être interprété comme un accès illimité non audité.

---

# 8. Scope d'accès

Le rôle seul ne suffit pas à déterminer l'accès aux données.

L'accès doit également être limité au périmètre autorisé.

Modèle :

```text
User
 │
 ├── Role
 │
 └── Scope
       │
       ├── Organization
       └── Farm
```

Exemple :

```text
Mamadou
Role: farm_manager
Farm: Ferme Conakry
```

Mamadou peut gérer la Ferme Conakry mais ne peut pas accéder automatiquement à une autre ferme.

---

# 9. MVP : simplification du scope

Pour le premier lancement commercial, privilégier le modèle suivant :

```text
Organization
    │
    └── Farms
          │
          ├── Farm Manager
          ├── Farm Operator
          └── Field Agents
```

Un Responsable ferme peut être associé à une ou plusieurs fermes uniquement si cette fonctionnalité est explicitement activée.

Par défaut, privilégier une association claire à une ferme afin de simplifier l'expérience utilisateur.

Le système doit toutefois être conçu pour supporter plusieurs fermes par utilisateur à l'avenir.

---

# 10. Permissions dans le code

Ne pas disperser les contrôles de rôle dans les widgets.

Éviter :

```dart
if (user.role == 'farm_manager') {
  ...
}
```

dans toute l'application.

Créer une couche centralisée :

```text
core/
└── permissions/
    ├── roles.dart
    ├── permissions.dart
    ├── access_control.dart
    └── access_scope.dart
```

Exemple conceptuel :

```dart
access.can('production.create');
access.can('finance.read');
access.can('users.manage');
```

L'interface Flutter peut utiliser ces permissions pour afficher ou masquer les fonctionnalités.

Mais cela ne constitue PAS la sécurité finale.

---

# 11. Sécurité backend

La sécurité réelle doit être appliquée au niveau PostgreSQL/Supabase.

Flutter ne doit jamais être considéré comme une couche de sécurité.

Même si un bouton Finance est masqué pour un `field_agent`, une tentative directe d'accès à l'API doit être refusée par RLS.

Architecture :

```text
Flutter
   │
   ▼
Supabase Auth
   │
   ▼
PostgreSQL
   │
   ▼
RLS
   │
   ├── Organization isolation
   ├── Farm scope
   └── Role/access rules
```

---

# 12. Structure des comptes

Supabase Auth doit être utilisé pour l'authentification.

Ne pas créer un système d'authentification parallèle.

Structure recommandée :

```text
auth.users
    │
    ▼
profiles
    │
    ▼
organization_members
    │
    ├── organization_id
    ├── user_id
    ├── role
    ├── status
    └── created_at
```

Pour les accès aux fermes :

```text
farm_members
    │
    ├── farm_id
    ├── user_id
    └── role/scope
```

La structure exacte peut évoluer si le modèle de données final nécessite une approche différente.

---

# 13. Statuts des utilisateurs

Les utilisateurs doivent avoir un statut.

Valeurs initiales :

```text
invited
active
suspended
disabled
```

Ne pas supprimer immédiatement un utilisateur qui quitte une organisation.

Son historique doit rester identifiable.

Exemple :

```text
Production créée par Jean
Dépense créée par Fatou
Collecte créée par Mamadou
```

même après la désactivation de leur compte.

---

# 14. Invitations

La création d'un utilisateur client doit privilégier le système d'invitation.

Flux :

```text
Responsable / Admin FarmiO
        │
        ▼
Créer invitation
        │
        ▼
Email / lien
        │
        ▼
Utilisateur accepte
        │
        ▼
Compte Supabase Auth
        │
        ▼
Association à l'organisation
        │
        ▼
Attribution du rôle
```

Une invitation doit avoir :

```text
invitation_id
organization_id
email
role
farm_id
status
expires_at
created_at
```

---

# 15. Audit des actions utilisateurs

Les actions sensibles doivent être associées à l'utilisateur.

Exemples :

```text
created_by
updated_by
deleted_by
```

Lorsque pertinent, conserver également :

```text
device_id
created_at
updated_at
```

Les opérations importantes doivent être enregistrées dans un système d'audit.

Exemples :

* modification du cheptel ;
* suppression/annulation d'une production ;
* modification d'un stock ;
* modification d'une dépense ;
* modification d'une vente ;
* modification d'un paiement ;
* modification d'un rôle ;
* désactivation d'un utilisateur.

---

# 16. Principe UX des rôles

Chaque utilisateur doit voir une interface adaptée à son rôle.

## Responsable ferme

Interface orientée :

```text
Dashboard
KPIs
Cheptel
Production
Stocks
Finance
Rapports
```

## Gestionnaire ferme

Interface orientée :

```text
Dashboard
Stocks
Dépenses
Ventes
Paiements
Créances
Mouvements
Rapports
```

## Agent terrain

Interface orientée :

```text
Collecte
Mortalité
Aliment
Mouvements autorisés
Historique
Synchronisation
```

Ne pas afficher inutilement les fonctionnalités auxquelles l'utilisateur n'a pas accès.

---

# 17. Évolution future des permissions

Le modèle à 4 rôles est volontairement simple pour le lancement.

Ne pas créer immédiatement des rôles tels que :

```text
accountant
supervisor
regional_manager
auditor
stock_manager
production_manager
```

sauf besoin commercial réel.

Si FarmiO doit évoluer vers des permissions plus granulaires, ajouter progressivement :

```text
roles
permissions
role_permissions
```

sans casser les quatre rôles historiques.

Les quatre rôles actuels constituent les rôles métier de référence du MVP et du lancement commercial.

---

# 18. Règle fondamentale

Toujours distinguer :

```text
QUI ?
→ User

QUE PEUT-IL FAIRE ?
→ Role

SUR QUELLES DONNÉES ?
→ Scope

QUI GARANTIT LA SÉCURITÉ ?
→ PostgreSQL / RLS
```

Le système de comptes FarmiO doit rester simple pour l'utilisateur tout en étant suffisamment robuste pour supporter plusieurs organisations, plusieurs fermes, plusieurs utilisateurs et le mode offline.

````

### Un point que je recommande fortement

Dans ton cas, je ne ferais **pas** de `farm_manager` et `farm_operator` deux systèmes complètement séparés techniquement. Ce sont deux rôles métier au-dessus d'une même architecture d'accès.

Le modèle serait donc :

```text
                    Supabase Auth
                         │
                         ▼
                       User
                         │
                  organization_members
                         │
              ┌──────────┼──────────┐
              ▼          ▼          ▼
          farm_manager farm_operator field_agent
              │          │          │
              └──────────┼──────────┘
                         ▼
                    Farm Scope
                         │
                         ▼
                       RLS
````

Cela te donne une architecture **très simple pour l'utilisateur**, mais suffisamment propre techniquement pour faire évoluer FarmiO plus tard sans devoir refaire tout le système d'autorisation.