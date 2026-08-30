# ADR-006 : SQLite est la source de lecture des ecrans terrain

* Statut : **REMPLACE** par [ADR-008](ADR-008-supabase-source-unique.md), le 2026-08-28
* Date : 2026-08-27
* Portee : offline, synchronisation, donnees, performance

> **Cette decision ne s'applique plus.** Le miroir SQLite et la file de
> synchronisation ont ete retires : l'application ne parle qu'a Supabase.
>
> Le point 6 ci-dessous — le tirage descendant — n'a jamais ete implemente,
> et c'est ce manque qui a fait tomber la decision entiere : une couche
> offline qui ne redescend rien n'est pas de l'offline. Le raisonnement
> complet est dans l'ADR-008.
>
> Ce texte est conserve tel quel. Il documente ce qui a ete tente, et il
> reste le meilleur point de depart le jour ou l'offline sera rebati.

## Contexte

`docs/offline-sync.md` pose une exigence sans ambiguite :

> SQLite est la source locale de travail. Supabase est la source centrale.
> Une saisie confirmee par l'utilisateur est ecrite localement avant tout
> appel reseau.

La moitie ecriture de cette chaine existe : `core/sync/` porte la file,
l'idempotence, le reessai, la quarantaine et la distinction entre rejeu et
conflit. **La moitie lecture n'existe pas.** La base Drift ne contient que
`sync_operations` et `local_settings` ; aucune table metier.

Les fonctionnalites livrees jusqu'ici -- utilisateurs, console plateforme --
lisent directement Supabase par PostgREST. Cela n'a jamais pose probleme
parce qu'aucune ne s'adresse a l'agent terrain.

La collecte du soir, elle, se saisit dans un poulailler. En Guinee, sur un
telephone d'entree de gamme, souvent sans reseau. Un ecran qui interroge le
serveur pour afficher le lot sur lequel saisir ne fonctionne pas la ou le
produit doit fonctionner.

## Decision

### 1. On miroite ce que l'agent terrain lit, rien d'autre

| Table | Miroir local | Pourquoi |
| --- | --- | --- |
| `flocks` | oui | il faut designer le lot sur lequel on saisit |
| `flock_events` | oui | l'effectif s'en deduit, et il s'affiche |
| `egg_collections` | oui | ses saisies des sept derniers jours |
| `expenses`, `sales`, `payments` | non | ecrans de gestionnaire et de responsable |
| `organizations`, `organization_members`, `invitations` | non | administration |
| `subscriptions`, `plans`, `audit_log` | non | administration |

Le critere est unique et se pose une fois : **un ecran destine a l'agent
terrain lit SQLite ; tout autre ecran lit Supabase.**

Ce n'est pas de la frilosite. Miroiter une table a un cout permanent --
schema local a maintenir, migration Drift a chaque evolution, tirage a
reconcilier, place sur un telephone qui n'en a pas beaucoup. Miroiter les
finances pour un responsable qui travaille au bureau avec du reseau serait
payer ce cout sans rien acheter.

`users_repository.dart` et `platform_repository.dart` restent donc inchanges,
et c'est correct.

### 2. Une ecriture est locale d'abord, toujours

```
saisie -> domaine -> Drift (pending) -> file -> reseau -> Supabase
                        ^                                    |
                        +---------- marquee applied ---------+
```

L'insertion locale precede le depot dans la file. Jamais l'inverse. Une
saisie confirmee doit survivre a une application fermee dans la seconde qui
suit -- ce qui arrive, un telephone se verrouille.

L'ecran ne bloque jamais sur le reseau. `docs/offline-sync.md` l'interdit
nommement.

### 3. L'etat local d'une ligne emprunte le vocabulaire de la file

Chaque table metier locale porte une colonne d'etat qui reprend
**exactement** les valeurs de `SyncStatus` : `pending`, `in_flight`,
`applied`, `conflict`, `failed`.

Un second vocabulaire -- `synced`, `dirty`, `sent` -- obligerait a une table
de correspondance, donc a un endroit de plus ou les deux couches peuvent
diverger. `supabase/tests/sync-contract.mjs` verifie deja ce vocabulaire
contre les types PostgreSQL ; le reutiliser fait beneficier les tables
metier de ce controle sans rien ajouter.

### 4. L'effectif local compte les evenements en attente

Point le plus delicat de cette ADR.

ADR-003 interdit tout agregat stocke : l'effectif se recalcule depuis les
evenements. Localement, la somme doit porter sur **tous** les evenements
presents, y compris ceux qui n'ont pas encore ete envoyes.

