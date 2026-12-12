# ADR-019 — Un fournisseur de paiement s'ajoute par un adaptateur et une ligne

**Statut** : acceptée
**Date** : 2026-09-06
**Remplace** : rien
**Liée à** : [ADR-018](ADR-018-reglement-d-abonnement.md), [ADR-013](ADR-013-deploiement-cloudflare.md)
**Complétée par** : [ADR-038](ADR-038-stripe-pilote-le-cycle.md), qui confie le cycle de l'abonnement à Stripe
**Amendée par** : [ADR-054](ADR-054-paddle-marchand-de-reference.md)

> **Note du 11 décembre 2026.** Orange Money, PayPal et Stripe sont retirés ; Paddle est le seul adaptateur. Le principe (un adaptateur, une ligne, un cœur qui ne nomme aucun fournisseur) tient. Le contexte ci-dessous décrit l'état d'origine.

## Contexte

L'ADR-018 a posé le rail : une référence portée par le client, un webhook
signé, une fonction SQL neutre qui prolonge la période. Elle décrivait
**un** fournisseur mobile money et laissait Stripe de côté, faute de compte.

Le produit en veut trois : Orange Money, PayPal, Stripe. Et il en voudra un
quatrième — MTN au Mali, Wave au Sénégal — sans que le cœur métier bouge.

Trois faits ont décidé de la forme :

* **`public.payments` est déjà pris.** C'est l'encaissement d'une vente
  d'œufs par la ferme. La table des règlements d'abonnement s'appelle donc
  `subscription_payments`.
* **Ni Stripe ni PayPal ne facturent en GNF.** PayPal ne connaît pas la
  devise ; Stripe ne l'accepte que d'un compte hors zone. Le seul plan
  existant est à 150 000 GNF. Un prix unique par plan rend donc deux
  fournisseurs sur trois inutilisables : il faut un prix **par devise**.
* **La liste des fournisseurs était une contrainte `check`**, dupliquée sur
  `subscriptions` et `subscription_events`. Ajouter PayPal y demandait de
  modifier deux contraintes en restant cohérent.

## Décision

**Un fournisseur est une ligne de table, un jeu de secrets et un
adaptateur. Rien d'autre du produit ne le connaît.**

### 1. Le registre : `payment_providers`

La liste des moyens de paiement devient une table, référencée par clé
étrangère depuis `subscriptions`, `subscription_events` et
`subscription_payments`. Elle porte ce que le cœur a besoin de savoir sans
lire de documentation d'API :

* les devises que le fournisseur accepte,
* s'il rend une page de paiement à ouvrir (`hosted_checkout`),
* s'il sait rembourser,
* s'il est proposé au client (`is_client_selectable`) — `manual` et
  `bank_transfer` ne le sont pas : ce sont des chemins de l'équipe Wousson.

Ajouter Wave demande alors un `insert`, pas une migration de contrainte.

### 2. Le prix vit par devise : `plan_prices`

`plans.price_amount` reste le **prix de référence**, celui qu'on affiche.
Ce qui est réellement débité se lit dans `plan_prices (plan, devise,
périodicité)`.

Le choix de la devise est **déduit côté serveur** : l'intersection entre
les devises du fournisseur et les tarifs publiés du plan. Le client
n'envoie ni montant ni devise, et n'en a aucun moyen.

Un plan sans tarif dans une devise que le fournisseur accepte est **refusé
à la création de l'intention**, avec un message qui le dit. C'est
aujourd'hui le cas de PayPal et de Stripe : aucun tarif n'est publié hors
GNF, et en inventer un serait une décision commerciale déguisée en
migration. Une ligne dans `plan_prices` les ouvre.

### 3. Le paiement : `subscription_payments`

Une seule table, du premier clic au règlement. Une intention **est** un
paiement, à l'état `pending` — les séparer aurait produit deux tables qui
se recopient.

Elle porte la référence `WSN-4F7K2P` de l'ADR-018, le montant et la devise
**arrêtés par le serveur**, l'identifiant du fournisseur, et le statut
interne. Elle n'est écrite que par des fonctions `security definer` :
aucune policy d'écriture, comme `subscriptions`.

### 4. Les statuts internes ne sont pas ceux des fournisseurs

