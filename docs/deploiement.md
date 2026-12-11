# Déploiement

Ce que le dépôt ne peut pas contenir : les valeurs de tableau de bord, les
enregistrements DNS et les jetons. L'architecture qui les justifie est dans
[ADR-013](architecture/ADR-013-deploiement-cloudflare.md).

```
OVHcloud  wousson.com
    │
    ▼
Cloudflare   DNS · CDN · SSL · protection
    ├── wousson.com      → Pages « wousson-site »  (apps/web, export statique)
    └── app.wousson.com  → Pages « wousson-app »   (apps/app, Flutter Web)
                                   │
                                   ▼
                              Supabase   Auth · PostgreSQL · Storage
                                   │
                                   ▼
                              Brevo SMTP → noreply@wousson.com
```

L'ordre ci-dessous n'est pas indicatif. Chaque étape suppose la précédente :
déployer avant d'avoir migré les clés livrerait une application signée avec
une clé qu'on s'apprête à révoquer.

---

## 1. Migrer les clés d'API Supabase

**Pourquoi d'abord.** La clé `service_role` a été exposée pendant le
développement : elle est compromise. Supabase **ne permet plus de faire
tourner les clés héritées** — l'ancienne procédure du README n'existe plus.
Régénérer le secret JWT invaliderait du même coup la clé `anon`, donc
l'application. La seule révocation propre passe par les nouvelles clés, qui
se remplacent indépendamment. Les clés `anon` et `service_role` disparaissent
de toute façon **fin 2026**.

Le code accepte déjà les deux formes : la nouvelle l'emporte dès qu'elle est
posée, l'ancienne sert de repli. La bascule ne demande donc aucun
redéploiement synchronisé.

1. Tableau de bord → **Settings → API Keys → Publishable and secret API keys**
   → créer les deux clés.
2. Poser `SUPABASE_PUBLISHABLE_KEY` (`sb_publishable_…`) dans les secrets
   GitHub, et dans `apps/app/.env` pour les builds locaux.
3. Les Edge Functions n'ont **rien** à recevoir : la plateforme injecte
   `SUPABASE_PUBLISHABLE_KEYS` et `SUPABASE_SECRET_KEYS`, et
   `invite-user/index.ts` les lit déjà (`keyFrom()`).
4. Déployer, vérifier que l'application se connecte et qu'une invitation
   part.
5. Alors seulement : **désactiver les clés héritées** dans le même écran.
   C'est cette action qui révoque la `service_role` compromise — pas la
   création des nouvelles.

La désactivation est réversible ; la suppression ne l'est pas. Désactiver,
observer quelques jours, supprimer ensuite.

## 2. Authentifier wousson.com chez Brevo

Sans cette étape, `noreply@wousson.com` est refusé par le relais et **toute
invitation, toute réinitialisation de mot de passe échoue**. Le SMTP de
Supabase par défaut plafonne à environ deux courriels par heure : ce n'est
pas une option de repli tenable.

Brevo → **Senders, Domains & Dedicated IPs → Domains → Authenticate**.
Brevo affiche des enregistrements **propres à votre compte** — le sélecteur
DKIM et la clé sont uniques. Les recopier dans Cloudflare → **DNS → Records**,
avec le proxy **désactivé** (nuage gris) : un enregistrement TXT ne se proxie
pas.

| Type | Nom | Contenu |
| --- | --- | --- |
| TXT | `@` | SPF — **à fusionner**, voir ci-dessous |
| TXT | sélecteur DKIM fourni par Brevo | clé fournie par Brevo |
| TXT | `_dmarc` | `v=DMARC1; p=none; rua=mailto:vous@wousson.com` |
| TXT | code de vérification Brevo | valeur fournie par Brevo |

### Le SPF se fusionne, il ne s'ajoute pas

**La zone porte déjà un SPF**, parce que le courrier du domaine est chez
OVH :

```
v=spf1 include:mx.ovh.com -all
```

Ajouter un second enregistrement SPF n'autorise pas Brevo : cela **invalide
les deux**. Un domaine ne peut en porter qu'un. Il faut donc modifier
l'existant :

```
v=spf1 include:mx.ovh.com include:spf.brevo.com -all
```

L'ordre est indifférent, `-all` reste en dernier. Deux `include` consomment
deux des dix résolutions DNS qu'autorise SPF : il reste de la marge.

