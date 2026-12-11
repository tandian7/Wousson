# ADR-013 — Deux surfaces statiques sur Cloudflare, un seul backend

**Statut** : acceptée. L'hébergement sur Pages est remplacé par l'[ADR-057](ADR-057-workers-a-fichiers-statiques.md) ; le reste tient.
**Date** : 2026-09-03
**Remplace** : rien
**Liée à** : [ADR-001](ADR-001-monorepo.md), [ADR-008](ADR-008-supabase-source-unique.md)

## Contexte

Le produit part en production. Trois choses doivent être servies : le site
public, l'application, et le backend. Le backend est déjà tranché —
l'application ne parle qu'à Supabase ([ADR-008](ADR-008-supabase-source-unique.md)).
Restent les deux surfaces web, et la question de qui les construit.

Deux faits contraignent la réponse :

1. **Aucune des deux surfaces n'a de logique serveur.** Le site public est
   un export statique — `output: 'export'` dans `next.config.ts`, 45 pages
   pré-rendues, y compris les routes dynamiques et le plan du site.
   L'application Flutter Web est un bundle que le navigateur exécute. Ni
   l'une ni l'autre n'a besoin d'un runtime.
2. **Flutter n'existe pas dans l'image de build de Cloudflare Pages.**
   L'intégration Git de Pages sait lancer `npm run build` ; elle ne sait pas
   compiler du Dart. On l'y installe couramment par un `git clone` en
   commande de build : c'est lent, mais cela marche.

Le monorepo, lui, ne contraint rien : les *build watch paths* de Pages
savent ne reconstruire que la surface touchée.

## Décision

**Deux projets Cloudflare Pages, alimentés par GitHub Actions, jamais par
l'intégration Git de Pages.**

| Domaine | Projet Pages | Source | Artefact |
| --- | --- | --- | --- |
| `wousson.com` | `wousson-site` | `apps/web` | `out/` |
| `app.wousson.com` | `wousson-app` | `apps/app` | `build/web` |

La CI construit, vérifie, puis pousse l'artefact avec `wrangler pages
deploy`. Cloudflare ne voit jamais le dépôt : il reçoit un dossier déjà
compilé.

**La raison décisive, et elle est seule :** rien ne se déploie sans avoir
été vérifié. Le job de publication dépend du job de vérification ; un build
dont l'analyse ou les tests échouent n'a pas de job de déploiement à
exécuter. C'est la priorité 1 de `CLAUDE.md` — l'exactitude des données —
appliquée à la livraison. Pages compile et publie ; il ne lance ni
`flutter analyze`, ni `flutter test`, ni l'export de la matrice de
permissions que la suite SQL compare aux policies.

Deux raisons secondaires :

- **Flutter n'est pas dans l'image de build de Pages.** Un
  `git clone flutter && flutter build web` en commande de build fonctionne
  — c'est une pratique courante — mais il faut alors épingler un tag, pas
  la branche `stable` : sinon la production change de compilateur le jour
  où Flutter publie, sans qu'aucun commit ne le dise, et l'artefact livré
  est compilé par une chaîne d'outils avec laquelle aucun test n'a tourné.
- **Un seul mécanisme.** Deux systèmes de publication, ce sont deux
  endroits où chercher quand un déploiement échoue, deux façons de poser
  une variable, deux journaux.

**Un argument a été écarté après vérification.** La première rédaction
avançait que l'intégration Git de Pages ne savait pas filtrer par chemin
dans un monorepo. C'est faux : les *build watch paths* existent et
couvrent ce cas. La seule réserve est que Pages ignore le filtrage quand
un push porte plus de 3 000 fichiers ou plus de 20 commits. Ce n'est pas
ce qui fonde la décision.

**La configuration du client est écrite au moment du build**, jamais lue à
l'exécution. Un export statique n'a pas de serveur pour injecter une
variable : `SUPABASE_URL` et la clé publiable entrent par
`--dart-define-from-file`, depuis les secrets GitHub. C'est la raison pour
laquelle `no_server_secrets_test.dart` tourne avec la configuration exacte
du build livré, et pas avec une configuration vide.

**Cloudflare ne s'interpose pas entre l'application et Supabase.** Pas de
Worker, pas de proxy, pas de règle de réécriture vers l'API. Le navigateur
appelle Supabase directement, et RLS reste la seule frontière. Un proxy
Cloudflare devant l'API serait une couche de sécurité apparente qui ne
déciderait rien — exactement ce que `CLAUDE.md` interdit.

## Conséquences

**Les redirections d'authentification deviennent une liste fermée.**
`app.wousson.com` doit figurer dans les URL de redirection autorisées du
projet Supabase, sans quoi les liens d'invitation et de réinitialisation
sont refusés et la personne reste dehors. C'est une valeur de tableau de
bord, invisible depuis le dépôt : elle est consignée dans
[docs/deploiement.md](../deploiement.md).

**Les prévisualisations par pull request sont rendues explicitement.**
C'était le seul avantage réel de l'intégration Git de Pages. `wrangler
pages deploy --branch=pr-<n>` les produit depuis la CI, et l'adresse est
postée en commentaire sur la pull request. Le jeton peut manquer — sur une
PR issue d'un fork, les secrets ne sont pas exposés : la prévisualisation
se saute alors, là où le déploiement de production échoue bruyamment. Une
prévisualisation est un confort, pas une garantie.

**Deux jetons Cloudflare vivent dans les secrets GitHub** :
`CLOUDFLARE_API_TOKEN` et `CLOUDFLARE_ACCOUNT_ID`. Le jeton porte la seule
permission « Cloudflare Pages : Edit ». Il ne touche ni au DNS, ni aux
autres zones.

**Le poids du bundle devient un sujet produit.** Le build Web fait 38 Mo sur
disque, dont le navigateur ne télécharge qu'une part — CanvasKit pèse 6,8 Mo
à lui seul. Sur les réseaux visés, c'est lourd. Le CDN Cloudflare met en
cache, mais la première visite reste la première visite. À mesurer sur le
terrain avant d'en faire un chantier.

**Le SMTP quitte une adresse personnelle.** Les courriels d'authentification
partent de `noreply@wousson.com`, ce qui exige que le domaine soit
authentifié chez Brevo (SPF, DKIM, DMARC dans la zone Cloudflare). Tant que
ce n'est pas fait, le relais refuse les messages : invitations et
réinitialisations échouent.

## Ce qui ferait revenir sur cette décision

**Le site public cesse d'être statique.** Une page qui doit lire la base à
la requête — un tarif calculé, un espace client — casse `output: 'export'`.
Il faudrait alors un runtime, et Cloudflare Workers deviendrait le candidat
naturel.

**L'offline revient.** Un service worker qui sert un modèle de lecture local
change ce qui est mis en cache et par qui. La décision serait à reprendre
avec celle de l'ADR-008.

**Une région supplémentaire.** Rien ici ne dépend d'une géographie ; c'est
Supabase qui porte la latence. Un second projet Supabase changerait la
question, pas cette décision.
