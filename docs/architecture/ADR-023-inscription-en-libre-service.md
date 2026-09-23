# ADR-023 : L'inscription en libre-service

**Statut** : acceptée
**Date** : 2026-09-22
**Remplace** : rien
**Liée à** : [ADR-004](ADR-004-acces-support-plateforme.md), [ADR-014](ADR-014-reinitialisation-sans-session.md), [ADR-017](ADR-017-changement-d-adresse-sans-session.md), [ADR-018](ADR-018-reglement-d-abonnement.md), [ADR-020](ADR-020-le-gestionnaire-absorbe-l-agent.md)

## Contexte

Un client n'existe aujourd'hui que si l'équipe Wousson l'ouvre :
`provision_organization` est réservée à `platform_admin`, crée
l'organisation et invite le responsable. GoTrue refuse toute inscription
publique (`enable_signup = false`, deux fois dans `config.toml`).

Chaque prospect passe donc par un échange, le plus souvent sur WhatsApp,
avant d'avoir vu un seul écran. Le produit ne peut pas grandir plus vite
que cette conversation.

Le socle d'un essai existe sans servir : le statut `trialing`, la colonne
`plans.trial_days` (14 sur le plan `standard`), et le déclencheur
`app.require_active_subscription`, qui met en lecture seule une
organisation dont la période est échue. Aucun parcours ne crée
d'abonnement en essai.

## Décision

**Un visiteur crée lui-même son compte et son organisation, sans
intervention de l'équipe Wousson.** L'organisation démarre en essai de
quatorze jours.

### Le compte

**On s'inscrit avec un courriel et un mot de passe.** Le téléphone, qui
exigerait un fournisseur de SMS, un contrat et un coût par envoi, viendra
le jour où des prospects renonceront faute d'adresse.

**Aucun lien de courriel n'ouvre de session**, comme pour la
réinitialisation (ADR-014) et le changement d'adresse (ADR-017).
L'inscription suit le même patron :

1. l'application appelle une Edge Function `request-signup`
   (`verify_jwt = false`), qui prend une adresse, un mot de passe et la
   version des CGU acceptée ;
2. GoTrue envoie la confirmation par le SMTP du projet ; le lien mène à
   `/confirm-signup` de l'application, qui transmet le jeton à
   `confirm-signup` ;
3. la fonction vérifie le jeton, révoque la session obtenue et répond
   `{ ok: true }` ;
4. l'utilisateur se connecte avec son mot de passe. C'est la preuve qu'il
   le connaît.

`enable_signup` reste à `false` : le point d'entrée public de GoTrue n'est
pas ouvert, et seul `request-signup` crée des comptes. Comme
`request-password-reset`, elle répond pareil pour une adresse connue ou
inconnue, et ne dit que le quota (429).

### L'organisation

**Un compte confirmé sans appartenance active est dirigé vers la création
de son organisation**, par une fonction `create_own_organization` :

* elle exige `auth.uid()`, une adresse confirmée et **aucune appartenance
  active** : un compte appartient à une seule organisation, comme le veut
  déjà `current_user_context` ;
* elle crée l'organisation, la première ferme et l'appartenance du
  demandeur en `farm_manager` ;
* elle crée l'abonnement `trialing`, `current_period_end = now() + trial_days`
  du plan `standard` ;
* elle est idempotente par `operation_id` : un double clic ou une réponse
  perdue ne crée pas deux organisations.

`provision_organization` reste, pour les grands comptes accompagnés.

**L'éleveur qui travaille seul doit pouvoir saisir sa collecte.** Or la
collecte appartient au gestionnaire (ADR-020) et les rôles ne s'emboîtent
pas. Le cumul des deux rôles sur un même membre fait l'objet de
l'ADR-024 ; **celle-ci ne s'ouvre pas au public avant elle**, sans quoi le
premier inscrit ne pourrait pas enregistrer un œuf.

### Les conditions d'utilisation