**Ne touchez pas aux enregistrements MX.** Ils pointent vers
`mx1/2/3.mail.ovh.net` et portent le courrier entrant du domaine. Les
supprimer en croyant faire de la place couperait la réception.

### État constaté le 4 septembre 2026 : à moitié fait

La zone porte le code de vérification Brevo et un DMARC en `p=none`. Les
deux enregistrements qui font la différence manquent :

| Enregistrement | Attendu | Constaté |
| --- | --- | --- |
| SPF `@` | `v=spf1 include:mx.ovh.com include:spf.brevo.com -all` | `v=spf1 include:mx.ovh.com -all` |
| DKIM Brevo | la clé sur le sélecteur fourni | aucun enregistrement |

Le relais accepte quand même les messages : un courriel d'invitation est
bien parti le 4 septembre. Mais sans SPF ni DKIM alignés, ils arrivent
souvent dans les indésirables, et un destinataire qui ne les y cherche pas
conclut qu'ils ne sont jamais partis.

`noreply@wousson.com` n'a pas besoin d'exister comme boîte aux lettres :
c'est une adresse d'émission. Les réponses éventuelles retomberont chez
OVH, ce qui est le comportement voulu.

## 2 bis. Le navigateur doit exécuter le code publié

**Une correction publiée n'est pas une correction livrée.** Le 5 septembre
2026, un correctif vérifié octet par octet sur le CDN restait invisible côté
client. Le diagnostic a coûté une soirée, parce que tout le reste semblait
juste — jeton, redirection, RLS, routage — sauf le code réellement exécuté.

Deux caches se cumulaient :

* le **service worker** de Flutter, installé par la stratégie PWA par défaut,
  qui sert son `main.dart.js` en cache tant qu'il ne s'est pas mis à jour ;
* le **CDN**, qui servait `main.dart.js` avec `max-age=14400` — quatre heures
  pendant lesquelles un navigateur déjà venu n'a rien à demander à personne.

Trois réglages ferment les deux, et ils vivent dans le dépôt :

| Où | Quoi |
| --- | --- |
| `.github/workflows/app.yml` | `flutter build web --pwa-strategy=none`, puis la remise en place de `web/flutter_service_worker.js` |
| `.github/workflows/app.yml` | l'étape « Horodater les points d'entrée » |
| `apps/app/web/_headers` | des règles `no-cache` — **sans effet sur Pages**, voir plus bas |

`--pwa-strategy=none` écrase `flutter_service_worker.js` par un fichier
**vide**, et un fichier vide ne suffit pas : il cesse bien d'intercepter, mais
il laisse la registration et les caches en place, et il ne recharge pas
l'onglet ouvert. Celui du dépôt vide les caches, se désenregistre et renvoie
les onglets à leur propre adresse. La CI échoue si ce fichier arrive vide dans
le build.

**`_headers` ne coupe pas le cache du CDN, et c'est vérifié.** Le fichier est
bien consommé par Pages — `/_headers` ne se télécharge pas, la bascule SPA
répond à sa place — mais `main.dart.js` continue de sortir en
`max-age=14400` : Pages garde la main sur le `Cache-Control` de ses assets.
Le fichier reste en place pour documenter la limite et porter une sonde
(`X-Wousson-Cache`), qui dira le jour où ce comportement change.

**Ce qui coupe réellement le cache, c'est l'adresse.** `index.html` est le seul
fichier revalidé à chaque chargement. La CI y remplace `__BUILD_STAMP__` par
l'empreinte du commit, et fait pointer le bootstrap vers `main.dart.js?v=<sha>` :
une publication change donc ces deux adresses, et le navigateur va chercher le
nouveau code au chargement suivant plutôt que quatre heures plus tard. La CI
échoue si l'un des deux remplacements n'a pas eu lieu.

L'application ne sait rien faire hors ligne (ADR-008) : ce worker n'apportait
qu'un démarrage plus rapide, payé du risque de livrer du code périmé sans que
rien ne le dise.

**En cas de doute sur ce qui est réellement en ligne**, chercher dans le bundle
servi un texte que seul le nouveau code contient :

```bash
curl -s https://app.wousson.com/main.dart.js | grep -c "Creer votre compte"
```

`0` signifie que le CDN sert encore l'ancien build. `1` avec un écran qui se
comporte comme avant signifie que c'est le navigateur qui garde le sien : un
rechargement forcé le prouve en dix secondes.