```
effectif = Σ arrival + transfer_in − mortality − culling − transfer_out
```

sur les lignes locales, quel que soit leur etat de synchronisation.

Ne compter que les lignes `applied` produirait le pire comportement
possible : l'agent declare cinq mortalites, l'effectif ne bouge pas, il
conclut que sa saisie n'a pas ete prise et recommence. Le systeme
fabriquerait lui-meme les doublons qu'il est cense empecher.

Le calcul est un **miroir exact de la vue `flock_populations`**. Deux
implementations de la meme regle peuvent diverger sans que personne le
remarque : un test compare les deux sur le meme jeu d'evenements, dans
l'esprit de `permission-parity.mjs`.

Une ligne `conflict` ou `failed` reste comptee, mais elle est signalee a
l'ecran. La retirer du calcul reviendrait a corriger silencieusement une
saisie que l'utilisateur croit enregistree.

### 5. Un conflit se voit

`supabase_sync_transport.dart` distingue deja les deux violations d'unicite
qui portent le meme SQLSTATE :

* `*_operation_unique` -- un rejeu, donc un succes ;
* `egg_collections_one_per_day` -- deux appareils ont saisi la collecte du
  meme soir sur le meme lot. Ce n'est pas un doublon technique mais un
  desaccord reel entre deux personnes.

Le second doit remonter jusqu'a l'ecran. La ligne locale passe en
`conflict`, et l'agent voit laquelle. Trancher a sa place -- garder la
premiere, ou la derniere -- reviendrait a perdre une saisie sans le dire.

### 6. Rafraichissement : tirage complet, limite au perimetre

> **Implemente** par `core/sync/mirror_refresher.dart`, avec sa source
> `MirrorSource` -- meme separation que `SyncTransport` pour l'envoi, donc
> testable sans serveur.
>
> Ce point est reste une decision non ecrite pendant plusieurs iterations, et
> le cout s'est vu : l'application ne montrait QUE ce que l'appareil avait
> lui-meme saisi. Une installation neuve s'ouvrait sur des ecrans vides
> alors que la base etait pleine, et deux telephones de la meme ferme
> s'ignoraient.


A la connexion, puis apres chaque vidage de file reussi : un tirage des
tables miroitees, limite aux fermes du perimetre resolu par le serveur.

Pas de tirage incremental, pas de temps reel. Le volume le permet largement
-- une collecte par lot et par jour -- et les deux ajouteraient un etat a
reconcilier pour un gain nul a cette echelle. Ce sont des decisions
separees, a prendre quand le volume les imposera.

**Le perimetre du tirage vient du serveur, jamais du client.** Un tirage qui
demanderait « toutes les fermes de mon organisation » ferait du filtre
client une frontiere de securite, ce qu'il n'est pas. RLS filtre ; le client
demande.

## Consequences

**Le cache local n'est pas une source de verite.** Il peut etre efface a tout
moment sans perte : les saisies en attente vivent dans la file, qui est
sauvegardee avec lui. Ce qui a ete confirme par le serveur est sur le
serveur.

**Chaque table miroitee coute une migration Drift.** `schemaVersion` augmente
a chaque ajout, avec sa `MigrationStrategy`. C'est le prix du hors ligne, et
c'est la raison de ne miroiter que le necessaire.

**Le chiffrement local n'est pas traite ici.** Le fichier SQLite d'un
telephone se lit. Aucune donnee financiere n'y figure -- c'est une
consequence heureuse du critere retenu -- mais un effectif de cheptel reste
une donnee commerciale.

TODO(PRODUCTION): decider du chiffrement de la base locale avant qu'une
donnee financiere n'y entre. Aujourd'hui aucune n'y est, et le critere du
point 1 fait que la question ne se pose pas encore.

## Alternatives ecartees

**Tout miroiter.** Simple a decrire, couteux a tenir : chaque evolution de
schema serveur imposerait une migration locale, y compris pour des tables
qu'aucun ecran hors ligne ne lit.

**Ne rien miroiter, et se contenter d'une file d'ecriture.** L'agent
pourrait saisir hors ligne mais ne verrait ni ses lots, ni ses saisies de la
veille. Il saisirait a l'aveugle, ce qui produit des erreurs que personne ne
rattrape ensuite.

**Utiliser le cache de PostgREST ou la persistance de Supabase.** Aucun des
deux n'offre de file d'ecriture durable avec idempotence, reessai et
quarantaine. C'est precisement ce que `core/sync/` fournit deja.
