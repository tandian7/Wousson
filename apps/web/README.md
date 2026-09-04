# Site public Wousson

Le site marketing et documentaire. Il ne contient **aucune donnée métier** et
ne parle jamais à Supabase : il présente le produit, l'explique, et renvoie
vers l'application.

La séparation est celle de `CLAUDE.md` : marketing et documentation ici,
métier dans `apps/app`.

## Pages

| Chemin                           | Rôle                                                                      |
| -------------------------------- | ------------------------------------------------------------------------- |
| `/`                              | Proposition de valeur, problèmes traités, contexte, état du produit       |
| `/fonctionnalites`               | Les sept domaines métier, plus organisation et ce qui arrive              |
| `/fonctionnalites/[domaine]`     | Un domaine : ses fonctionnalités et les règles qu'il applique             |
| `/tarifs`                        | Ce que comprend l'abonnement, comment il est construit, comment commencer |
| `/ressources`                    | Choix entre le guide et le centre d'aide, et à quoi sert chacun           |
| `/a-propos`                      | Pourquoi le produit existe, pour qui, comment il est construit            |
| `/centre-aide` (+ `[categorie]`) | « J'ai un problème » : onze rubriques                                     |
| `/guide` (+ `[parcours]`)        | « Comment utiliser » : treize parcours, groupés par rôle                  |
| `/informations-legales`          | Mentions, hébergement, confidentialité, CGU, cookies                      |

Les sept domaines sont `cheptel`, `production`, `aliment-stocks`,
`depenses-ventes`, `creances`, `pieces` et `indicateurs`. Une sous-page n'existe que si
le domaine porte des **règles métier** propres : sans elles, elle répéterait
la page mère et diluerait le référencement au lieu de le servir. C'est ce que
gouverne le champ `page` de `FeatureGroup`.

Les concepts abandonnés du produit — lot, bâtiment, base locale,
synchronisation hors ligne — n'apparaissent nulle part, sauf pour dire
qu'ils ont été retirés (ADR-008, ADR-009). La ferme est l'unité de gestion.

Plus `sitemap.xml`, `robots.txt` et une page 404.

**Le centre d'aide et le guide ne se mélangent pas.** L'un répond à un
blocage, l'autre apprend un geste. Réunis, ils donnent un endroit où l'on ne
trouve ni l'un ni l'autre.

## Le contenu est une donnée, pas du balisage

`src/content/` porte tout le texte, typé et versionné avec le code :

| Fichier       | Contenu                                                                         |
| ------------- | ------------------------------------------------------------------------------- |
| `site.ts`     | Nom, description, URL, barre haute, colonnes du pied, liens ouverts par Flutter |
| `features.ts` | Domaines et fonctionnalités, chacune avec son `FeatureStatus`                   |
| `help.ts`     | Rubriques et articles du centre d'aide                                          |
| `guide.ts`    | Parcours et étapes du guide                                                     |
| `pricing.ts`  | Offres, dimensions de l'abonnement, ce qu'il comprend                           |
| `legal.ts`    | Sections légales ; un fait non fourni vaut `null`                               |

Les pages lisent ces modules et n'écrivent aucun texte de fond. Ajouter une
rubrique d'aide, c'est ajouter un objet : la page de liste, la page de détail
et le plan du site suivent seuls.

Aucun CMS n'est nécessaire tant que le contenu tient dans le dépôt. Le jour
où il n'y tiendra plus, ces mêmes types se remplissent depuis une source
distante sans qu'aucune page change.

## Deux règles qui ne se négocient pas

**Le statut d'une fonctionnalité est réel.** `CLAUDE.md` interdit de
présenter comme disponible ce qui ne l'est pas. `STATUS_LABEL` distingue
`Disponible`, `En développement` et `Prévu`, et l'accueil comme la page
Fonctionnalités affichent l'étiquette. Un site qui promet un encaissement
Mobile Money inexistant vend un produit que personne ne peut livrer.

**Un prix ne s'invente pas non plus.** `public.plans` porte le catalogue
commercial, et `PRICING_PLANS` le publie tel quel — une seule offre
aujourd'hui, celle que le serveur applique. Vider ce tableau ramène le
bandeau d'attente à la place de la grille, sans toucher à la page : `/tarifs`
dit alors en haut qu'aucun montant n'est arrêté, plutôt que d'afficher une
grille que personne n'a décidée.

**Un fait juridique ne s'invente pas.** Raison sociale, RCCM, siège,
directeur de publication, région d'hébergement : ce sont des faits, et un
document qui a l'air valable sans l'être est pire que son absence. Ils valent
`null` dans `legal.ts`, la page les affiche comme des champs à renseigner, et
`/informations-legales` porte `robots: { index: false }` tant qu'elle est
incomplète.

## Navigation

Quatre entrées : Fonctionnalités, Tarifs, Ressources, À propos. L'accueil est
atteint par le nom de la marque — une entrée « Accueil » occuperait une place
pour ce qu'un logo fait déjà.

À droite, deux actions et **une seule est pleine** : « Essayer Wousson »
mène à `/tarifs#commencer`, « Se connecter » à l'application. Deux boutons
pleins côte à côte ne donneraient aucune direction.

`TRIAL_PATH` centralise la destination du bouton d'essai. Il ne pointe pas
vers une inscription : il n'y en a pas, une organisation s'ouvre avec
Wousson, et un bouton promettant un compte immédiat mentirait au premier
clic.

Le pied de page tient en quatre colonnes — Produit, Ressources, Entreprise,
Légal. Les entrées légales visent les ancres d'`/informations-legales` :
quatre pages séparées répéteraient le même avertissement d'incomplétude et
disperseraient des textes qui se lisent ensemble.

**Documentation technique et blog n'existent pas.** Ils sont annoncés sur
`/ressources` avec une pastille « Prévu », sans lien : une entrée de menu qui
mène à une page vide use la confiance plus vite qu'une absence.

## Design

Les tokens de `src/app/globals.css` reprennent `docs/design-system.md` :
même palette, mêmes rayons, même ombre. `src/components/ui.tsx` est
l'équivalent Web de `apps/app/lib/shared/widgets/` — les pages choisissent un
composant et un état, elles ne restylent jamais.

**Aucun JavaScript n'est chargé pour la navigation.** Le menu mobile est une
liste qui défile, pas un composant client : sur un site qui n'est que du
texte, un menu déroulant coûterait un moteur de rendu pour une interaction
qu'un doigt fait déjà.

Les 38 pages sont pré-rendues statiquement.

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