## 2 ter. Les deux surfaces refusent l'encadrement

Un audit (M-1) a relevé qu'un site piégé pouvait superposer l'application
d'un leurre et faire déclencher un geste destructeur — « Retirer de
l'organisation » — à un responsable connecté. Quatre en-têtes ferment cela,
sur chaque surface :

| Surface | Fichier |
| --- | --- |
| `wousson.com` | `apps/web/public/_headers`, copié dans `out/` par `next build` |
| `app.wousson.com` | `apps/app/web/_headers`, copié dans `build/web` par `flutter build web` |

**Aucune des deux surfaces ne peut les émettre autrement.** Un export
statique Next n'a pas de `headers()`, et Flutter Web encore moins. `_headers`
est le seul endroit où les poser.

**Ils prennent effet, contrairement au `Cache-Control` ci-dessus.** Pages ne
se réserve que le cache de ses propres assets ; il sert les autres en-têtes
tels quels. À vérifier après chaque publication :

```bash
curl -sI https://wousson.com/     | grep -iE 'x-frame-options|frame-ancestors'
curl -sI https://app.wousson.com/ | grep -iE 'x-frame-options|frame-ancestors'
```

Une réponse vide sur l'une des deux adresses rouvre M-1.

**La CSP s'arrête à `frame-ancestors`.** Une politique complète demanderait
`wasm-unsafe-eval` pour le moteur Flutter et une revue de chaque ressource ;
la poser à moitié casserait l'application sans rien protéger de plus.

## 3. Réglages du tableau de bord Supabase

`supabase/config.toml` **ne pilote que le poste de développement**. Ces trois
valeurs doivent être posées à la main sur le projet hébergé, sinon seule la
base locale est protégée :

| Écran | Réglage | Valeur |
| --- | --- | --- |
| Authentication → URL Configuration | Site URL | `https://app.wousson.com` |
| Authentication → URL Configuration | Redirect URLs | `https://app.wousson.com/**`, `https://wousson.com/**` |
| Authentication → Sign In / Providers → Email | Minimum password length | `8` |
| Authentication → Sign In / Providers → Email | Secure email change | **désactivé** (voir plus bas : le produit tient dans les deux cas) |
| Authentication → SMTP Settings | hôte, port, utilisateur, clé Brevo | expéditeur `noreply@wousson.com`, nom `Wousson` |
| Authentication → Emails → Reset Password | corps du message | doit porter `{{ .TokenHash }}`, voir ci-dessous |
| Authentication → Emails → Change Email Address | corps du message | doit porter `{{ .TokenHash }}`, voir ci-dessous |
| Authentication → Emails → Confirm signup | corps du message | doit porter `{{ .TokenHash }}`, voir ci-dessous (ADR-023) |
| Authentication → Emails → Invite user | corps du message | doit porter `{{ .ConfirmationURL }}`, voir ci-dessous |
| Authentication → Emails → Magic Link | corps du message | doit porter `{{ .ConfirmationURL }}`, voir ci-dessous |

**Les redirections sont une liste fermée.** Une URL absente fait refuser le
lien par Supabase, et la personne reste dehors sans comprendre pourquoi.

**La Site URL construit le lien de réinitialisation à elle seule.**
L'application ne demande plus de redirection : le modèle de courriel écrit
l'adresse à partir de `{{ .SiteURL }}` et de `{{ .TokenHash }}`. Une Site URL
qui ne serait pas `https://app.wousson.com` produirait donc un lien menant
ailleurs, et personne ne pourrait choisir son mot de passe.

### Le modèle « Invite user » doit porter `{{ .ConfirmationURL }}`

C'est **l'inverse** de la règle du modèle précédent, et la différence est
entière : un invité n'a pas encore de compte, donc la session que ce lien
ouvre est le but, pas un accident. Quelqu'un qui a oublié son mot de passe,
lui, en a déjà un.

```html
<a href="{{ .ConfirmationURL }}">Accepter l'invitation</a>
```

**Cette adresse est la seule qui transporte la redirection.**
`invite-user` demande à GoTrue d'atterrir sur
`https://app.wousson.com/accept-invitation?token=...`, et GoTrue ne place
cette destination que dans `{{ .ConfirmationURL }}`. Un modèle qui
construirait son lien à la main — par exemple
`{{ .SiteURL }}/auth/v1/verify?token={{ .TokenHash }}&type=invite` — vérifie
le jeton, **ouvre bien la session**, puis dépose l'invité sur la Site URL
faute de redirection. Il y lit « Aucun accès », son invitation jamais
acceptée, et rien ne dit pourquoi.

