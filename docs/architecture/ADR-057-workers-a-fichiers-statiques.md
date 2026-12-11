# ADR-057 : Les deux surfaces passent de Pages à Workers, sans une ligne de script

**Statut** : acceptée
**Date** : 2026-12-11
**Remplace** : la partie « Cloudflare Pages » de l'[ADR-013](ADR-013-deploiement-cloudflare.md)
**Liée à** : [ADR-008](ADR-008-supabase-source-unique.md), [ADR-013](ADR-013-deploiement-cloudflare.md)

## Contexte

L'ADR-013 a placé le site public et l'application sur deux projets
Cloudflare Pages, alimentés par GitHub Actions. Deux faits ont changé
depuis.

1. **Cloudflare oriente désormais les sites statiques vers Workers.** Un
   Worker peut servir un dossier de fichiers sans exécuter de script, au
   même coût : les requêtes vers ces fichiers sont gratuites dans les deux
   cas. Pages continue de fonctionner, mais les nouveautés arrivent sur
   Workers.
2. **Les deux surfaces quittent le compte Cloudflare qui les héberge.** Le
   domaine, la zone et les projets passent sur le compte de développement.
   Il faut de toute façon recréer les deux surfaces. Les recréer en Pages
   pour les migrer plus tard ferait deux migrations au lieu d'une.

Un troisième fait pèse en faveur du changement. Pages garde la main sur le
`Cache-Control` de ses fichiers : la règle posée le 5 septembre 2026 dans
`apps/app/web/_headers` n'a jamais été servie (voir la sonde
`X-Wousson-Cache` dans ce fichier). Un Worker sert les en-têtes de
`_headers` tels qu'ils sont écrits, `Cache-Control` compris : vérifié avec
`wrangler dev`, la sonde apparaît.

## Décision

**Deux Workers sans script, qui ne servent que des fichiers. Rien d'autre
ne change dans l'ADR-013.**

| Domaine | Worker | Configuration | Dossier servi |
| --- | --- | --- | --- |
| `wousson.com` | `wousson-site` | `apps/web/wrangler.jsonc` | `out/` |
| `app.wousson.com` | `wousson-app` | `apps/app/wrangler.jsonc` | `build/web` |

Ce que l'ADR-013 fixait reste vrai, et c'était l'essentiel :

- **Rien ne se déploie sans avoir été vérifié.** La CI construit, vérifie,
  puis publie avec `wrangler deploy`. Le job de publication dépend
  toujours du job de vérification. L'application publie l'artefact testé,
  jamais une recompilation.
- **Cloudflare ne s'interpose pas entre l'application et Supabase.** Le
  Worker n'a pas de champ `main` : aucun code ne tourne chez Cloudflare.
  Ajouter un script serait une nouvelle décision, avec son propre ADR.
- **La configuration du client est écrite au moment du build.** Rien ne se
  lit à l'exécution, puisqu'il n'y a pas d'exécution.

Ce que Pages faisait de lui-même et qu'il faut maintenant écrire :

- **L'application est une SPA.** Recharger `/ponte` doit rendre
  `index.html`. Sous Workers, c'est `not_found_handling:
  "single-page-application"`.
- **Le site a une page 404.** Pages trouvait `404.html` tout seul. Sous
  Workers, c'est `not_found_handling: "404-page"`.
- **Le site finit ses adresses par une barre oblique** (`trailingSlash:
  true`). `html_handling: "auto-trailing-slash"` est le comportement par
  défaut ; il est écrit dans la configuration pour qu'il ne change pas en
  silence.

`_headers` et `_redirects` restent où ils sont et se lisent comme sous
Pages. Vérifié avec `wrangler dev` sur le site construit : `/ressources`
renvoie une 301 vers `/centre-aide/`, `X-Frame-Options: DENY` est servi,
une adresse inconnue rend `404.html`.

**Aucune adresse publique hors du domaine de production.** Les deux
Workers ont `workers_dev: false` et `preview_urls: false` : ni
`*.workers.dev`, ni adresse de prévisualisation par version ou par pull
request. Une adresse de test ouverte à tous exposerait une version que
personne n'a choisi de publier, avec le même backend Supabase que la
production. Les jobs de prévisualisation de la CI sont retirés ; une pull
request se relit en local, avec `wrangler dev` sur l'artefact construit.

**La version de wrangler est épinglée** dans les deux workflows
(`wranglerVersion`). Même raison que pour Flutter dans l'ADR-013 : un
outil qui change de version sans commit change ce qui est publié sans que
rien ne le dise.

**Les domaines ne sont pas déclarés dans `wrangler.jsonc`.** Les déclarer
obligerait le jeton de la CI à modifier la zone. Le jeton garde une seule
permission, « Workers Scripts : Edit », et aucune permission DNS. Le
domaine se rattache une fois, dans le tableau de bord.

## Conséquences

**La bascule se fait sans coupure, dans cet ordre.**

1. Les secrets `CLOUDFLARE_API_TOKEN` et `CLOUDFLARE_ACCOUNT_ID` pointent
   vers le nouveau compte.
2. La fusion de cette décision publie les deux Workers. Les anciens
   projets Pages servent toujours la production.
3. On vérifie les deux surfaces : connexion, saisie, paiement. (Faite le
   11 décembre 2026 sur `workers.dev`, fermé juste après : voir plus haut.)
4. On rattache `wousson.com` et `app.wousson.com` aux Workers dans le
   nouveau compte.
5. On change les serveurs de noms chez OVH. La production passe alors sur
   les Workers.
6. Une fois les deux surfaces vérifiées sur leurs vrais domaines, on
   supprime les anciens projets Pages.

Entre les étapes 2 et 5, une fusion sur `main` publie sur les Workers et
plus sur Pages. La production reste figée sur la dernière version Pages
pendant ce temps : il faut donc enchaîner les étapes sans attendre.

**Le cache des points d'entrée Flutter devient réglable.** L'horodatage
des adresses (`app.yml`, « Horodater les points d entree ») reste en
place : il ne coûte rien et protège quel que soit l'hébergeur. Si la sonde
`X-Wousson-Cache` apparaît en production, les règles de `_headers`
s'appliquent aussi.

**`.wrangler/` est ignoré par git.** `wrangler dev` y écrit son état local.

## Ce qui ferait revenir sur cette décision

**Une surface a besoin d'un runtime.** C'est le cas que l'ADR-013 prévoyait
déjà : le Worker est en place, il suffirait d'y ajouter un script. Ce serait
une nouvelle décision, parce qu'elle mettrait du code entre le client et
Supabase.

**Workers cesse de lire `_headers` ou `_redirects`.** Les redirections du
site protègent des liens déjà installés dans l'application. Le pentest
(`security/pentest/suites/web.test.ts`) vérifie les en-têtes ; une
régression s'y verrait.