`pending, processing, succeeded, failed, cancelled, refunded, expired`.

La correspondance vit **dans l'adaptateur**, jamais dans le cœur : c'est
`stripe-webhook` qui sait que `checkout.session.completed` vaut
`succeeded`, et `orange-money-webhook` que `SUCCESSFUL` le vaut aussi.
Le SQL, lui, reçoit un verbe neutre : régler, échouer, rembourser.

### 5. Une API interne, trois adaptateurs

`payments-checkout` est le seul point d'entrée du client. Il reçoit
`{provider, plan_code}`, appelle `start_subscription_checkout` **avec le
jeton de l'utilisateur** — donc sous RLS et sous le contrôle de rôle — puis
demande à l'adaptateur du fournisseur une page de paiement.

Un adaptateur expose deux fonctions et rien d'autre :

```ts
créer(intention) -> { checkout_url, provider_payment_id } | null
lire(charge utile signée) -> { event_id, reference, amount, currency, statut }
```

Un fournisseur sans API sortante — un règlement Orange Money dicté au
téléphone — rend `null` : le client voit alors la référence et le numéro
à composer. Le rail fonctionne sans intégration, et l'intégration ne
change rien au reste.

**Une troisième fonction, facultative, s'est ajoutée le 7 septembre 2026** :

```ts
finaliser(événement) -> événement
```

PayPal l'a imposée, et rien d'autre ne l'exigeait. Un ordre approuvé
n'est pas un ordre encaissé : après l'accord de l'acheteur, **seul le
marchand peut capturer**, et un ordre approuvé jamais capturé expire en
silence. Le client croit avoir payé, l'argent n'a jamais bougé, et
l'abonnement ne se prolonge pas. Stripe encaisse seul, Orange Money
notifie un mouvement déjà fait : ni l'un ni l'autre ne l'implémente.

Elle ne prolonge rien, et c'est ce qui la garde inoffensive. Elle rend
l'événement tel qu'il faut le consigner ; le règlement reste le fait du
seul événement d'encaissement, donc d'un seul chemin et d'un seul index
unique. La capture part **du webhook**, jamais du retour du navigateur :
un acheteur qui ferme son onglet après avoir approuvé doit être encaissé
quand même.

### 6. Les webhooks restent un par fournisseur

`stripe-webhook`, `paypal-webhook`, `orange-money-webhook`. Un point
d'entrée unique aurait dû deviner de qui vient la requête avant d'avoir
vérifié quoi que ce soit.

Chacun : vérifie sa signature, refuse **503** si son secret est absent,
traduit, appelle la fonction SQL neutre, répond 200 même sur un événement
déjà appliqué — pour que le fournisseur cesse de réessayer.

L'idempotence n'est pas dans le webhook : elle est dans l'index unique
`subscription_events (provider, provider_event_id)`. Deux livraisons
simultanées du même événement ne peuvent pas s'appliquer deux fois, même
en concurrence, parce que c'est PostgreSQL qui tranche.

## Ce qui reste hors de cette décision

* **Les abonnements gérés par le fournisseur** (Stripe Billing, PayPal
  Subscriptions). Le renouvellement reste un règlement ponctuel qui étend
  la période. `supports_provider_subscription` est dans le registre pour
  le jour où l'un d'eux pilotera le cycle, mais rien ne le lit encore.
* **La relance avant échéance.** Les notifications existent (ADR-012).
* **Le changement de plan en cours de période** et son prorata.

## Conséquences

* Une permission `billing.pay`, portée par le **seul responsable**. Le
  gestionnaire tient les comptes de la ferme, pas l'abonnement de
  l'organisation.
* `subscription_payments` et `plan_prices` ne sont **pas** sous le verrou
  d'abonnement échu : une organisation suspendue doit pouvoir payer.
* La résiliation par le client pose `cancel_at_period_end`. Elle ne coupe
  rien : la période payée va à son terme. Résilier immédiatement reste un
  geste de l'équipe Wousson, via `set_subscription`.
* `mobile-money-webhook`, resté vide depuis l'origine, disparaît :
  `orange-money-webhook` le remplace, et un opérateur non distingué se
  règle par `manual` en attendant son adaptateur.