Le symptôme est reconnaissable : le compte passe confirmé en base, une
session existe, et `organization_members` reste vide.

### Le modèle « Magic Link » sert aux réinvitations

`inviteUserByEmail` **crée** le compte : elle refuse donc de servir deux
fois la même adresse, avec « User already registered ». Réinviter quelqu'un
qui a reçu un lien sans jamais s'en servir passe donc par un lien de
connexion, envoyé au même point d'arrivée — `invite-user` s'en charge seule,
et l'invitation en base est déjà là. Ce modèle doit donc porter, lui aussi :

```html
<a href="{{ .ConfirmationURL }}">Se connecter</a>
```

Le modèle par défaut le contient. Le vider ou le remplacer par une adresse
écrite à la main casserait la réinvitation exactement comme pour
« Invite user ».

### Quand un envoi échoue, la réponse dit où regarder

`invite-user` classe le refus de GoTrue plutôt que de tout appeler
« courriel non parti ». Le message brut reste au journal de la fonction ;
c'est la **catégorie** qui remonte à l'écran :

| Code rendu | Ce qu'il faut ouvrir |
| --- | --- |
| `email_rate_limited` | rien : le quota se vide tout seul, réessayer plus tard |
| `email_provider_refused` | Authentication → SMTP Settings, et le modèle « Invite user » |
| `email_key_rejected` | Settings → API Keys : la clé serveur de la fonction |
| `email_link_refused` | Authentication → URL Configuration → Redirect URLs |
| `email_not_sent` | cause inconnue : lire le journal de la fonction |

Aucun de ces codes ne dit si l'adresse a déjà un compte : la réponse d'un
envoi réussi est la même qu'il s'agisse d'une invitation ou d'un lien de
connexion. C'est ce que l'audit API-1 demande.

### Le modèle « Reset Password » ne doit pas porter de lien de connexion

Par défaut, ce modèle contient `{{ .ConfirmationURL }}`. Cette adresse fait
**ouvrir une session** au porteur du courriel : il entre dans l'application
avec tous les droits de son rôle sans avoir prouvé qu'il connaît un mot de
passe. C'est le comportement que l'[ADR-014](architecture/ADR-014-reinitialisation-sans-session.md)
supprime.

Le corps doit mener à la page de choix en portant le jeton, sans le faire
vérifier par le navigateur :

```html
<a href="{{ .SiteURL }}/reset-password?token_hash={{ .TokenHash }}&type=recovery">
  Choisir un nouveau mot de passe
</a>
```

Tant que ce modèle porte `{{ .ConfirmationURL }}`, le dépôt ne peut rien y
faire : l'application retombe alors sur son ancien chemin, celui qui
s'appuie sur la session ouverte par le lien.

### Le modèle « Change Email Address » non plus

**Même règle, et elle a coûté un bogue en production.** Le 6 septembre 2026,
un utilisateur cliquait sur son lien de confirmation, l'application lui
ouvrait une session, et son adresse de connexion ne changeait pas. L'état en
base disait pourquoi :

```
email                       lansana6c@gmail.com
email_change                etudiantguineen98@gmail.com
email_change_confirm_status 1
email_change_token_current  'pkce_...'
```

Le corps doit mener à la page de confirmation en portant le jeton, sans le
faire vérifier par le navigateur :

```html
<a href="{{ .SiteURL }}/confirm-email?token_hash={{ .TokenHash }}&type=email_change">
  Confirmer le changement d'adresse
</a>
```

`supabase/templates/email_change.html` porte le même corps pour le poste de
développement : c'est ce fichier qu'on copie ici.

**`{{ .TokenHash }}` vaut le jeton du destinataire du message**, pas celui du
compte. Le même corps sert donc les deux courriels quand « Secure email
change » est actif, et les deux liens mènent à la même page.

### Le modèle « Confirm signup » non plus (ADR-023)

L'inscription en libre-service fait envoyer ce courriel par `request-signup`.
Son lien ne doit pas ouvrir de session : il mène à la page qui transmet le
jeton à `confirm-signup`.

```html
<a href="{{ .SiteURL }}/confirm-signup?token_hash={{ .TokenHash }}&type=signup">
  Confirmer mon adresse
</a>
```

