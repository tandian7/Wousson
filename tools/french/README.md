# Le francais des textes affiches

Trois outils, un seul dictionnaire. Chacun couvre une surface que le
client lit.

| Outil | Surface | Ce qu'il ecrit |
| --- | --- | --- |
| `accentuate.mjs` | Application Flutter | les litteraux Dart |
| `messages-serveur.mjs` | Messages leves par PostgreSQL | une migration |
| `apostrophes-web.mjs` | Site public | les fichiers `apps/web/src` |

Le vocabulaire et ses regles vivent dans `vocabulaire.mjs`. Deux copies
auraient diverge des le premier mot ajoute d'un seul cote.

```bash
node tools/french/accentuate.mjs [--write]
node tools/french/messages-serveur.mjs [--write]   # lit la base : supabase/.env
node tools/french/apostrophes-web.mjs [--write]
```

Sans `--write`, chacun rend un rapport et ne modifie rien.

## Pourquoi ils ont existe

L'application affichait « Securite », « Parametres », « l utilisateur ».
L'explication facile etait une perte d'encodage. Elle etait fausse : la
base, la connexion et les colonnes sont en UTF-8, le site public et les
courriels portent leurs accents depuis toujours. Les 1348 litteraux de
`lib/` n'en portaient aucun parce qu'ils avaient ete **ecrits** sans.

Un remplacement a la main sur 52 fichiers se serait trompe quelque part ;
un `sed` aveugle aurait accentue une cle de base. D'ou ces outils, et leur
seule vraie difficulte : distinguer ce que l'utilisateur lit de ce que le
serveur compare.

## Les messages du serveur

`user_message.dart` laisse passer **tel quel** tout message ecrit par le
projet : lui seul dit a l'exploitant ce qu'il peut faire. « abonnement
echu : la saisie est suspendue » s'affichait donc mot pour mot, sans un
accent, au meme titre qu'un libelle de bouton.

Une migration appliquee ne se modifie pas. `messages-serveur.mjs` produit
donc une migration **nouvelle**, qui recree chaque fonction par
`create or replace`, message corrige, corps inchange.

**Il lit la base, pas les migrations.** Une signature a pu etre remplacee,
supprimee, recreee en chemin ; seul `pg_get_functiondef` dit ce qui vit.
Un depot rejoue depuis zero arrive au meme endroit, puisque les migrations
anterieures ont deja pose ces memes corps.

**Il place sa migration apres la derniere.** L'heure courante peut tomber
avant une migration deja posee ; celle-ci s'appliquerait alors trop tot,
sur des fonctions qui n'existent pas encore.

**Il retire l'echappement devenu inutile.** `l''adresse` porte deux
apostrophes parce que SQL en exige deux pour en ecrire une ; `l’adresse`
s'ecrit tel quel.

Les causes de mortalite par defaut (« Predateur », « Ecrasement ») sont
corrigees a part, dans une migration ecrite a la main : ce sont des
donnees posees par un declencheur, pas des messages. Les declarations deja
enregistrees, elles, ne sont pas reecrites -- voir la migration.

## Ce qu'ils refusent de toucher

* une cle de base ou un `wireName` : `feed`, `orange_money` ;
* une variable d'environnement : `SUPABASE_URL` ;
* une route, y compris avec parametre : `/parametres?tab=${tab.slug}` ;
* une liste de colonnes, meme coupee par une concatenation :
  `'id, email, role, '` -- ou `role` n'est pas un libelle ;
* un chemin de fichier : `.../content/legal.ts` ;
* un `toString()` de diagnostic : `AccessScope(organization: $x, role: $y)` ;
* les fragments que PostgreSQL redige en anglais et que le code compare
  octet pour octet : `already exists`, `deadlock detected` ;
* le corps d'une fonction SQL : seules les chaines levees par `raise` ;
* une ancre d'URL du site : `cout-alveole`.

Cette separation n'est pas devinee : elle existe deja dans le code, ou un
enum porte `wireName` **et** `label`. Les outils s'appuient dessus.

## Ce que le contexte seul tranche

| Cas | Regle |
| --- | --- |
| `a` | verbe devant un participe (« le lien a expiré »), preposition devant un determinant, un pronom, un nom propre, un nombre, `%` ou un infinitif (« signalez-le à Wousson »). Le doute penche vers le verbe : « le lien à expiré » est une faute qui saute aux yeux. |
| `modifie`, `change`, `traite`… | participe derriere un auxiliaire (« est modifié »), derriere `non` ou `déjà` (« Client non renseigné »), present sinon (« elle se modifie »). |
| `regle` | « règle » derriere un determinant, un pronom sujet ou `ne`, « réglé » partout ailleurs. |
| `reserve` | « réservé » devant `à`, `au`, `aux` ; « réserve » sinon. |
| `valide` | **laisse tel quel.** « Cette adresse n'est pas valide » est un adjectif ; la regle du participe l'avait tourne en « validé », qui dit autre chose. |

Les chaines que ces regles ne couvrent pas sont nommees une par une dans
`EXACT` et `GARDER`.

## Ce qu'ils ne lisent pas

Une ligne Dart dont l'interpolation porte elle-meme une apostrophe --
`'${x > 1 ? 's' : ''}'` -- se decoupe aux mauvais endroits.
`accentuate.mjs` s'abstient et la signale en fin de rapport, plutot que
d'ecrire sur un decoupage faux.

## Ce qui les remplace desormais

Les outils etaient une reprise, pas un processus. Ce qui tient dans la
duree, ce sont les tests :

* `apps/app/test/core/i18n/francais_correct_test.dart` echoue si un texte
  de l'application perd un accent ou une apostrophe, et si le site public
  ecrit une apostrophe droite ;
* `supabase/tests/unicode-francais.test.mjs` verifie que le francais
  traverse la base sans perdre un caractere.

**Le dictionnaire du garde est un echantillon, pas un dictionnaire.** Il
couvre ce que le produit ecrit tous les jours. Un mot rare passera ; c'est
delibere, car un garde bavard finit desactive. La liste se complete quand
on mesure ce qui reste, comme l'a fait la seconde passe.

Relancer un outil est sans danger -- tous sont idempotents -- mais ne
devrait plus rien avoir a faire.
