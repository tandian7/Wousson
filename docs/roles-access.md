# Rôles et contrôle d'accès

Modèle volontairement simple. Trois rôles seulement. Ne pas créer `accountant`, `supervisor`, `regional_manager`, `auditor`, `stock_manager` ou `production_manager` sans besoin commercial réel.

## Les trois rôles

| Rôle | Libellé | Niveau |
| --- | --- | --- |
| `platform_admin` | Admin Wousson | Plateforme |
| `farm_manager` | Responsable ferme | Client |
| `farm_operator` | Gestionnaire ferme | Client |

L'agent terrain (`field_agent`) a été retiré par
l'[ADR-020](architecture/ADR-020-le-gestionnaire-absorbe-l-agent.md) : le
gestionnaire a repris ses gestes. La valeur reste dans le type PostgreSQL pour
le journal d'audit, et un trigger refuse toute nouvelle attribution.

## Séparation plateforme / client

```
Wousson
└── platform_admin

Organisation cliente
├── farm_manager
└── farm_operator
```

Un utilisateur client n'obtient jamais `platform_admin`. Les accès administratifs de la plateforme sont séparés des accès métier des fermes.

## platform_admin

Utilisateur interne. Crée les organisations, les fermes et les utilisateurs, attribue les rôles, active ou désactive les comptes, gère les abonnements, consulte ce qui est nécessaire au support, intervient sur la configuration d'une organisation quand il le faut.

Son accès aux données d'une organisation se limite au cadre administration et support prévu par le produit, et doit être audité.

## farm_manager (Responsable ferme)

Mission : comprendre la performance de la ferme et prendre les décisions opérationnelles.

Consulte dashboard, KPIs, cheptel, production, mortalité, réformes, stocks, consommation d'aliment, ventes, dépenses, finances, rapports, historique.

Gère le cheptel — mise en place, arrivages, réformes, transferts —, les paramètres opérationnels de la ferme, supervise l'activité des autres utilisateurs, et gère les utilisateurs de sa ferme lorsque la fonctionnalité est activée.

Ne peut pas accéder à une autre organisation, modifier les paramètres globaux, gérer les comptes `platform_admin`, ni toucher aux paramètres techniques de la plateforme.

## farm_operator (Gestionnaire ferme)

Mission : faire tourner la ferme — enregistrer ce qui s'y passe, tenir les stocks et les comptes.

**Terrain** : enregistre la collecte d'œufs et la corrige, déclare les mortalités, sort l'aliment. Consulte ses saisies récentes. Seul rôle à détenir ces gestes : le responsable ne les a pas.

**Il lui faut du réseau.** L'offline a été retiré ([ADR-008](architecture/ADR-008-supabase-source-unique.md)) : c'est un recul assumé, et c'est la saisie de terrain qui le paie. En contrepartie, ce qu'il lit après une saisie est vrai — l'effectif confirmé est celui que PostgreSQL a calculé. Un échec d'enregistrement le lui dit et garde sa saisie à l'écran : il réessaie sans recompter.

Écrans de saisie volontairement simples : gros boutons, aucun clavier obligatoire quand c'est évitable.

**Finance** : créer et modifier des dépenses selon les règles définies, joindre des justificatifs, enregistrer ventes et paiements, suivre les créances, consulter factures et rapports financiers.

**Pièces** : seul rôle client à émettre la facture d'une vente, le reçu d'un encaissement, le bon d'entrée ou de sortie d'un mouvement de stock — trois pièces numérotées par le serveur, imprimées en PDF. Le responsable lit les mêmes écritures mais n'émet aucune pièce : ce n'est pas lui qui les a enregistrées.

**Stocks** : entrées, sorties, inventaires, achats d'aliment, consultation des niveaux, ajustements autorisés.

**Cheptel** : ventes, réformes, transferts, sorties autorisées et autres mouvements prévus.

Ne peut pas gérer les utilisateurs ni les comptes Wousson, clôturer un mois, accéder à une autre organisation, modifier les paramètres globaux ni les permissions de l'admin plateforme.

## Matrice des accès

**Un geste appartient à un seul rôle.** La répartition suit qui fait le
geste, pas qui est le plus haut placé. Un rôle qui a besoin de *voir* obtient
la lecture ; il n'obtient l'écriture que s'il exécute réellement l'action.

