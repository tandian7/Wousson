# Variables d'environnement et secrets

Une seule question tranche l'emplacement d'une variable :

> Cette valeur peut-elle etre lue par un utilisateur ?

Si oui, elle est publique et peut vivre dans un client. Si non, elle vit
uniquement dans une Edge Function.

Un binaire Android se decompile. Un bundle Flutter Web ou Next.js se lit dans
l'onglet reseau du navigateur. Il n'existe aucun moyen de cacher une valeur
dans un client. « Obscurcie » ne veut pas dire « secrete ».

## Les trois environnements d'execution

| Environnement | Fichier modele | Contenu | Qui peut lire |
| --- | --- | --- | --- |
| Flutter, `apps/app/` | `.env.example` | Public uniquement | Tout utilisateur de l'application |
| Next.js, `apps/web/` | `.env.example` | Public si `NEXT_PUBLIC_`, sinon serveur | Tout visiteur du site pour `NEXT_PUBLIC_` |
| Edge Functions, `supabase/functions/` | `.env.example` | Secrets serveur | Personne hors du serveur |

## Tableau complet

### Flutter (`apps/app/.env`)

| Variable | Nature | Role |
| --- | --- | --- |
| `SUPABASE_URL` | publique | URL du projet |
| `SUPABASE_PUBLISHABLE_KEY` | publique | Cle client (`sb_publishable_...`), protegee par RLS |
| `SUPABASE_ANON_KEY` | publique | Ancienne cle client. Repli, retiree fin 2026 |
| `APP_ENV` | publique | `local`, `staging` ou `production` |
| `APP_VERSION` | publique | Derivee de `pubspec.yaml` par la CI |
| `PUBLIC_SITE_URL` | publique | Racine du site public, ouvert depuis l'application |
| `APP_URL` | publique | Racine de l'application. Compose un lien d'invitation quand l'Edge Function n'a pas repondu |
| `SENTRY_DSN` | publique | Ecriture d'evenements seulement, aucune lecture |
| `POSTHOG_API_KEY` | publique | Cle **projet**, pas la cle personnelle PostHog |
| `POSTHOG_HOST` | publique | Instance PostHog |

La cle client est publique par conception : elle identifie le projet, elle
n'accorde aucun droit. Ce sont les politiques RLS qui decident ce qu'un
utilisateur authentifie peut lire ou ecrire. Une cle divulguee ne donne acces
a rien tant que RLS est correcte, et c'est precisement pour cela que RLS n'est
pas negociable.

**Deux generations coexistent.** `SUPABASE_PUBLISHABLE_KEY` l'emporte des
qu'elle est fournie ; `SUPABASE_ANON_KEY` sert de repli le temps de la
bascule. La contrepartie serveur, `sb_secret_...`, se revoque seule, sans
toucher a la cle client ni aux sessions ouvertes -- ce que les clefs heritees
ne savaient pas faire. Voir [deploiement.md](../deploiement.md), section 1.

### Next.js (`apps/web/.env.local`)

| Variable | Nature | Role |
| --- | --- | --- |
| `NEXT_PUBLIC_APP_URL` | publique | Lien vers l'application Flutter |
| `NEXT_PUBLIC_SITE_URL` | publique | Base des URL canoniques et du plan du site |
| `NEXT_PUBLIC_APP_ENV` | publique | `local`, `staging` ou `production` |
| `NEXT_PUBLIC_PADDLE_CLIENT_TOKEN` | publique | Jeton client Paddle de la page `/pay` (`test_` ou `live_`). Jamais la clé d’API |

Le prefixe `NEXT_PUBLIC_` remplace la variable par sa valeur au moment du build,
dans le code envoye au navigateur. Une variable sans prefixe reste cote serveur
et n'est lisible que depuis un Server Component, une Route Handler ou une
Server Action.

Ne jamais creer `NEXT_PUBLIC_SUPABASE_SERVICE_ROLE_KEY`. Ce nom publierait la
cle qui contourne RLS, ce qui exposerait la totalite des donnees de tous les
clients.

### Edge Functions (`supabase/functions/.env`)

Fournies automatiquement par la plateforme, a ne jamais definir :
`SUPABASE_URL`, `SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY`,
`SUPABASE_DB_URL`.

Supabase reserve le prefixe `SUPABASE_` : `supabase secrets set SUPABASE_...`
est rejete. Lecture dans une fonction :
`Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')`.

A fournir, tous secrets :

