# Site public Wousson

Le site marketing et documentaire. Il ne contient **aucune donnée métier** et
ne parle jamais à Supabase : il présente le produit, l'explique, et renvoie
vers l'application.

La séparation est celle de `CLAUDE.md` : marketing et documentation ici,
métier dans `apps/app`.

## Pages

| Chemin                           | Rôle                                                                 |
| -------------------------------- | -------------------------------------------------------------------- |
| `/`                              | Proposition de valeur, problèmes traités, contexte, prise de contact |
| `/fonctionnalites`               | Les sept domaines métier, plus fermes, équipes et permissions        |
| `/fonctionnalites/[domaine]`     | Un domaine : ses fonctionnalités, un écran d'exemple, ses règles     |
| `/ressources`                    | Choix entre le guide et le centre d'aide, et à quoi sert chacun      |
| `/a-propos`                      | Pourquoi le produit existe, pour qui, comment il est construit       |
| `/centre-aide` (+ `[categorie]`) | « J'ai un problème » : onze rubriques                                |
| `/guide` (+ `[parcours]`)        | « Comment utiliser » : treize parcours, groupés par rôle             |
| `/informations-legales`          | Mentions, hébergement, confidentialité, CGU, cookies                 |

Les sept domaines sont `cheptel`, `production`, `aliment-stocks`,
`depenses-ventes`, `creances`, `pieces` et `indicateurs`. Une sous-page n'existe que si
le domaine porte des **règles métier** propres : sans elles, elle répéterait
la page mère et diluerait le référencement au lieu de le servir. C'est ce que
gouverne le champ `page` de `FeatureGroup`.

Les concepts abandonnés du produit — lot, bâtiment, base locale,
synchronisation hors ligne — n'apparaissent nulle part (ADR-008, ADR-009).
La ferme est l'unité de gestion.

Plus `sitemap.xml`, `robots.txt` et une page 404.

**Le centre d'aide et le guide ne se mélangent pas.** L'un répond à un
blocage, l'autre apprend un geste. Réunis, ils donnent un endroit où l'on ne
trouve ni l'un ni l'autre.

## Le contenu est une donnée, pas du balisage

`src/content/` porte tout le texte, typé et versionné avec le code :

| Fichier       | Contenu                                                                         |
| ------------- | ------------------------------------------------------------------------------- |
| `site.ts`     | Nom, description, URL, barre haute, colonnes du pied, liens ouverts par Flutter |
| `features.ts` | Domaines et fonctionnalités, seulement celles en service                        |
| `help.ts`     | Rubriques et articles du centre d'aide                                          |
| `guide.ts`    | Parcours et étapes du guide                                                     |
| `legal.ts`    | Sections légales ; un fait non fourni vaut `null`                               |
| `photos.ts`   | Les photos du site et leur crédit (`src/assets/photos/CREDITS.md`)              |
| `mockups.ts`  | Les écrans d'exemple dessinés sur le site, données inventées mais cohérentes    |

Les pages lisent ces modules et n'écrivent aucun texte de fond. Ajouter une
rubrique d'aide, c'est ajouter un objet : la page de liste, la page de détail
et le plan du site suivent seuls.

Aucun CMS n'est nécessaire tant que le contenu tient dans le dépôt. Le jour
où il n'y tiendra plus, ces mêmes types se remplissent depuis une source
distante sans qu'aucune page change.

## Deux règles qui ne se négocient pas

**Seul ce qui est en service figure sur le site.** `CLAUDE.md` interdit de
présenter comme disponible ce qui ne l'est pas. Plutôt que d'étiqueter ce qui
vient, le site n'en parle pas : une fonctionnalité entre dans `features.ts` le
jour où elle est livrée. Un site qui promet un encaissement Mobile Money
inexistant vend un produit que personne ne peut livrer.

**Un écran d'exemple ne montre jamais une vraie ferme.** Les maquettes de
`mockups.ts` sont dessinées en HTML, avec des chiffres inventés qui se
recoupent : aucune donnée de client ne quitte la base pour illustrer le site.

**Un fait juridique ne s'invente pas.** Raison sociale, RCCM, siège,
directeur de publication, région d'hébergement : ce sont des faits, et un
document qui a l'air valable sans l'être est pire que son absence. Ils valent
`null` dans `legal.ts`, la page les affiche comme des champs à renseigner, et
`/informations-legales` porte `robots: { index: false }` tant qu'elle est
incomplète.

## Navigation

Trois entrées : Fonctionnalités, Ressources, À propos. L'accueil est atteint
par le nom de la marque — une entrée « Accueil » occuperait une place pour ce
qu'un logo fait déjà.

À droite, deux actions et **une seule est pleine** : « Essayer Wousson »
ouvre une conversation WhatsApp avec l'éditeur, « Se connecter » mène à
l'application. Deux boutons pleins côte à côte ne donneraient aucune
direction.

`TRIAL_URL` centralise la destination du bouton d'essai. Il ne pointe pas
vers une inscription : il n'y en a pas, une organisation s'ouvre avec
Wousson, et un bouton promettant un compte immédiat mentirait au premier
clic.

Le pied de page tient en quatre colonnes — Produit, Ressources, Entreprise,
Légal. Les entrées légales visent les ancres d'`/informations-legales` :
quatre pages séparées répéteraient le même avertissement d'incomplétude et
disperseraient des textes qui se lisent ensemble.

## Design

Les tokens de `src/app/globals.css` reprennent `docs/design-system.md` :
même palette, mêmes rayons, même ombre. `src/components/ui.tsx` est
l'équivalent Web de `apps/app/lib/shared/widgets/` — les pages choisissent un
composant et un état, elles ne restylent jamais.

**Rien ne dépend du JavaScript.** Le menu mobile est un `<details>` : il
s'ouvre sans script, et `mobile-menu.tsx` ne fait que le refermer après une
navigation. Les apparitions au défilement (`scroll-reveal.tsx`) ne cachent
le contenu qu'une fois le script lancé : sans lui, tout est visible
d'emblée. Toutes les animations se coupent quand le système demande moins de
mouvement (`prefers-reduced-motion`).

**Les photos sont servies par le site**, jamais depuis Unsplash : elles sont
converties en WebP dans `src/assets/photos/`, et `next/image` tourne sans
optimiseur, puisque l'export est statique.

Toutes les pages sont pré-rendues statiquement.

## Variables

| Variable               | Défaut                    | Rôle                                                               |
| ---------------------- | ------------------------- | ------------------------------------------------------------------ |
| `NEXT_PUBLIC_SITE_URL` | `http://localhost:3000`   | Base des URL canoniques, du plan du site et des balises de partage |
| `NEXT_PUBLIC_APP_URL`  | `https://app.wousson.com` | Où pointe « Se connecter »                                         |

Publiques toutes les deux, et c'est voulu : aucun secret n'entre dans un
build client (`docs/security/environment-variables.md`).

## Vérifier

```bash
cd apps/web && npm run format && npm run lint && npm run typecheck && npm run build
```
