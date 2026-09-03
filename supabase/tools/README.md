# Outils d'administration

Scripts ponctuels qui **ecrivent reellement** dans la base, contrairement
a `supabase/tests/` qui annule toujours sa transaction.

A n'utiliser que sciemment.

```bash
cd supabase/tools
node create-platform-admin.mjs adresse@exemple.com ["note"]
node repair-auth-user.mjs adresse@exemple.com
node check-platform-admin.mjs adresse@exemple.com
```

Les trois s'enchainent : creer, reparer, verifier. La reparation n'est pas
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