| Variable | Utilisee par |
| --- | --- |
| `ORANGE_CLIENT_ID` | `payments-checkout/` |
| `ORANGE_CLIENT_SECRET` | `payments-checkout/` |
| `ORANGE_MERCHANT_KEY` | `payments-checkout/` |
| `ORANGE_WEBHOOK_SECRET` | `orange-money-webhook/` |
| `PAYPAL_CLIENT_ID` | `payments-checkout/`, `paypal-webhook/` |
| `PAYPAL_CLIENT_SECRET` | `payments-checkout/`, `paypal-webhook/` |
| `PAYPAL_WEBHOOK_ID` | `paypal-webhook/` |
| `STRIPE_SECRET_KEY` | `payments-checkout/` |
| `STRIPE_WEBHOOK_SECRET` | `stripe-webhook/` |
| `PADDLE_API_KEY` | `payments-checkout/`, `paddle-webhook/`, `billing-portal/` |
| `PADDLE_WEBHOOK_SECRET` | `paddle-webhook/` |
| `PADDLE_CLIENT_TOKEN` | `payments-checkout/` : jeton client Paddle, **public par conception** (`test_` en bac à sable, `live_` en production). Rendu au navigateur avec la transaction, jamais compilé dans l’application ; un jeton d’un autre environnement que `PADDLE_ENVIRONMENT` n’est pas rendu |
| `PADDLE_ENVIRONMENT` | `production` pour l’API de production ; absente, le bac à sable |
| `PADDLE_PRICE_<PLAN>_<INTERVALLE>_<DEVISE>` | identifiant de prix Paddle, par exemple `PADDLE_PRICE_STANDARD_MONTH_EUR` |
| `WHATSAPP_ACCESS_TOKEN` | `whatsapp-webhook/`, `whatsapp-support-reply/` (envoi des réponses, ADR-052, ADR-055) |
| `WHATSAPP_APP_SECRET` | `whatsapp-webhook/` (signature `X-Hub-Signature-256`) |
| `WHATSAPP_VERIFY_TOKEN` | `whatsapp-webhook/` (abonnement du webhook chez Meta) |
| `WHATSAPP_PHONE_NUMBER_ID` | `whatsapp-webhook/`, `whatsapp-support-reply/` (identifiant du numéro chez Meta, pas un secret) |
| `BREVO_API_KEY` | `whatsapp-webhook/` (courriel d’escalade du support à contact@wousson.com, ADR-055). Absente : l’escalade reste visible dans l’application, aucun courriel ne part |
| `SUPPORT_EMAIL_FROM` | `whatsapp-webhook/` (expéditeur du courriel d’escalade, pas un secret ; défaut `noreply@wousson.com`, adresse d’un domaine validé chez Brevo) |
| `SUPPORT_BOT_ENABLED` | `whatsapp-webhook/` (pas un secret ; `false` coupe l’assistant support : une phrase fixe et escalade directe, ADR-055) |
| `VOICE_INPUT_ENABLED` | `whatsapp-webhook/` (pas un secret ; seul `true` ouvre la saisie par message vocal, ADR-056. Absente, ou sans `STT_API_KEY` : un vocal reçoit une invitation à écrire, rien n’est téléchargé. Ne passe à `true` qu’une fois la politique de confidentialité à jour) |
| `STT_API_KEY` | `whatsapp-webhook/` (clé du fournisseur de transcription des vocaux, ADR-056). Interdite dans un build client |
| `STT_PROVIDER` | `whatsapp-webhook/` (pas un secret ; `openai` par défaut, `whisper-1`, ou `groq`, `whisper-large-v3`) |

`BREVO_API_KEY` est une clé d’API transactionnelle, distincte de
`BREVO_SMTP_KEY` que GoTrue emploie pour les courriels d’authentification.

Un fournisseur s'ajoute par une ligne dans `payment_providers`, un adaptateur
et un jeu de secrets a lui
([ADR-019](../architecture/ADR-019-fournisseurs-de-paiement-interchangeables.md)).
Aucune de ces variables n'est partagee entre deux fournisseurs.

Les secrets de webhook servent a verifier la signature de chaque appel entrant.
Sans cette verification, n'importe qui peut appeler l'URL du webhook et
declarer un abonnement comme paye. **Un secret absent produit un 503**, jamais
un passage : le jour d'une erreur de deploiement, une fonction ouverte
prolongerait un abonnement gratuitement.

Les trois premieres variables Orange sont facultatives. Sans elles, le rail
fonctionne toujours : le client repart avec sa reference et la compose
lui-meme. `ORANGE_WEBHOOK_SECRET`, lui, ne l'est pas.