`supabase/templates/confirm_signup.html` porte le même corps.

### « Secure email change » : le vérifier, pas seulement le demander

Le réglage était demandé dans ce fichier depuis toujours et n'avait jamais
été posé. Rien dans le dépôt ne pouvait le voir. Depuis
l'[ADR-017](architecture/ADR-017-changement-d-adresse-sans-session.md), le
produit fonctionne dans les deux cas — activé, l'écran annonce le second
lien au lieu de se taire — mais une confirmation vaut mieux que deux.

Ce qu'on lit en base pour savoir dans quel cas on est :

```sql
select email, email_change, email_change_confirm_status
from auth.users
where email_change <> '';
```

`email_change_confirm_status = 1` sur une ligne en attente : le réglage est
actif, et il en faut deux.

`enable_signup = false` : l'inscription libre est fermée. Les organisations
s'ouvrent depuis la console plateforme, par un compte `platform_admin`.

## 4. DNS et Cloudflare

1. **OVHcloud** : remplacer les serveurs de noms de `wousson.com` par ceux
   que Cloudflare indique à l'ajout du domaine. La propagation prend de
   quelques minutes à 24 h.
2. **Cloudflare → SSL/TLS** : mode **Full (strict)**.
3. Les deux Workers `wousson-site` et `wousson-app` naissent au premier
   `wrangler deploy` de la CI (ADR-057). Rien à créer à la main, et rien à
   connecter à GitHub : la CI pousse les fichiers elle-même.
4. Dans chaque Worker : **Settings** → **Domains & Routes** → **Add** →
   **Custom domain** (`wousson.com` pour `wousson-site`, `app.wousson.com`
   pour `wousson-app`). Cloudflare pose l'enregistrement lui-même puisque la
   zone est chez lui. Un CNAME ou un A déjà présent sur ce nom bloque
   l'ajout : le supprimer d'abord, **jamais les MX**.

### L'apex porte déjà des enregistrements

`wousson.com` répond aujourd'hui sur des A et AAAA proxifiés qui mènent à la
page de parking OVH. **Ils entrent en conflit avec le domaine
personnalisé** : Cloudflare proposera de les remplacer, ou refusera tant
qu'ils sont là. Les supprimer est la bonne réponse — la page « Site en
construction » n'a plus de raison d'être.

`app.wousson.com` n'existe pas encore en DNS : rien à nettoyer de ce côté.

Là encore, **les MX ne se touchent pas**. Supprimer « tous les anciens
enregistrements » emporterait le courrier du domaine avec la page de
parking.

## 5. Secrets et variables GitHub

**Settings → Secrets and variables → Actions.**

| Secret | Sert à |
| --- | --- |
| `CLOUDFLARE_API_TOKEN` | publier les deux Workers (ADR-057). Permission de compte **Workers Scripts : Edit**, rien d'autre |
| `CLOUDFLARE_ACCOUNT_ID` | identifier le compte |
| `SUPABASE_URL` | build client et suites de tests |
| `SUPABASE_PUBLISHABLE_KEY` | clé embarquée dans le build livré |
| `SUPABASE_ANON_KEY` | repli, à retirer une fois les clés héritées désactivées |
| `SUPABASE_DB_PASSWORD` | suites d'isolation, audit de sécurité, mutations |
| `PLATFORM_ADMIN_EMAIL`, `PLATFORM_ADMIN_PASSWORD` | tests de bout en bout |
| `WOUSSON_DEMO_PASSWORD` | tests de bout en bout. Absent, le job « Bout en bout » échoue en disant qu'il n'a rien exécuté ; l'audit et les mutations tournent quand même |

### Les deux variables non secrètes sont facultatives

`SITE_URL` et `APP_URL` nomment les deux surfaces : `https://wousson.com` et
`https://app.wousson.com`. **Aucune des deux n'a besoin d'être posée.**
Chaque endroit qui les lit porte un repli sur l'adresse de production :

```yaml
APP_URL: ${{ vars.APP_URL || 'https://app.wousson.com' }}
```

Absentes, elles donnent donc exactement le bon résultat.

**Une variable présente mais fausse est pire qu'absente.** Elle remplace
silencieusement un défaut correct, dans le build Flutter et dans les trois
étapes du site à la fois. C'est ce qui est arrivé au secret Supabase du même
nom le 4 septembre 2026, avec deux pannes muettes à la clé : voir
« `APP_URL` ne décide plus rien à lui seul », plus bas.

