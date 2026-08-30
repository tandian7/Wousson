# ADR-001 : Monorepo unique pour les trois surfaces

* Statut : accepte
* Date : 2026-08-26
* Portee : structure du depot, outillage, CI

## Contexte

Wousson comporte trois surfaces (`CLAUDE.md`) : une application Flutter unique
pour Web, Android et iOS, un site public Next.js, et un backend Supabase dont
le schema et les politiques RLS sont du code.

Ces trois surfaces partagent un contrat commun : le schema PostgreSQL, les noms
de roles, les codes de permission et les tokens du design system. Ce contrat
change souvent au debut du produit.

## Decision

Un depot unique, avec une racine plate et explicite :

```
apps/app/            Application Flutter (Web, Android, iOS)
apps/web/            Site public Next.js
supabase/            Migrations, politiques RLS, tests SQL, Edge Functions
docs/                Documentation faisant autorite, ADR inclus
.github/workflows/   Integration continue
```

Regles associees :

1. Chaque surface reste autonome dans son dossier : ses dependances, sa
   configuration d'analyse et ses tests lui appartiennent. Aucun outil de
   gestion de monorepo n'est introduit tant qu'il n'y a pas de code Dart
   partage entre plusieurs paquets.
2. `supabase/migrations/` est la seule definition du schema. Aucun schema n'est
   decrit ailleurs, ni dans l'application ni dans le site.
3. La CI filtre par chemin : une modification limitee a `apps/web/` ne relance
   pas la suite Flutter.
4. Une seule version produit, portee par `apps/app/pubspec.yaml`
   (`docs/workflow.md`, section Versions).

## Consequences

Positif :

* Un changement de schema, sa migration, sa politique RLS, le modele Dart
  correspondant et le test d'isolation tiennent dans une seule pull request,
  donc dans une seule revue.
* La regle « pas de branche `web`, `android` ou `ios` » de `docs/workflow.md`
  devient structurelle : ces plateformes n'existent pas comme dossiers separes,
  seulement comme cibles de build de `apps/app`.
* Les tokens du design system sont declares deux fois au maximum (Dart et CSS),
  cote a cote, a partir de la meme source ecrite dans `docs/design-system.md`.

Negatif, et ce qu'on en fait :

* Le depot demande deux chaines d'outils, Flutter et Node. Chaque poste
  n'installe que celle dont il a besoin ; la CI installe les deux, par job
  separe.
* Sans filtrage par chemin, la CI serait inutilement lente. Le filtrage est
  donc une exigence du workflow, pas une optimisation optionnelle.

## Alternatives ecartees

**Trois depots separes.** Un changement de schema imposerait trois pull
requests coordonnees. Le contrat entre surfaces se desynchroniserait sans que
rien ne le signale.

**Melos ou un gestionnaire de workspace Dart.** Utile a partir de plusieurs
paquets Dart. Il n'y en a qu'un. A reconsiderer le jour ou un paquet `core`
partage est extrait.

**Le site public dans Flutter Web.** Mauvais pour le SEO, qui est la raison
d'etre de cette surface. `docs/architecture.md` tranche deja pour Next.js.
