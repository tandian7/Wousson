# Le francais des textes affiches

`accentuate.mjs` reecrit en francais correct les litteraux de chaine des
fichiers Dart de `apps/app` : accents, ligature `œ`, apostrophes d'elision.

```bash
node tools/french/accentuate.mjs           # rapport, n'ecrit rien
node tools/french/accentuate.mjs --write   # applique
```

## Pourquoi il a existe

L'application affichait « Securite », « Parametres », « l utilisateur ».
L'explication facile etait une perte d'encodage. Elle etait fausse : la
base, la connexion et les colonnes sont en UTF-8, le site public et les
courriels portent leurs accents depuis toujours. Les 1348 litteraux de
`lib/` n'en portaient aucun parce qu'ils avaient ete **ecrits** sans.

Un remplacement a la main sur 52 fichiers se serait trompe quelque part ;
un `sed` aveugle aurait accentue une cle de base. D'ou cet outil, et sa
seule vraie difficulte : distinguer ce que l'utilisateur lit de ce que le
serveur compare.

## Ce qu'il refuse de toucher

* une cle de base ou un `wireName` : `feed`, `orange_money` ;
* une variable d'environnement : `SUPABASE_URL` ;
* une route, y compris avec parametre : `/parametres?tab=${tab.slug}` ;
* une liste de colonnes, meme coupee par une concatenation :
  `'id, email, role, '` -- ou `role` n'est pas un libelle ;
* un chemin de fichier : `.../content/legal.ts` ;
* un `toString()` de diagnostic : `AccessScope(organization: $x, role: $y)` ;
* les fragments que PostgreSQL redige en anglais et que le code compare
  octet pour octet : `already exists`, `deadlock detected`.

Cette separation n'est pas devinee : elle existe deja dans le code, ou un
enum porte `wireName` **et** `label`. L'outil s'appuie dessus.

## Ce que le contexte seul tranche

Trois familles de mots n'ont pas de forme unique :

| Cas | Regle |
| --- | --- |
| `a` | verbe devant un participe (« le lien a expiré »), preposition devant un determinant, un nom propre ou un infinitif (« signalez-le à Wousson »). Le doute penche vers le verbe : « le lien à expiré » est une faute qui saute aux yeux. |
| `modifie`, `change`, `traite`… | participe seulement derriere un auxiliaire (« est modifié »), present sinon (« elle se modifie »). |
| `regle` | « règle » derriere un determinant ou un pronom sujet, « réglé » partout ailleurs. |

Les chaines que ces regles ne couvrent pas sont nommees une par une dans
`EXACT` et `GARDER`.

## Ce qu'il ne lit pas

Une ligne dont l'interpolation porte elle-meme une apostrophe --
`'${x > 1 ? 's' : ''}'` -- se decoupe aux mauvais endroits. L'outil
s'abstient et la signale en fin de rapport, plutot que d'ecrire sur un
decoupage faux. Elles etaient douze ; elles ont ete reprises a la main.

## Ce qui le remplace desormais

L'outil etait une reprise, pas un processus. Ce qui tient dans la duree
est le test `apps/app/test/core/i18n/francais_correct_test.dart` : il
echoue si un mot francais perd son accent ou une elision son apostrophe.
`supabase/tests/unicode-francais.test.mjs` tient l'autre bout : le
francais traverse la base sans perdre un caractere.

Relancer `accentuate.mjs` est sans danger -- il est idempotent -- mais ne
devrait plus rien avoir a faire.