Ne les poser que pour un déploiement qui ne serait pas celui-ci.

Le jeton Cloudflare ne doit **pas** porter de permission DNS. Publier une
page et modifier une zone sont deux pouvoirs différents ; les réunir dans un
jeton de CI donne à un commit le droit de détourner le domaine.

## 6. Déployer les Edge Functions

Elles ne partent **pas** avec la CI : ADR-013 ne lui confie que les deux
surfaces statiques. Chaque fonction se déploie délibérément.

```bash
supabase functions deploy request-password-reset
supabase functions deploy reset-password
supabase functions deploy request-email-change
supabase functions deploy confirm-email-change
supabase functions deploy invite-user
supabase functions deploy request-signup
supabase functions deploy confirm-signup
supabase functions deploy request-organization-deletion
supabase functions deploy delete-account
```

`request-organization-deletion` vérifie le mot de passe du responsable
avant de poser la demande de suppression (ADR-026) ; `delete-account`
ferme le compte de celui qui l’appelle (ADR-039). Sans elles, les deux
réglages répondent par une erreur ; rien n’est posé ni effacé. Elles se
déploient **après** les migrations `la_suppression_se_demande` et
`un_membre_ferme_son_compte`.

**Elles vont par paires.** `request-password-reset` demande le courriel,
`reset-password` change le mot de passe ; `request-email-change` demande le
courriel, `confirm-email-change` bascule l'adresse ; `request-signup` crée le
compte et demande la confirmation, `confirm-signup` la vérifie. Déployer la seconde
d'une paire sans la première laisse l'application demander le courriel par
son SDK, qui est en flux PKCE : le jeton reçu porte alors le préfixe
`pkce_` et aucun serveur ne peut le vérifier, faute de `code_verifier`. Le
lien mène à l'écran, l'écran envoie le jeton, et le jeton est refusé.

`verify_jwt = false` est déclaré dans `supabase/config.toml` : la CLI le lit
de là, il n'y a pas de drapeau à ne pas oublier sur la ligne de commande. Ce
sont les deux seules fonctions du projet ouvertes sans jeton, et
l'[ADR-014](architecture/ADR-014-reinitialisation-sans-session.md) dit à
quelles conditions.

### `APP_URL` ne décide plus rien à lui seul

Le secret valait `http://localhost:8080` le 4 septembre 2026, et il a cassé
**deux** choses d'un coup, chacune sans le moindre message d'erreur.

**Le CORS.** Les trois fonctions composaient leur liste d'origines à partir
de ce seul secret. Aucune ne répondait d'`Access-Control-Allow-Origin` à
`https://app.wousson.com` : le navigateur bloquait toutes les réponses.

**Le lien d'invitation.** `invite-user` en composait l'adresse
d'atterrissage. GoTrue n'honore qu'une redirection figurant dans sa liste :
`http://localhost:8080/accept-invitation` n'y étant pas, il déposait
l'invité sur la Site URL, c'est-à-dire l'accueil. Celui-ci y lisait
« Aucun accès », son invitation jamais acceptée.

Les deux vivent maintenant dans `supabase/functions/_shared/origins.ts`,
versionnées. Une adresse qu'on lit dans une barre de navigateur n'est pas un
secret, et un lien de courriel ne peut pas pointer sur `localhost` : son
destinataire l'ouvre sur son téléphone, où rien n'écoute. Une adresse locale
n'est retenue que si le backend est local lui aussi.

Le secret reste accepté comme surcharge délibérée. Le poser correctement
reste propre, mais plus rien ne casse s'il dérive :

```bash
supabase secrets list          # affiche les noms, jamais les valeurs
supabase secrets set APP_URL=https://app.wousson.com
```

**Le mieux est qu'il n'existe pas.** Le 5 septembre 2026, il valait encore
`https://wousson-app.netlify.app`, posé le 31 août — avant Cloudflare.
Chaque invitation de responsable portait donc un lien vers un hébergeur
abandonné, qui répondait 404 ; et cette adresse n'étant pas dans la liste de
redirections, GoTrue déposait de toute façon l'invité sur la Site URL. Rien
dans le dépôt ne pouvait le dire : l'ancien domaine n'y figurait nulle part.

```bash
supabase secrets unset APP_URL   # `origins.ts` porte l'adresse, versionnée
```