`SUPABASE_SERVICE_ROLE_KEY` contourne RLS. Une Edge Function ne l'utilise que
lorsqu'elle agit hors du contexte d'un utilisateur : webhook de paiement, tache
planifiee. Pour repondre a un appel client, la fonction propage le jeton de
l'utilisateur et reste soumise a RLS.

## Creer ses fichiers locaux

```bash
cp apps/app/.env.example            apps/app/.env
cp apps/web/.env.example            apps/web/.env.local
cp supabase/functions/.env.example  supabase/functions/.env
```

Les trois fichiers produits sont ignores par Git. Les `.env.example` sont
versionnes et ne contiennent que des valeurs factices.

Lancement :

```bash
cd apps/app && flutter run --dart-define-from-file=.env
cd apps/web && npm run dev
supabase functions serve --env-file supabase/functions/.env
```

Flutter lit un fichier `.env` nativement via `--dart-define-from-file`. Aucune
dependance n'est necessaire pour cela.

## Deployer les secrets des Edge Functions

```bash
supabase secrets set --env-file supabase/functions/.env
supabase secrets list     # affiche les noms, jamais les valeurs
supabase secrets unset STRIPE_SECRET_KEY
```

Les secrets sont stockes chez Supabase et injectes a l'execution. Ils ne
transitent jamais par le depot.

## CI/CD

Aucun `.env` n'existe en CI. Les valeurs viennent des secrets GitHub, poses
dans *Settings, Secrets and variables, Actions*.

| Secret GitHub | Usage |
| --- | --- |
| `SUPABASE_ACCESS_TOKEN` | authentifier le CLI |
| `SUPABASE_DB_PASSWORD` | appliquer les migrations |
| `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY` | build Flutter |
| `CLOUDFLARE_API_TOKEN`, `CLOUDFLARE_ACCOUNT_ID` | publier les deux Workers Cloudflare (ADR-057) |
| `SENTRY_DSN`, `POSTHOG_API_KEY` | observabilite des builds livres |

Une variable non secrete, comme `SUPABASE_PROJECT_REF` ou `APP_ENV`, se pose en
*Variables* plutot qu'en *Secrets* : elle reste alors lisible dans les logs de
build, ce qui aide au diagnostic.

GitHub masque automatiquement la valeur d'un secret dans les logs, mais
seulement si elle apparait telle quelle. Une valeur encodee ou tronquee n'est
pas masquee. Ne jamais afficher un secret, meme partiellement.

## Ce qui est verifie automatiquement

`apps/app/test/core/config/no_server_secrets_test.dart` echoue si un build
Flutter recoit `SUPABASE_SERVICE_ROLE_KEY`, `SUPABASE_DB_URL`,
`STRIPE_SECRET_KEY`, `STRIPE_WEBHOOK_SECRET`, `PAYPAL_CLIENT_SECRET`,
`ORANGE_CLIENT_SECRET`, `ORANGE_MERCHANT_KEY` ou `ORANGE_WEBHOOK_SECRET`.

Le test ne rapporte que le **nom** de la variable fautive. Une valeur secrete
n'atteint jamais un log, un rapport de test ou un message d'erreur.

Ce test tourne en CI avec la configuration exacte du build livre.

## Si un secret a ete commite

Le retirer du code ne suffit pas : il reste dans l'historique Git, et sur toute
copie deja clonee ou sur GitHub.

1. **Revoquer et regenerer la cle immediatement.** C'est la seule action qui
   protege reellement. Tout le reste est du nettoyage.
2. Retirer la valeur du code, la remplacer par une lecture de variable
   d'environnement.
3. Reecrire l'historique si le depot est prive et l'equipe restreinte.
   Sur un depot public, considerer la cle comme definitivement compromise.
4. Ne pas recopier la valeur fautive dans un ticket, un message ou un rapport.

Ordre a retenir : revoquer d'abord, nettoyer ensuite.

## Regles

* `SUPABASE_SERVICE_ROLE_KEY` n'entre jamais dans Flutter, ni dans un
  `--dart-define`, ni dans du code navigateur.
* Aucune variable `NEXT_PUBLIC_` ne contient de secret.
* Les cles Stripe et mobile money vivent uniquement dans les Edge Functions.
* Aucune vraie valeur dans un `.env.example`.
* Aucun secret dans un log, meme tronque.
* Un secret expose est un secret revoque.
