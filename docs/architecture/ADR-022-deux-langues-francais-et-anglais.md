# ADR-022 : Deux langues, le français et l'anglais

**Statut** : acceptée
**Date** : 2026-09-22
**Remplace** : rien
**Liée à** : [ADR-008](ADR-008-supabase-source-unique.md), [ADR-013](ADR-013-deploiement-cloudflare.md)

## Contexte

Le produit n'existe qu'en français. Environ 730 phrases sont écrites en dur
dans `apps/app/lib`, le site public tient ses textes dans
`apps/web/src/content`, et 167 messages levés par les fonctions PostgreSQL
s'affichent tels quels chez le client (`user_message.dart`).

Une clientèle anglophone (Sierra Leone, Liberia, Ghana, Gambie, Nigeria)
ne peut ni évaluer le produit sur le site, ni s'en servir.

`profiles.locale` existe depuis la première migration, avec `'fr'` par
défaut, mais rien ne la lit et rien ne borne sa valeur.

## Décision

**Deux langues, et deux seulement : le français, par défaut, et l'anglais.**
Une troisième langue sera une nouvelle décision, pas une ligne de
configuration.

### Application

**Les textes vivent dans deux catalogues ARB**, `lib/l10n/app_fr.arb` et
`lib/l10n/app_en.arb`, compilés par `flutter gen-l10n`
(`flutter_localizations`, `intl`). Le français est le catalogue modèle :
une clé absente en anglais fait échouer un test, pas l'écran.

C'est une étape de génération de code, que l'ADR-008 avait fait
disparaître avec `drift`. Elle revient parce que les pluriels (« 1 poule »,
« 2 poules » ; « 1 hen », « 2 hens »), les formats de nombres et de dates,
et les textes des widgets Material (sélecteur de date, boutons de
dialogue) ont une implémentation officielle, maintenue, que rien d'écrit à
la main n'égalerait.

**La langue suit la personne, et l'appareil s'en souvient.**

- `profiles.locale` porte la langue du compte. Une contrainte la borne à
  `'fr'` ou `'en'`. `profiles_update` autorise déjà chacun à réécrire son
  propre profil, et lui seul : aucune policy nouvelle.
- Une copie locale (`shared_preferences`) garde l'écran de connexion dans
  la langue choisie après une déconnexion, avant que le compte soit lu.
  Elle ne décide de rien quand un compte est connecté : c'est le profil
  qui fait foi, et la copie s'aligne sur lui.
- Sans copie ni compte, l'application démarre en français.

La copie locale n'est pas un retour de l'offline (ADR-008) : elle ne
contient aucune donnée métier, seulement un code de langue.

**On choisit sa langue quand on le veut.** Rien ne la demande après la
connexion. Avant, un sélecteur discret occupe le coin des écrans
d'accueil (« Français ▾ »), comme sur la plupart des sites. Une fois
connecté, la langue se change dans Paramètres, rubrique « Langue », et
nulle part ailleurs.

**Le changement est immédiat.** `MaterialApp.locale` lit un provider ;
changer de langue reconstruit l'arbre, sans redémarrage.

**Les nombres et les dates suivent la langue.** 1 234,5 et 22 sept. 2026
en français ; 1,234.5 et Sep 22, 2026 en anglais. Une devise reste la
devise : GNF ne se convertit pas.

**Les messages du serveur ne changent pas de langue côté serveur.** Les
167 `raise exception` restent en français : les réécrire imposerait de
redéfinir chaque fonction dans une nouvelle migration. Le client les
traduit, par un catalogue qui associe chaque message français à sa
traduction, avec ses paramètres. Un test lit les migrations, en extrait
chaque message, et échoue si l'un n'a pas de traduction anglaise. Un
message inconnu, s'il en arrivait un, s'affiche en anglais générique,
jamais en français.

### Site public

**Deux arbres, `/` en français et `/en/` en anglais.** Le français reste à
la racine : les adresses déjà indexées ne bougent pas. Chaque page déclare
son équivalent (`hreflang`), le plan du site les annonce toutes, et un
sélecteur « FR | EN », dans l'en-tête, le menu mobile et le pied de
page, ouvre la même page dans l'autre langue.

**Les chemins anglais sont les chemins français, préfixés.**
`/en/guide/bien-demarrer/` traduit `/guide/bien-demarrer/`. Des segments
traduits (`/en/features/`) liraient mieux, mais chaque page aurait alors
besoin d'une table de correspondance pour le sélecteur, pour `hreflang`
et pour l'application Flutter ; un préfixe n'en demande aucune.

**Deux mises en page racines, une par langue**, `app/(fr)` et
`app/(en)/en`. C'est la seule façon, dans un site statique, que
`<html lang>` soit juste. Les pages s'écrivent une fois, dans
`src/views/`, et reçoivent la langue ; les fichiers de route ne font que
les appeler. La page 404 est unique (`app/global-not-found.tsx`) : un
site statique ne sait pas de quelle langue venait l'adresse inconnue,
elle parle donc aux deux.

**Le contenu anglais est un second jeu de fichiers typés**
(`src/content/en/`), avec les mêmes types que le français. Une page qui
existe dans une langue et pas dans l'autre fait échouer la construction
(`src/content/index.ts`).

**Les documents légaux sont traduits, et le français fait foi.** Chaque
page légale anglaise l'annonce en tête.

## Conséquences

- Un texte affiché ne s'écrit plus en dur dans un widget : il passe par
  `context.l10n`. Le test du français (`francais_correct_test.dart`) lit
  désormais les catalogues.
- Ajouter un texte, c'est ajouter une clé aux deux catalogues. Le test de
  parité le rappelle à qui oublie l'anglais.
- Un message PostgreSQL nouveau exige sa traduction dans la même PR que
  sa migration.
- `APP_DOC_LINKS` pointe vers la version de la langue active.
- Les courriels d'authentification (Brevo, gabarits GoTrue) restent en
  français. Les traduire demande un gabarit par langue et un aiguillage
  que GoTrue n'offre pas : ce sera une décision à part.