Une adresse qui change d'hébergeur change dans un fichier relu à chaque
revue, pas dans une valeur de tableau de bord que personne ne rouvre. Le
test `apps/app/test/core/config/production_urls_test.dart` refuse désormais
tout ancien hébergeur dans `lib/` et dans `supabase/functions/`.

**Vérifier que le retrait a pris.** La liste d'origines CORS est construite
à partir du même secret : si l'ancien domaine n'y est plus, `APP_ORIGIN` non
plus.

```bash
curl -s -o /dev/null -D - -X OPTIONS "$SUPABASE_URL/functions/v1/invite-user" \
  -H "Origin: https://wousson-app.netlify.app" \
  -H "Access-Control-Request-Method: POST" | grep -i '^access-control-allow-origin'
```

Aucune ligne : l'origine est refusée, le worker a bien relu son
environnement.

### Vérifier qu'une redirection est bien honorée

GoTrue **retombe en silence** sur la Site URL quand l'adresse demandée n'est
pas dans sa liste. Un jeton invalide suffit à le lire, sans rien envoyer :

```bash
curl -s -o /dev/null -D -   "$SUPABASE_URL/auth/v1/verify?token=invalide&type=invite&redirect_to=https://app.wousson.com/accept-invitation"   -H "apikey: $SUPABASE_ANON_KEY" | grep -i '^location:'
```

Si l'en-tête `Location` reprend l'adresse demandée, elle est autorisée. S'il
renvoie la racine, elle ne l'est pas.

## 6 bis. Stripe (ADR-038)

### Essayer en local, avec les clés de test

Jamais de clé de test sur le projet de production : il n'y en a qu'un.

```bash
supabase start                                  # Docker
supabase functions serve --env-file supabase/functions/.env
stripe listen --forward-to http://127.0.0.1:54321/functions/v1/stripe-webhook   --events checkout.session.completed,checkout.session.expired,invoice.paid,invoice.payment_failed,customer.subscription.created,customer.subscription.updated,customer.subscription.deleted,charge.refunded
```

`stripe listen` affiche un `whsec_…` : c'est `STRIPE_WEBHOOK_SECRET`. La
clé `sk_test_…` vient du tableau de bord, en mode test.

Les **horloges de test** (Billing, puis Test clocks) avancent le temps
d'un abonnement : renouvellement, échec avec la carte `4000 0000 0000 0341`,
relances, résiliation.

### Le produit et son prix

Une fois en mode test, une fois en mode live. La clé de recherche relie le
prix au tarif de `plan_prices` ; le montant doit être identique, sinon
la page de paiement est refusée.

```bash
stripe products create -d name=Wousson -d tax_code=txcd_10103001
stripe prices create -d product=prod_… -d currency=eur -d unit_amount=2200   -d "recurring[interval]=month" -d lookup_key=standard_month_eur -d tax_behavior=exclusive
```

Un seul prix, en euros : Stripe ne débite pas d'autre devise (ADR-038).

### Le tableau de bord

* **Paramètres, Entreprise** : raison sociale, SIREN, adresse, numéro de
  TVA. Ce sont des mentions obligatoires des factures.
* **Stripe Tax** : adresse d'origine, inscription TVA France. Sans elles,
  `automatic_tax` refuse la session ; `STRIPE_AUTOMATIC_TAX=false` la
  coupe le temps d'un essai local.
* **Billing, portail client** : moyen de paiement, historique des
  factures, résiliation **en fin de période**, changement de formule.
* **Billing, paiements échoués** : relances intelligentes, courriels au
  client, et **résilier l'abonnement** quand toutes ont échoué.
* **Webhooks** : point `https://<projet>.supabase.co/functions/v1/stripe-webhook`,
  les huit événements ci-dessus, et son secret dans `STRIPE_WEBHOOK_SECRET`.

### Ouvrir

```bash
supabase secrets set STRIPE_SECRET_KEY=sk_live_… STRIPE_WEBHOOK_SECRET=whsec_…
supabase functions deploy payments-checkout
supabase functions deploy stripe-webhook
supabase functions deploy billing-portal
```

Puis une migration qui passe Stripe à `is_client_selectable = true`, et un
vrai paiement de 22 € remboursé avant d'annoncer quoi que ce soit.

## 7. Déployer

Rien à lancer à la main. Un `push` sur `main` déclenche la surface
concernée, et **seulement elle** :

