# ADR-018 — Le règlement d'abonnement passe par une référence et un webhook signé

**Statut** : acceptée
**Date** : 2026-09-06
**Remplace** : rien
**Liée à** : [ADR-004](ADR-004-acces-support-plateforme.md),
[ADR-019](ADR-019-fournisseurs-de-paiement-interchangeables.md)

> **Deux noms ont changé à l'implémentation**, sous l'ADR-019 qui a étendu
> cette décision à trois fournisseurs. La table d'intention s'appelle
> `subscription_payments` — une intention *est* un paiement, à l'état
> `pending`, et `subscription_checkouts` aurait appelé une table sœur qui
> se serait recopiée. Et `mobile-money-webhook` est devenu
> `orange-money-webhook` : un point d'entrée générique aurait dû deviner de
> quel opérateur venait la requête avant d'avoir vérifié sa signature.
> Tout le reste de cette décision tient tel quel.

> **Note du 11 décembre 2026.** Les fonctions `orange-money-webhook`, `stripe-webhook` et `paypal-webhook` citées plus bas sont retirées du dépôt ; seul `paddle-webhook` reste (ADR-054). La règle, un webhook signé seul avance la période, tient.

## Contexte

Le produit est payant et sait déjà refuser l'écriture à une organisation dont
l'abonnement est échu : `app.require_active_subscription` le tient sur les
sept tables d'exploitation depuis le 1er septembre. Ce qui manquait est
l'autre moitié — **le moyen de payer**.

État relevé avant cette décision :

* `subscriptions` n'a **aucune policy d'écriture**. C'est voulu : le client
  n'est jamais la source de vérité de son abonnement.
* Le seul chemin d'écriture est `public.set_subscription`, réservée à
  `app.is_platform_admin()`. Un règlement reçu de la main à la main se saisit
  donc à la main, par l'équipe Wousson.
* `supabase/functions/stripe-webhook/` et `mobile-money-webhook/` existent et
  sont **vides**. Aucun abonnement ne change de statut tout seul.
* L'écran `/subscriptions`, intitulé « Paiement », affiche une liste en
  lecture seule et le dit.

Conséquence commerciale : au-delà de quelques clients, l'encaissement ne tient
plus. Et conséquence produit plus grave — une organisation suspendue n'a
**aucun geste** à faire dans l'application pour repartir. Elle lit « abonnement
échu : la saisie est suspendue » et doit téléphoner.

## Le problème que le mobile money pose et que la carte ne pose pas

Un règlement Orange Money ou MTN arrive au serveur sous la forme d'une
notification : un montant, un numéro d'appelant, un identifiant de
transaction. **Rien là-dedans ne nomme l'organisation qui vient de payer.**
Le numéro de téléphone n'est pas une identité : le comptable paie depuis le
sien, le responsable depuis un autre, et un même numéro peut régler pour deux
fermes.

C'est la différence de fond avec Stripe, où la session de paiement est créée
par nous et porte déjà nos identifiants.

## Décision

**Le client demande une référence, il la fait voyager avec son argent, et
seul un webhook signé prolonge l'abonnement.**

Trois pièces, et aucune ne peut être court-circuitée par le client.

### 1. L'intention : `subscription_checkouts`

L'application appelle `public.start_subscription_checkout`, qui inscrit une
intention de règlement et rend une **référence courte** — `WSN-4F7K2P` —
lisible au téléphone et recopiable sur un clavier numérique.

Elle porte le montant attendu, la devise, le plan, le fournisseur et une date
d'expiration. Elle ne touche **pas** à `subscriptions` : demander à payer
n'ouvre aucun droit.

Un appel répété alors qu'une intention valide existe **rend la même
référence**. Sans cela, un client qui appuie deux fois obtient deux
références, paie contre l'une, et l'autre reste en attente pour toujours.

L'alphabet exclut `O`, `I`, `0` et `1` : une référence se dicte au téléphone,
et `0`/`O` s'y confondent.