| Fonction | platform_admin | farm_manager | farm_operator |
| --- | :-: | :-: | :-: |
| Administrer Wousson | oui | non | non |
| Organisations | oui | non | non |
| Demander la suppression de l'organisation, l'annuler | exécute après 30 jours | **oui** | non |
| Fermer son propre compte | non | **oui**, sauf le dernier responsable | **oui** |
| Fermes | oui | **oui** | consultation |
| Utilisateurs | oui | **oui** | non |
| Indicateurs de la ferme | non | **oui** | non |
| Activité du jour | non | non | **oui** |
| Cheptel (effectif de la ferme) | support | **oui** | consultation |
| Arrivages, réformes, transferts | support | **oui** | **oui** |
| Mortalités | support | non | **oui** |
| Mise en ponte (poussins → pondeuses) | support | non | **oui** |
| Statistiques de ponte | support | **oui** | non |
| Collectes | support | non | **oui** |
| Historique de ses saisies | non | non | **oui** |
| Stocks, inventaires | support | consultation | **oui** |
| Sortie d'aliment | support | non | **oui** |
| Dépenses, ventes, paiements | support | consultation | **oui** |
| Créances | support | consultation | **oui** |
| Relancer un client (ADR-050) | non | **oui** | avec le bloc Ventes |
| Exporter écritures, bilan, relevé (ADR-051) | non | **oui** | non |
| Marges, rapports | support | **oui** | non |
| Clôture mensuelle | non | **oui** | non |
| Abonnement | oui | consultation | consultation |

`support` signifie intervention dans le cadre des fonctions d'administration et de support prévues, jamais un accès illimité non audité.

### Les blocs de gestes

Depuis l'[ADR-027](architecture/ADR-027-le-responsable-distribue-les-gestes.md),
les gestes de saisie n'appartiennent plus à un rôle mais à quatre blocs, que
le responsable attribue à chaque membre, lui compris :

| Bloc | Gestes |
| --- | --- |
| Collecte et cheptel | collecte, mortalité, mise en ponte, réforme, transfert ; effacer une collecte ou une mortalité |
| Aliment et stocks | entrée, sortie, perte, inventaire |
| Ventes et encaissements | vente, encaissement, confirmation |
| Dépenses | dépense, confirmation |

Dans le tableau ci-dessus, « gestionnaire » désigne un membre qui porte les
quatre blocs, ce qu'est tout gestionnaire après la migration. Le rôle garde
la lecture et la décision : gérer les membres et leurs blocs, clôturer un
mois, l'abonnement et les réglages restent au responsable. Les blocs portent
sur l'écriture seulement : tout membre actif lit les données de ses fermes.

Une exception : effacer une collecte ou une mortalité, mois ouvert, reste aussi
au responsable par son rôle. Il ne saisit pas, mais il nettoie ce qu'un membre
a mal saisi, et `audit_log` garde ce qui a été effacé
([ADR-028](architecture/ADR-028-effacer-une-collecte-ou-une-mortalite.md)).

En base, un bloc s'éprouve par `app.has_duty(organization_id, duty)`, jamais
en lisant `om.role` ou `om.duties` dans une fonction.

### Ce que cette répartition interdit

Les rôles **ne sont pas emboîtés**. Un responsable n'a pas « tout ce qu'ont
ses équipes, plus le reste » : par son rôle, il ne saisit ni collecte, ni
mortalité, ni mouvement de stock, ni dépense. Il ne les fait que s'il
s'attribue le bloc correspondant, comme l'éleveur qui travaille seul.

