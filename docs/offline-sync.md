# Offline-first et synchronisation

> ## ⚠ CE DOCUMENT NE DÉCRIT PLUS LE PRODUIT
>
> **Statut : historique.** L'offline a été retiré le 2026-08-28 par
> [ADR-008](architecture/ADR-008-supabase-source-unique.md). L'application
> ne parle qu'à Supabase : ni SQLite, ni file d'attente, ni miroir local.
>
> **Ce qui reste vrai, et qui est toujours en place :**
>
> * l'idempotence par `operation_id`, avec sa contrainte
>   `unique (organization_id, operation_id)` sur chaque table métier ;
> * la règle « une collecte par jour et par ferme » comme **règle métier**,
>   et non comme dédoublonnage ;
> * l'exigence qu'un échec d'enregistrement remonte à l'utilisateur au lieu
>   d'être tranché en silence.
>
> **Ce qui est faux ici :** la chaîne d'écriture par file locale, la chaîne
> de lecture par miroir, la table `sync_operations`, les états
> `pending`/`in_flight`/`applied`/`conflict`/`failed`, et la promesse que
> le réseau n'est pas nécessaire.
>
> **Pourquoi le garder.** Ce texte est le cahier des charges le plus complet
> dont on dispose sur la question. Le jour où l'offline reviendra — il le
> faudra probablement pour la Guinée rurale — c'est d'ici qu'il faudra
> repartir, en traitant cette fois le tirage descendant, qui n'a jamais été
> implémenté et dont l'absence a fait tomber la décision entière.

---

Exigence fondamentale du produit. L'application terrain fonctionne sans connexion. Le réseau n'est jamais une condition nécessaire pour enregistrer une opération terrain.

## Chaîne d'écriture

```
User
  -> Flutter
    -> Domain logic
      -> SQLite / Drift
        -> Sync Queue
             ├── hors ligne : attente
             └── en ligne  : Supabase
```

SQLite est la source locale de travail. Supabase est la source centrale. Une saisie confirmée par l'utilisateur est écrite localement avant tout appel réseau.

## Chaîne de lecture

```
Supabase
  -> MirrorSource        (PostgREST, filtré par RLS)
    -> MirrorRefresher
      -> SQLite / Drift
        -> Écrans
```

Sans elle, un appareil ne verrait que ce qu'il a lui-même saisi : une
installation neuve s'ouvrirait sur des écrans vides alors que la base est
pleine, et deux téléphones de la même ferme s'ignoreraient.

Quatre règles la gouvernent :

1. **Une ligne en attente n'est jamais écrasée.** Le remplacement ne touche
   que les lignes `applied`. C'est « une saisie confirmée n'est jamais
   perdue », appliqué à la lecture.
2. **Ce qui vient du serveur est `applied`** : s'il le connaît, il l'a
   accepté.
3. **Un échec ne modifie rien.** Tout se joue en une transaction — un miroir
   à moitié rempli montrerait une ferme amputée sans le dire.
4. **Le périmètre vient du serveur.** On demande, RLS filtre. Les
   identifiants de ferme passés à la requête bornent le volume, ils ne
   protègent rien.

Le tirage se déclenche à la résolution du périmètre — connexion, changement
de ferme — et après chaque envoi réussi, pour récupérer ce que le serveur a
calculé.

## Responsabilités du sync engine

Partie critique du produit. Il gère :

* création, modification et suppression hors ligne
* retry
* idempotence
* détection de doublons
* conflits
* ordre des opérations
* reconnexion
* reprise après crash
* synchronisation partielle et complète
* erreurs serveur

## Modèle d'opération

Chaque opération synchronisable porte un identifiant unique.

```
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

`operation_id` est généré côté client et sert de clé d'idempotence côté serveur.

## Idempotence

Une opération ne doit jamais être exécutée deux fois à cause d'un retry. Toutes les opérations critiques sont idempotentes.

Implémentation attendue : le serveur enregistre les `operation_id` traités et renvoie le résultat existant plutôt que de rejouer l'écriture. Une contrainte d'unicité sur `(organization_id, operation_id)` est le filet de sécurité minimal.

## Conflits

Deux appareils peuvent produire la même opération ou modifier la même entité. Règles :

* Les événements additifs (collecte, mortalité, mouvement de stock) ne se remplacent pas, ils s'ajoutent. Le dédoublonnage passe par `operation_id`.
* Les mises à jour d'entités portent un `version`. Une écriture sur une version obsolète est rejetée et rejouée avec le nouvel état.
* Aucun conflit ne se résout silencieusement par écrasement de données financières. Il remonte à l'utilisateur ou est mis en quarantaine.

## État visible pour l'utilisateur

L'agent terrain doit voir en permanence :

* s'il est en ligne ou hors ligne
* le nombre de saisies en attente
* l'horodatage et l'auteur de chaque saisie en file
* le résultat de la dernière synchronisation

La file se vide automatiquement au retour du réseau, sans action de l'utilisateur.

## Ce qui ne doit jamais arriver

* Une saisie confirmée puis perdue.
* Une opération dupliquée dans les données parce que le réseau a coupé pendant l'envoi.
* Un blocage de l'UI en attente d'une réponse serveur pour une saisie terrain.
* Une file de synchronisation vidée sans confirmation serveur.