### 2. Le règlement : `public.settle_subscription_payment`

Point d'entrée **unique et neutre**. Elle ne connaît ni Stripe ni Orange
Money : un nom de fournisseur, un identifiant d'événement, une référence, un
montant, une devise. C'est ce qui tient l'interdit de `CLAUDE.md` — le cœur
métier ne dépend jamais des APIs Stripe.

Elle est réservée à `service_role` : `revoke` sur `public`, `anon` **et**
`authenticated`. Un client authentifié qui l'appellerait est refusé par le
droit d'exécution, pas par une condition dans le corps.

Ce qu'elle fait, dans cet ordre :

1. **Idempotence d'abord.** `subscription_events (provider,
   provider_event_id)` porte déjà un index unique. Un événement déjà appliqué
   ressort `applied: false, reason: already_applied` — sans rien prolonger, et
   sans erreur, pour que le fournisseur cesse de réessayer.
2. **La référence désigne l'organisation.** Verrou sur l'intention, puis sur
   la ligne d'abonnement.
3. **Devise différente ou montant insuffisant : `payment_failed`.** L'argent
   est arrivé, la trace le dit, l'abonnement ne bouge pas. Un versement
   partiel ne rouvre pas la saisie.
4. **Sinon la période s'étend** de l'intervalle du plan, depuis
   `greatest(now(), current_period_end)` : payer en avance ne perd pas les
   jours restants, et payer avec trois mois de retard ne les rattrape pas.

Un montant **supérieur** au prix passe. On ne refuse pas de l'argent déjà
encaissé par l'opérateur, et le refuser laisserait le client suspendu avec sa
transaction aboutie.

### 3. Les adaptateurs : une Edge Function par fournisseur

`mobile-money-webhook` et `stripe-webhook` ne contiennent que ce qui est
propre au fournisseur : vérifier sa signature, lire sa charge utile, en
extraire les cinq valeurs neutres. Puis elles appellent la même fonction SQL.

**Aucune n'accepte une requête non signée**, secret absent compris : dans ce
cas elles répondent 503 plutôt que d'ouvrir une porte le jour d'une erreur de
déploiement. Un attaquant qui pourrait poster sur `mobile-money-webhook` se
prolongerait un abonnement gratuitement.

Elles tournent `verify_jwt = false` — un opérateur télécom n'a pas de session
Supabase — et c'est précisément pourquoi la signature est la seule
autorisation.

## Ce qui reste hors de cette décision

* **La création de la session Stripe.** Elle demande un compte, des `price
  id`, une clé secrète. Le webhook lit `client_reference_id` : le contrat est
  posé, l'appel sortant viendra quand le compte existera. Stripe ne sert de
  toute façon qu'un client hors zone.
* **La relance automatique.** Personne n'est prévenu que sa période finit dans
  cinq jours. Les notifications existent (`ADR-012`) et le brancheront.
* **La résiliation par le client.** Elle reste un geste de l'équipe Wousson,
  via `set_subscription`.

## Conséquences

* Une nouvelle permission, `billing.pay`, portée par le **seul responsable**.
  Le gestionnaire tient les comptes de la ferme, pas l'abonnement de
  l'organisation ; l'agent n'a jamais vu cet écran.
* `subscription_checkouts` **n'est pas** sous le verrou d'abonnement échu.
  C'est l'exception qui rend la décision utile : une organisation suspendue
  doit pouvoir demander sa référence, sinon elle est enfermée dehors.
* Aucune policy d'écriture n'est ajoutée sur `subscriptions`. La table reste
  écrite par des fonctions `security definer`, et par elles seules.
* L'équipe Wousson garde `set_subscription` pour un règlement reçu autrement
  qu'à travers un rail branché — virement, espèces. Les deux chemins écrivent
  dans `subscription_events`, donc l'histoire reste lisible d'un seul endroit.