- `apps/web/**` → vérifie puis publie le Worker `wousson-site`
- `apps/app/**` → vérifie, construit, puis publie le Worker `wousson-app`
- `supabase/**` → joue les suites, sans rien déployer

Le job de déploiement dépend du job de vérification. Un build rouge ne
publie pas.

**Le schéma ne se déploie pas par la CI.** `supabase db push` reste une
action délibérée, et elle précède toujours la fusion vers `main` : une
migration commitée mais absente de la base rend `main` rouge.

**Jamais pendant que la CI « Base de données » tourne.** Son `npm test`
garde une transaction ouverte sur la base hébergée le temps de la suite,
une douzaine de minutes. Un `alter table` pris derrière elle attend son
verrou, fige les lectures de la table pendant l'attente, puis échoue sur
le délai d'exécution. Pousser la base avant d'ouvrir la PR, ou attendre la
fin du job.

**Un retrait se fait en deux temps.** L'application publiée lit encore ce
qu'on retire : on enlève d'abord ce qu'elle sait ignorer, on publie la
nouvelle application, puis on retire le reste (ADR-031).

## 7 bis. Publier sur Google Play et l'App Store

**Une seule base de code, deux magasins.** L'identifiant est
`com.wousson.wousson` des deux côtés ; la version vient de `pubspec.yaml`
(`1.0.0+3` : le nombre après le `+` doit augmenter à chaque envoi).

### Android : la clé de publication vit hors du dépôt

Google Play refuse un paquet signé avec la clé de debug.
`android/app/build.gradle.kts` lit `android/key.properties` quand il
existe ; ce fichier et le `.jks` qu'il désigne sont ignorés par git, et
doivent le rester.

```bash
keytool -genkey -v -keystore wousson-upload.jks -keyalg RSA -keysize 2048   -validity 10000 -alias upload
```

```properties
# apps/app/android/key.properties
storeFile=C:/chemin/hors/du/depot/wousson-upload.jks
storePassword=...
keyPassword=...
keyAlias=upload
```

**Perdre ce fichier, c'est ne plus pouvoir publier de mise à jour** sans
passer par le support de Google. Il se garde à deux endroits, hors du dépôt.

```bash
cd apps/app
flutter build appbundle --release   --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_PUBLISHABLE_KEY=...
```

Sans `key.properties`, ce build aboutit quand même, signé en debug : il se
lance sur un téléphone, et Google Play le refuse à l'envoi.

Les visuels de la fiche (icône 512, image de présentation, captures en
français et en anglais) sont dans `apps/app/store/google-play/`, produits
par `tools/brand/play_store.py`.

### iOS : il faut un Mac

Xcode ne tourne que sur macOS. Le build se fait sur un Mac, un Mac loué, ou
un service de build ; pas sur la CI du dépôt, qui devrait alors porter les
certificats en secrets (voir « Secrets et variables GitHub »).

Le détail, du compte développeur à la soumission, est dans
[publication-app-store.md](publication-app-store.md).

### Ce que les deux magasins vérifient

* **Le compte se supprime depuis l'application.** Paramètres, Sécurité,
  « Supprimer mon compte » (ADR-039) ; et pour le dernier responsable,
  Paramètres, Exploitation, « Supprimer l’organisation » (ADR-026), qui
  emporte les comptes à l’échéance. La fiche Google Play demande en plus
  une adresse Web qui explique la démarche.
* **Aucun paiement dans l'application.** L'écran Abonnement n'affiche, hors
  du Web, ni bouton ni lien de paiement (ADR-038).
* **Un compte d'essai pour le relecteur**, avec des données, et son mot de
  passe dans la fiche de soumission.
* **La politique de confidentialité**, par son adresse sur le site public.

## 8. Ce qui reste ouvert

**Les tests de bout en bout visent le projet hébergé.** Ils exigent le jeu
de comptes `@demo.invalid` que `seed-demo.mjs` crée. Ce jeu n'a rien à faire
dans une base de production : il faut **un second projet Supabase pour la
CI**, avec les mêmes migrations. Tant que ce n'est pas fait, le job de bout
en bout échoue — proprement, en nommant ce qui lui manque.

**Le poids du premier chargement.** CanvasKit pèse 6,8 Mo. Le CDN met en
cache, mais la première visite reste la première visite, et les réseaux
visés ne sont pas ceux d'un bureau européen. À mesurer sur le terrain.
