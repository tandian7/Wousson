# Site public Wousson

Le site marketing et documentaire. Il ne contient **aucune donnée métier** et
ne parle jamais à Supabase : il présente le produit, l'explique, et renvoie
vers l'application. Marketing et documentation ici, métier dans `apps/app`.

## Pages

| Chemin                             | Rôle                                                               |
| ---------------------------------- | ------------------------------------------------------------------ |
| `/`                                | Le titre et l'alvéole animée, le problème, six domaines, les gains |
| `/fonctionnalites`                 | Les six domaines, une icône, un titre et une phrase chacun         |
| `/tarifs`                          | L'abonnement, l'essai, le règlement, le lien vers la démo          |
| `/a-propos`                        | Qui fait Wousson, ses engagements                                  |
| `/contact`                         | WhatsApp, courriel, centre d'aide                                  |
| `/blog` (+ `[article]`)            | Articles pour les éleveurs                                         |
| `/centre-aide` (+ `[categorie]`)   | « J'ai un problème » : dix rubriques, les réponses en accordéon    |
| `/guide` (+ `[parcours]`)          | « Comment utiliser » : dix parcours, gestionnaire puis responsable |
| `/informations-legales/[document]` | Mentions légales, confidentialité, CGU, cookies : un par page      |

Le tout existe aussi sous `/en`, mêmes chemins (ADR-022). Plus `sitemap.xml`,
`robots.txt` et une page 404.

Les six domaines sont `cheptel`, `production`, `aliment-stocks`,
`depenses-ventes` (créances comprises), `pieces` et `indicateurs`. L'ancre de
chacun, sur la page Fonctionnalités, porte son slug.

Les pages retirées ou fusionnées (`/ressources`, les anciennes pages de
domaine, les parcours et rubriques absorbés) sont redirigées par
`public/_redirects`.

## Le contenu est une donnée

`src/content/` porte tout le texte, en français et en anglais (`en/`) :

| Fichier       | Contenu                                                                     |
| ------------- | --------------------------------------------------------------------------- |
| `site.ts`     | URL, menu du haut, pied de page (dérivé du menu), liens ouverts par Flutter |
| `pages.ts`    | Les textes des pages et de leur cadre                                       |
| `features.ts` | Les domaines, seulement ce qui est en service                               |
| `guide.ts`    | Parcours et étapes du guide                                                 |
| `help.ts`     | Rubriques et articles du centre d'aide                                      |
| `blog.ts`     | Les articles du blog                                                        |
| `legal.ts`    | Documents légaux ; un fait non fourni vaut `null`                           |
| `screens.ts`  | Les captures de l'application et la page qui montre chacune                 |

`content/index.ts` refuse de construire le site si les deux langues divergent
(domaines, parcours, rubriques, articles).

**Seul ce qui est en service figure sur le site.** **Aucune règle de calcul
n'y est publiée** : le site dit ce que Wousson calcule, jamais comment. **Une
capture ne montre ni lieu, ni devise, ni chiffre incohérent.**

## Présentation

`src/components/ui.tsx` est l'équivalent Web de
`apps/app/lib/shared/widgets/`. Une forme par usage :

| Forme      | Sert à                                                    |
| ---------- | --------------------------------------------------------- |
| `LinkCard` | Mener quelque part. Seule une carte se clique             |
| `IconList` | Des points parallèles, une icône en tête de chacun        |
| `Faq`      | Des questions et leurs réponses                           |
| `PagerNav` | La suite d'une lecture : des liens, pas des boutons       |
| `Card`     | Un bloc encadré qui ne se clique pas : l'offre des tarifs |

Un seul en-tête (`PageHeader`) pour toutes les pages sauf l'accueil. Deux
fonds : blanc, et le bleu plein des moments forts ; aucun fond pâle. Le texte
secondaire est en `/80`, jamais plus pâle : en dessous, il passe sous 4,5:1.

**Jamais un bloc seul sur la dernière ligne d'une grille** : on supprime ou on
fusionne, on ne change pas le nombre de colonnes.

Chaque rubrique, parcours et article a son icône (`components/icon.tsx`),
celle de l'écran correspondant dans l'application. Un contenu ajouté sans
icône arrête la construction.

**Rien ne dépend du JavaScript.** Menus et accordéons sont des `<details>`.
Les animations, l'alvéole comprise, se coupent quand le système demande moins
de mouvement.

## Variables

| Variable               | Défaut                    | Rôle                                                               |
| ---------------------- | ------------------------- | ------------------------------------------------------------------ |
| `NEXT_PUBLIC_SITE_URL` | `http://localhost:3000`   | Base des URL canoniques, du plan du site et des balises de partage |
| `NEXT_PUBLIC_APP_URL`  | `https://app.wousson.com` | « Se connecter », l'inscription et, pour l'instant, la démo        |

Publiques toutes les deux : aucun secret n'entre dans un build client
(`docs/security/environment-variables.md`).

## Vérifier

```bash
cd apps/web && npm run format && npm run lint && npm run typecheck && npm run build
```