Les gestes de terrain (enregistrer une collecte, déclarer une mortalité,
sortir de l'aliment) **appartiennent à leur bloc, jamais à un rôle**. Ils
appartenaient à l'agent terrain jusqu'à
l'[ADR-020](architecture/ADR-020-le-gestionnaire-absorbe-l-agent.md), au
gestionnaire jusqu'à l'ADR-027.

Le rôle ne dit plus *qui* a compté quand une ferme a plusieurs gestionnaires.
La trace est portée par la personne : `created_by` sur chaque saisie.

*La collecte a failli être ouverte au responsable —
[ADR-011](architecture/ADR-011-le-responsable-saisit-la-collecte.md), écrite
puis abandonnée avant toute migration. Le problème qu'elle décrit reste
entier : une journée manquée l'est définitivement. Ce qui a tranché, c'est
que partager le geste rend indiscernable qui a réellement compté.*

Cette séparation est portée par PostgreSQL, pas seulement par l'interface.
`supabase/tests/permission-parity.mjs` compare la matrice Dart aux policies
profil par profil (un par bloc, depuis l'ADR-027), et `apps/app/test/core/permissions/access_control_test.dart`
vérifie qu'aucun rôle client n'est contenu dans un autre.

## Scope

Le rôle seul ne détermine pas l'accès. Le périmètre compte aussi.

```
User
├── Role
└── Scope
    ├── Organization
    └── Farm
```

Exemple : Mamadou, `farm_manager`, ferme Conakry. Il gère la ferme Conakry et n'accède pas automatiquement à une autre ferme.

## MVP

```
Organization
└── Farms
    ├── farm_manager
    └── farm_operators
```

Par défaut, une association claire à une seule ferme pour simplifier l'expérience. Le multi-ferme par utilisateur reste possible et doit être supporté par le modèle, mais activé explicitement.

## Permissions dans le code

Ne pas disperser les tests de rôle. Éviter :

```dart
if (user.role == 'farm_manager') { ... }
```

Créer une couche centralisée :

```
core/
└── permissions/
    ├── roles.dart
    ├── permissions.dart
    ├── access_control.dart
    └── access_scope.dart
```

Usage :

```dart
access.can('production.create');
access.can('finance.read');
access.can('users.manage');
```

Permissions type : `production.read|create|update|delete`, `livestock.read|movement.create|mortality.create|mortality.delete|laying_start.create`, `inventory.read|create|update`, `finance.read|create|approve|close`, `users.manage`, `billing.manage`.

`livestock.laying_start.create` a sa clé propre plutôt que de se ranger sous `livestock.mortality.create`, qui est pourtant déjà au gestionnaire seul : deux gestes sous une même clé bougeraient ensemble le jour où l'un des deux bouge ([ADR-021](architecture/ADR-021-le-cheptel-se-compte-en-deux-categories.md)).

L'UI utilise ces permissions pour afficher ou masquer. Ce n'est pas la sécurité finale.

## Sécurité réelle

```
Flutter
  -> Supabase Auth
    -> PostgreSQL
      -> RLS
         ├── isolation par organisation
         ├── scope ferme
         └── règles de rôle
```

Même si l'écran Utilisateurs est masqué pour un `farm_operator`, un appel direct à l'API doit être refusé par RLS.

## Comptes et statuts

```
auth.users
  -> profiles
    -> organization_members (organization_id, user_id, role, status, created_at)

farm_members (farm_id, user_id, role/scope)
```

Statuts utilisateur : `invited`, `active`, `suspended`, `disabled`.

Ne pas supprimer un utilisateur qui quitte une organisation : son historique doit rester identifiable (« Collecte créée par Mamadou » reste lisible après désactivation).

## Traçabilité des interventions

Toute écriture sur les quatre tables d'**administration** — `organizations`,
`organization_members`, `farms`, `invitations` — écrit une ligne dans
`audit_log` : qui, quand, sur quelle organisation, valeur avant et après,
appareil.

`is_platform_actor` distingue une intervention de l'équipe Wousson d'un acte
du client. C'est la contrepartie exigée par
[ADR-004](architecture/ADR-004-acces-support-plateforme.md) : le support peut
dépanner, chaque dépannage laisse une trace, et cette trace est isolable en
une requête.

Deux actions portent un nom distinct de la simple mise à jour, parce que ce
sont les seules qui changent ce qu'un compte peut faire :
`permission_change` pour un changement de rôle, `status_change` pour une
suspension ou une réactivation.

Le journal est en **écriture serveur seule**. Aucune policy d'insertion, de
modification ni de suppression n'existe, pour personne — pas même pour
l'équipe plateforme dont c'est le journal. Un auditeur capable d'effacer sa
propre trace n'est pas audité.

L'empreinte des jetons d'invitation en est retirée : le journal est lisible
par tout responsable, un secret n'y a pas sa place.

Les tables d'**exploitation** — collectes, dépenses, ventes — ne sont pas
auditées : leur volume est d'un autre ordre, et cela demandera sa propre
décision avec une politique de rétention.

## Invitations

```
Responsable ou admin plateforme
  -> créer invitation            create_invitation / provision_organization
    -> courriel                  invite-user, puis GoTrue
      -> clic sur le lien        session ouverte, adresse confirmée
        -> lecture               invitation_preview  -- n'écrit rien
          -> première inscription  prénom, nom, mot de passe
            -> acceptation       accept_invitation
              -> appartenance à l'organisation, rattachement à la ferme,
                 rôle, invitation `accepted`
                -> tableau de bord du rôle
```

**Une invitation valide n'est pas un compte utilisable.** Un compte créé par
invitation n'a ni nom ni mot de passe : la session que le lien ouvre est la
seule chose qui l'ouvre, et elle expire. Le mener droit au tableau de bord le
laisserait dehors quelques heures plus tard, et l'écran Paramètres — qui exige
le mot de passe **actuel** — ne pourrait rien pour lui. D'où le formulaire de
première inscription, obligatoire tant que le profil ne porte pas de nom.

**L'acceptation vient en dernier.** L'écran lisait puis acceptait aussitôt :
quiconque fermait l'onglet à ce moment-là était membre avec un profil vide et
sans mot de passe, son invitation consommée. Tant que `accept_invitation` n'a
pas répondu, l'invitation reste `pending` et le lien reste bon.

Quatre refus, quatre conduites, et l'écran les distingue :

| SQLSTATE | Cas | Ce que l'invité doit faire |
| --- | --- | --- |
| `42501` | jeton inconnu, jeton d'autrui, adresse non confirmée | vérifier qu'il est connecté avec l'adresse invitée |
| `22023` | expirée | en redemander une |
| `55000` | déjà acceptée ou révoquée | se connecter, il est déjà membre |
| `23505` | déjà actif dans une autre organisation | s'en faire retirer, ou changer d'adresse |

Les deux premiers cas sont volontairement confondus : répondre « ce jeton
existe mais n'est pas le vôtre » ferait de la fonction un oracle à jetons.

Champs : `invitation_id`, `organization_id`, `email`, `role`, `farm_id`, `status`, `expires_at`, `created_at`.

## UX par rôle

Quatre ou cinq onglets par rôle, dans un ordre fixe. Le premier est l'écran
d'ouverture, le dernier est toujours Compte.

| Rôle | 1 | 2 | 3 | 4 | 5 |
| --- | --- | --- | --- | --- | --- |
| platform_admin | Pilotage | Clients | Fermes | Paiement | Compte |
| farm_manager | Effectif | Finances | Production | Compte | |
| farm_operator | Collecte | Stocks | Ventes | Dépenses | Compte |

Ce qui ne tient pas dans la barre vit dans « Autres fonctionnalités », sur la
fiche Compte :

| Rôle | Autres fonctionnalités |
| --- | --- |
| platform_admin | Support |
| farm_manager | Arrivages · Mouvements · Créances · Bilan mensuel · Fermes · Utilisateurs et invitations |
| farm_operator | Effectif · Arrivages · Mouvements · Historique · Mortalités · Aliment · Créances |

**La déclaration de mortalité est un geste quotidien**, au même moment que la
collecte, et elle vit hors de la barre : celle du gestionnaire est pleine à
cinq. Sa place est à reconsidérer, probablement par fusion dans l'écran
Collecte.

Le dernier onglet est **toujours le compte** : c'est le seul repère commun
entre un ouvrier et un propriétaire. Il n'y a aucun menu de compte dans la
barre haute — le rôle, le profil et la déconnexion vivent là, et nulle part
ailleurs. La barre haute ne garde que le sélecteur de ferme, et seulement
pour qui en a plusieurs.

Retirer un écran d'une barre **ne retire aucun droit**. `farms.create`
(le responsable ouvre ses fermes depuis l'écran Fermes, ADR-042),
`users.manage` et `livestock.read` restent accordées à qui les avait, et
PostgreSQL autorise toujours ces opérations. C'est une décision de navigation,
jamais un retrait d'accès — un test le vérifie écran par écran.

Le gestionnaire ouvre sur **Collecte** : c'est le seul geste de sa journée qui
a une heure. Manquer le soir est définitif, un achat d'aliment se note le
lendemain.

Ces jeux d'onglets ne sont pas des sous-ensembles d'une liste commune.
« Finances » est un onglet unique chez le responsable, qui lit des résultats,
et se scinde en **Ventes** et **Dépenses** chez le gestionnaire, qui exécute
deux gestes distincts à deux moments de la journée. La composition est donc
déclarée par rôle dans `apps/app/lib/app/shell/navigation_layout.dart`, et
filtrée par les permissions : une disposition ne peut jamais accorder plus que
la matrice. Voir [ADR-005](architecture/ADR-005-navigation-par-role.md).

Aucun onglet ne porte de compteur. Les alertes se comptent sur la cloche de la
barre haute, la même à toutes les largeurs. Un badge partout ne signale plus
rien.

Ne pas afficher les fonctionnalités inaccessibles à l'utilisateur. Une
fonctionnalité interdite n'est pas grisée : elle n'apparaît pas.

## Règle fondamentale

```
QUI ?                        -> User
QUE PEUT-IL FAIRE ?          -> Role
SUR QUELLES DONNÉES ?        -> Scope
QUI GARANTIT LA SÉCURITÉ ?   -> PostgreSQL / RLS
```