**L'acceptation se conserve en base** : qui, quel document, quelle
version, quand. Une table `legal_acceptances` sans policy d'écriture,
alimentée par `request-signup` puis par une fonction d'acceptation. Une
version publiée plus récente que la dernière acceptée redemande
l'acceptation à la connexion suivante.

Personne ne signe plus rien avec l'équipe Wousson : ce consentement est le
seul contrat qui existe entre elle et le client.

### La fin de l'essai

Rien de nouveau : `app.organization_write_locked` voit une période
`trialing` échue et le déclencheur refuse l'écriture. **Aucune donnée
n'est perdue ni masquée.** L'écran d'échéance donne un contact direct
(WhatsApp, téléphone) : le règlement se fait à la main tant que le
paiement en ligne est suspendu, et l'admin prolonge par
`set_subscription(..., p_provider => 'manual')`.

Une organisation sans abonnement, comme la seule en production, n'est
pas concernée : l'absence d'abonnement n'est pas un impayé.

### Les abus

**On accepte l'abus résiduel.** Une adresse confirmée et une organisation
par compte suffisent : recréer un compte tous les quatorze jours coûte au
fraudeur une adresse nouvelle et la ressaisie de sa ferme, et ne coûte
rien à Wousson. Un fraudeur prêt à cela ne serait pas devenu client.

Ce qui coûterait, c'est `request-signup` utilisée pour bombarder des
adresses tierces de courriels de confirmation, au détriment de la
réputation du SMTP. Le quota par adresse et par IP de la fonction s'en
charge. Un captcha viendra si l'abus est observé ; il demanderait une
dépendance, qui se demande avant d'être ajoutée.

L'admin peut suspendre une organisation abusive. La suspension réutilise
la lecture seule, avec le motif tracé dans `audit_log`.

## Conséquences

**Ce qu'on gagne.** Un prospect voit le produit sans attendre personne.
WhatsApp sert au support et au règlement, plus à l'activation.

**Ce qu'on paie.**

* Une troisième fonction sans authentification, après les deux de
  l'ADR-014. Chacune est une surface exposée à tout Internet.
* Des organisations créées puis abandonnées. Elles restent : on ne
  supprime pas une organisation que son responsable n'a pas demandé à
  supprimer.
* L'équipe Wousson ne voit plus entrer chaque client. Les comptages de
  pilotage (ADR-026) remplacent ce regard.

**Vérifié le 2026-09-22, contre le projet hébergé.** C'est ce point qui a
fait échouer la première mise en production de l'ADR-014 ; un prototype
jetable l'a tranché avant toute autre ligne :

| Appel à GoTrue, clé publiable | Réponse |
| --- | --- |
| `POST /signup` | 422 « Signups not allowed » : le point public est bien fermé en production |
| connexion d'un compte non confirmé | 400 `email_not_confirmed` |
| `POST /resend`, `type: signup` | 200 ; jeton rangé **sans** préfixe `pkce_` |
| `POST /verify`, `token_hash` | 200 ; adresse confirmée ; une session rendue, révoquée aussitôt |
| connexion par mot de passe ensuite | 200 |

`request-signup` crée donc le compte non confirmé par l'API
d'administration, puis demande `resend` en flux implicite. Le compte du
prototype était inséré en SQL : la création par `admin.createUser` avec
`email_confirm: false` reste à observer au premier essai de la fonction.

Deux gestes manuels, comme pour l'ADR-017 : le modèle « Confirm signup »
du tableau de bord doit porter `{{ .TokenHash }}` vers `/confirm-signup`,
et les deux fonctions doivent être déployées.

## Vérifications

* `create_own_organization` refuse un appelant anonyme, une adresse non
  confirmée, un compte déjà membre actif ; un second appel avec le même
  `operation_id` rend la même organisation.
* L'organisation créée porte un abonnement `trialing` de quatorze jours ;
  une période échue refuse l'écriture et laisse la lecture.
* Un compte sans acceptation de la version courante des CGU ne passe pas
  l'écran d'acceptation.
* `request-signup` ne distingue pas une adresse connue d'une inconnue.
