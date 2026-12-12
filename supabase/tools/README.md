# Outils d'administration

Scripts ponctuels qui **ecrivent reellement** dans la base, contrairement
a `supabase/tests/` qui annule toujours sa transaction.

A n'utiliser que sciemment.

```bash
cd supabase/tools
node create-platform-admin.mjs adresse@exemple.com ["note"]
node repair-auth-user.mjs adresse@exemple.com
node check-platform-admin.mjs adresse@exemple.com
node clear-email-change.mjs [adresse@exemple.com | --tous]
```

Les trois premiers s'enchainent : creer, reparer, verifier. La reparation n'est pas
facultative -- voir `repair-auth-user.mjs` plus bas.

## `create-platform-admin.mjs`

Cree un compte de l'equipe Wousson : ligne dans `auth.users`, identite
`email` dans `auth.identities`, et inscription dans `app.platform_admins`.
Le mot de passe est genere et affiche une seule fois.

Second argument facultatif : la note portee par `app.platform_admins`.
Elle valait 'compte de test' en dur, ce qu'un compte reel n'est pas.

Rappel : un `platform_admin` n'a **aucun** acces aux donnees metier. C'est
la decision de `docs/architecture/ADR-004-acces-support-plateforme.md`,
pas un defaut.

## `repair-auth-user.mjs`

Remet a la chaine vide les colonnes de jetons de `auth.users` laissees a
`NULL`.

GoTrue lit ces colonnes dans des chaines Go non nullables. Un `NULL` y
provoque une erreur de lecture qui remonte a la connexion sous la forme
`Database error querying schema`, message qui ne designe pas la cause.
Tout compte insere directement en base, sans passer par l'API Auth, doit
subir cette reparation.

## `clear-email-change.mjs`

Annule un changement d'adresse reste en attente.

Une demande dont le lien de confirmation n'est jamais ouvert ne s'efface
pas d'elle-meme : `auth.users.email_change` reste rempli, et l'ecran
Securite affiche indefiniment « Changement d adresse en attente » avec une
adresse que plus personne n'attend (ADR-017). Le jeton, lui, expire en
quelques heures : passe ce delai la ligne n'ouvre plus rien, elle ne fait
qu'alarmer.

Sans argument, le script **liste** et n'ecrit rien. Un argument declenche
l'ecriture : une adresse pour un seul compte, `--tous` pour tous ceux que
la liste vient de montrer.
