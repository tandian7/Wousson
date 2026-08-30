# ADR-008 — Supabase est la seule source de données de l'application

**Statut** : accepté
**Date** : 2026-08-28
**Remplace** : [ADR-006](ADR-006-modele-de-lecture-local.md)

## Contexte

L'application embarquait un miroir SQLite (Drift) et une file de
synchronisation. Le principe posé par l'ADR-006 : miroiter localement ce que
l'agent de terrain lit, écrire dans une file locale, pousser quand le réseau
revient.

À l'usage, quatre comptes de test ouvraient une application vide alors que la
base contenait deux lots et dix collectes. L'écran Cheptel affichait « Aucun
lot ». L'écran Lots affichait « Aucune ferme, votre compte n'est rattaché à
aucune organisation ».

L'analyse a montré deux défauts, dont un seul était réparable :

1. **La moitié descendante n'existait pas.** `core/sync/` ne faisait que
   pousser. Le point 6 de l'ADR-006 décrivait le tirage ; il n'a jamais été
   implémenté. Conséquence : une installation neuve ne voyait rien, jamais,
   et deux téléphones de la même ferme ne voyaient pas les saisies l'un de
   l'autre.

2. **Le miroir bloquait la lecture du périmètre.** `currentFarmIdProvider`
   attendait un réglage stocké dans SQLite avant de résoudre quoi que ce
   soit. Sur une plateforme où cette base ne s'ouvre pas — le Web sans
   `sqlite3.wasm` servi correctement — l'attente ne se terminait pas, et
   chaque écran métier affichait « aucune ferme ». Le message était faux, et
   surtout il éteignait l'erreur : ni l'utilisateur ni celui qui débogue ne
   pouvaient savoir ce qui n'allait pas.

Le premier défaut était un manque de code. Le second était structurel : une
couche locale s'était interposée entre l'utilisateur et la vérité, et pouvait
mentir sans le dire.

## Décision

**L'application ne parle qu'à Supabase.** Aucune base de données sur
l'appareil, aucune file locale, aucun miroir.

Retiré :

| | |
| --- | --- |
| `lib/core/database/` | Drift, schéma local, tables miroir |
| `lib/core/sync/` | file d'attente, transport, réessai, quarantaine |
| `lib/features/farms/data/farm_preference.dart` | ferme choisie, persistée sur l'appareil |
| `public.sync_operations` | registre serveur de la file |
| `sync.read` | permission qui n'ouvrait que cette table |

Conservé :

* **`operation_id` sur les tables métier**, avec sa contrainte
  `unique (organization_id, operation_id)`. L'idempotence n'était pas une
  affaire de file : le réseau peut couper après que le serveur a écrit mais
  avant que la réponse arrive. L'utilisateur réessaie, et c'est cette
  contrainte — pas la file — qui refuse le doublon.
* **La ferme de travail**, désormais en mémoire seulement. Elle est
  redemandée à chaque lancement, sans effet pour qui n'a qu'une ferme, ce qui
  est le cas de la quasi-totalité des agents.

## Conséquences

**Ce qu'on gagne.**

Une seule source de vérité, donc une seule chose à croire. Ce qu'un écran
affiche vient du serveur ou n'est pas affiché. Un effectif confirmé après une
déclaration de mortalité est celui que PostgreSQL a calculé, non un total
local qui pouvait encore être refusé à l'envoi.

Le calcul d'effectif n'a plus qu'une implémentation, la vue
`flock_populations`. La table des signes qui vivait dans `FlockEventType`
— « une mortalité retranche, un arrivage ajoute » — a disparu du Dart : deux
implémentations d'une même règle métier finissent par diverger, et cette
règle-là décide de ce qu'un éleveur croit posséder.

Trois états au lieu d'un. Chargement, erreur et « réellement vide » ne se
confondent plus. `CurrentFarmGuard` les distingue, et un écran qui échoue le
dit avec un bouton pour réessayer.

**Ce qu'on perd, et il faut le nommer.**

`CLAUDE.md` place « Offline et synchronisation » au troisième rang des
priorités, avant l'intégrité financière. Cette décision y déroge
délibérément. **Sans réseau, l'application ne fonctionne pas.** L'agent de
terrain qui saisit sa collecte dans un poulailler sans couverture ne peut pas
enregistrer.

C'est un recul assumé, pas un oubli. Le raisonnement : une couche offline qui
ne redescend jamais rien n'est pas de l'offline, c'est un cache d'écriture
qui donne l'illusion de fonctionner. Elle coûtait la complexité complète de
l'offline sans en offrir la propriété — et elle cassait le cas connecté, qui
est le cas courant. Mieux vaut un produit qui exige le réseau et le dit qu'un
produit qui prétend s'en passer et perd la donnée en silence.

**Ce que cela laisse ouvert.**

Le retour de l'offline reste possible et sera probablement nécessaire pour la
Guinée rurale. Il fera l'objet d'un ADR à part entière, et il devra alors
traiter le tirage descendant, la résolution de conflits et la reprise après
réinstallation — c'est-à-dire tout ce que l'ADR-006 décrivait sans que ce
soit écrit. On ne le rebâtit pas tant que le produit connecté n'est pas juste.

## Contrat de vérification retiré

`supabase/tests/sync-contract.mjs` comparait le vocabulaire de la file locale
aux types PostgreSQL. Il n'a plus d'objet : les deux côtés qu'il rapprochait
n'existent plus qu'à un seul. Le contrat de parité des permissions et le
contrôle des secrets restent en place.
