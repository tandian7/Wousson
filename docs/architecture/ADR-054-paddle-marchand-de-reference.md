# ADR-054 : Paddle, marchand de référence

**Statut** : acceptée
**Date** : 2026-12-10
**Remplace** : [ADR-038](ADR-038-stripe-pilote-le-cycle.md)
**Amende** : [ADR-018](ADR-018-reglement-d-abonnement.md), [ADR-019](ADR-019-fournisseurs-de-paiement-interchangeables.md)
**Liée à** : [ADR-023](ADR-023-inscription-en-libre-service.md), [ADR-052](ADR-052-saisir-par-whatsapp.md)

## Contexte

L’ADR-038 confiait le cycle de l’abonnement à Stripe. Stripe est resté
bloqué faute d’entreprise immatriculée : le compte ne s’ouvre pas, et
Wousson aurait dû, une fois ouvert, déclarer et reverser lui-même la TVA
de chaque pays où il vend.

À ce jour, **aucun client n’a payé** : cinq organisations sont en essai,
fournisseur `manual`, et aucun règlement n’a été encaissé. Changer de
fournisseur ne migre donc aucun abonné ni aucun mandat de prélèvement.

Paddle Billing est un *Merchant of Record* : il vend à la place de
Wousson, encaisse, émet la facture, calcule et reverse la TVA, prélève
chaque échéance, relance les échecs et rembourse. Wousson ne reçoit que
son versement.

## Décision

**Paddle est l’unique moyen de paiement, par carte. Il encaisse, facture,
relance et rembourse ; seul un webhook signé avance l’abonnement, et la
base seule décide de ce que l’organisation peut écrire.**

### Ce qui change, ce qui ne change pas

* L’ADR-038 est remplacée : Stripe sort.
* L’ADR-018 tient : le client ne prolonge rien lui-même, seul un
  webhook signé avance la période.
* L’ADR-019 tient : Paddle entre par un adaptateur `paddle.ts` et une
  ligne dans `payment_providers`. **Le cœur ne nomme toujours aucun
  fournisseur.** Stripe, PayPal et Orange Money sortent, en deux temps
  (voir Nettoyage).
* Sont réutilisés tels quels : `subscriptions`, `subscription_events`
  (l’index `(provider, provider_event_id)` porte l’`event_id` Paddle),
  `subscription_payments`, et les fonctions neutres
  `settle_subscription_payment`, `fail_subscription_payment` et
  `sync_provider_subscription`.

### Formules et prix

> **Note du 12 décembre 2026** : la formule annuelle est abandonnée,
> Wousson ne vend que le mensuel. Voir [ADR-058](ADR-058-abonnement-mensuel-seulement.md).
> Le texte ci-dessous est l'historique de la décision d'origine.

Deux formules : **mensuelle** et **annuelle**, cette dernière avec
remise. Les prix sont en euros. Les montants vivent dans Paddle et dans
`plan_prices`, jamais dans le code : le mensuel reste à 22 € HT, l’annuel
sera fixé à la création des prix. Comme avant, l’adaptateur refuse
d’ouvrir un paiement si le montant de Paddle diffère de `plan_prices`.
Le client n’envoie ni montant ni devise.

### Paiement

Paddle.js ouvre le paiement en **superposition, sur le Web seulement**.
Sur Android et iOS, le bouton ouvre le paiement dans le navigateur : ni
carte saisie dans l’application, ni système de paiement des magasins
contourné par un lien déguisé (règle de l’ADR-038, conservée).

La transaction est **créée côté serveur** par `payments-checkout`.
L’organisation voyage dans `customData`, l’adresse e-mail du responsable
est préremplie. Le client token Paddle, les identifiants de prix et les
clés viennent des variables d’environnement ou des secrets Supabase,
d’abord en bac à sable, en production après confirmation. Aucune donnée
de carte ne transite par Wousson.

#### Précisions du 11 décembre 2026 : le checkout

* **Périodicité** : le client envoie `month` ou `year`, rien d’autre.
  `start_subscription_checkout` lit le tarif correspondant dans
  `plan_prices` ; une intention ouverte ne se reprend qu’à périodicité
  égale. Avant, la fonction prenait la périodicité de l’offre, donc
  toujours le mensuel.
* **Le jeton client vient du serveur**, pas de la configuration compilée :
  `payments-checkout` rend `overlay { client_token, environment,
  transaction_id }` avec l’intention. Le navigateur et la transaction
  parlent ainsi du même environnement, et passer du bac à sable à la
  production ne demande aucune recompilation. Le secret Supabase
  `PADDLE_CLIENT_TOKEN` est public par nature ; le serveur refuse de le
  rendre si son préfixe (`test_` ou `live_`) ne correspond pas à
  `PADDLE_ENVIRONMENT`.
* **Le cœur ne nomme toujours pas Paddle** : l’adaptateur expose
  `publicCheckoutConfig()`, l’écran ne lit que `overlay`. Seul le fichier
  d’interopérabilité Web charge `paddle.js`.
* **Confirmation** : la fermeture de la page ne prouve rien. L’écran relit
  les règlements du serveur et ne dit « confirmé » que lorsque le
  webhook signé a réglé la référence ; en attendant, « paiement en cours de
  confirmation » ; réseau coupé, il le dit.
* **Lien de paiement par défaut** (réglage Paddle) : `https://wousson.com/pay/`.
  Sans lien par défaut, Paddle ne rend pas `checkout.url` et l’adaptateur
  refuse d’ouvrir le paiement. La page `/pay` (`/en/pay`) du site public est
  statique, `noindex`, hors plan du site ; elle lit `_ptxn`, charge Paddle.js
  avec le jeton client public posé à la construction
  (`NEXT_PUBLIC_PADDLE_CLIENT_TOKEN`, environnement déduit de son préfixe
  `test_` ou `live_`), ouvre la transaction, puis renvoie vers l’application.
  Le site n’appelle pas le backend (ADR-013) : d’où un jeton de construction
  plutôt qu’un appel de fonction. Elle ne dit jamais « payé ».

#### Accès offert, 11 décembre 2026

Une organisation peut avoir un **accès offert** : le non-paiement ne la
restreint jamais. Premier cas : la ferme de test de l’équipe Wousson.

* **Mécanisme** : la table `billing_exemptions` (une ligne par
  organisation). RLS forcée, **aucune policy** : ni un membre, ni un
  administrateur de la plateforme ne la lit ni ne l’écrit ; seuls le
  `service_role` et une migration le peuvent. Les poses et retraits sont
  tracés dans `audit_log`. Une table et non une colonne d’`organizations` :
  cette table s’écrit par `update_organization_settings` et par la
  policy de la plateforme.
* `app.organization_write_locked` renvoie `false` pour une organisation
  exemptée ; `has_active_access` et la garde des saisies (donc
  `whatsapp-webhook`) suivent, sans autre changement. Aucune fausse ligne
  d’abonnement « active » : le tableau de bord de la plateforme
  (ADR-040) compte ces organisations à part, sous `exempt`.
* L’application lit l’état du serveur (`organization_billing_exempt()`) :
  ni bannière, ni verrou, ni essai échu pour une organisation exemptée.
* **Qui la pose** : l’équipe Wousson, par migration. Retirer l’accès offert
  est une migration, avec confirmation.
* **Première organisation** : `ffa95825-480b-409d-a2d7-af63fa1993cc`
  (nommée « Lamine CISSE », elle porte la ferme « Tandian Badiar Farm »).
  Aucune donnée métier n’est touchée.
* **Facturation et rôles** : la rubrique Facturation des Paramètres et le
  bouton de la bannière d’essai exigent `billing.pay` (responsable seul) ;
  le gestionnaire garde `billing.read`, qui lui vaut le message « prévenez
  votre responsable ».

### Webhook `paddle-webhook`

Déployé avec `--no-verify-jwt`, puisque Paddle n’a pas de jeton Supabase.
Son authentification est la signature :

* l’en-tête `Paddle-Signature` porte `ts;h1` ; `h1` est le HMAC SHA-256
  de `ts:corps` avec `PADDLE_WEBHOOK_SECRET`, comparé en temps constant ;
* l’horodatage est contrôlé : un message trop ancien ou du futur est
  refusé, contre le rejeu ;
* tout le reste reçoit **401** ; un secret absent reçoit 503 ;
* **200 rapide** : l’événement est journalisé par `event_id`, l’index
  unique arrête le doublon, un refus métier répond tout de même 200 ;
* les journaux ne contiennent ni e-mail ni identifiant complet.

Événements traités : `subscription.created`, `subscription.updated`,
`subscription.activated`, `subscription.past_due`, `subscription.paused`,
`subscription.canceled`, `transaction.completed`. Comme dans l’ADR-038,
le message n’est qu’un signal : le webhook **relit** l’abonnement ou la
transaction chez Paddle avant d’écrire. Deux événements arrivés à
l’envers écrivent le même état.

### Correspondance des statuts

Aucune valeur nouvelle dans l’énumération : les cinq existantes suffisent.

| Paddle | Wousson | Raison |
| --- | --- | --- |
| `trialing` | `trialing` | Wousson n’ouvre pas d’essai chez Paddle (voir Essais) ; la valeur est reprise si elle arrive |
| `active` | `active` | |
| `past_due` | `past_due` | Paddle relance ; la grâce de sept jours s’applique |
| `paused` | `cancelled` | Une pause est un choix, pas un impayé : aucune relance en cours, donc aucune grâce due. Lecture seule tout de suite ; la reprise revient par webhook en `active`. *Amendé le 10 décembre 2026 : `sync_provider_subscription` ne reçoit pas `expired`, et `cancelled` produit le même accès sans migration* |
| `active` avec résiliation programmée | `active`, `cancel_at` à la fin de période payée | Le client a payé jusqu’à l’échéance : l’accès court jusque-là |
| `canceled` | `cancelled` | L’abonnement est terminé (échéance atteinte ou résiliation immédiate) : lecture seule |

Seule une transaction **terminée** (`transaction.completed`) avance
`current_period_end`, à la fin de période que Paddle facture. La
synchronisation de l’abonnement écrit statut, formule et résiliation,
jamais la période : c’est la règle de l’ADR-038, conservée.

### Accès : `has_active_access(org_id)`

Une fonction **mince** au-dessus de `app.organization_write_locked`, sans
recopier sa logique : `has_active_access(org)` vaut
`not organization_write_locked(org)`. Elle est la seule source de vérité
de l’accès.

* **Accès complet** : abonnement `active` ou `trialing` dans sa période,
  ou `past_due` dans les **sept jours de grâce**. La condition sur
  `provider_subscription_id` disparaît : un seul fournisseur, une seule
  règle.
* **Sinon, lecture seule** : consultation et export restent possibles,
  les saisies sont refusées par la garde existante
  (`app.require_active_subscription`). **Rien n’est supprimé.**

L’application et `whatsapp-webhook` passent déjà par cette garde ;
`whatsapp-webhook` écrit sous RLS, au nom du membre, et reçoit donc le
même refus. Le message de refus renvoie au **portail Paddle**, pour
mettre à jour la carte ou se réabonner.

### Portail

`billing-portal` renvoie un lien du portail client Paddle, généré côté
serveur, à usage court : changement de carte, résiliation, factures. La
résiliation en base seule reste refusée pour un abonnement piloté.

### Essais

L’ADR-023 ne change pas : fournisseur `manual`, `trialing`, quatorze
jours, sans carte. Le premier paiement convertit l’essai en abonnement
Paddle.

### Pages légales

Avant toute vente, le site public porte : des CGU qui nomment
**Paddle.com comme revendeur et Merchant of Record** (le service client
lié au paiement et les remboursements relèvent de lui), une politique de
remboursement, et une page de tarifs publique. **Les textes sont montrés
à l’utilisateur avant publication.**

### Nettoyage, en second temps

**Premier temps fait le 11 décembre 2026**, sur confirmation expresse de l’utilisateur : fonctions `stripe-webhook`, `paypal-webhook` et `orange-money-webhook`, adaptateurs, tests Deno et entrées de `config.toml` retirés du dépôt ; lignes `orange_money`, `paypal` et `stripe` de `payment_providers` désactivées (`is_active = false`) par la migration `20261211130000_retrait_stripe_paypal_orange_money.sql`, sans rien supprimer ; secrets listés dans `docs/security/environment-variables.md`, que l’utilisateur supprime lui-même. **Reste, second temps** : une migration séparée qui supprime ces trois lignes de `payment_providers` (et toute colonne devenue inutile), seulement si aucune ligne de `subscriptions`, `subscription_payments` ou `subscription_events` ne les cite encore, après lecture de la production ; les tests de base qui s’en servent comme fournisseurs d’essai (`subscription-payments`, `subscription-stripe`, `subscription-gate`, `permission-parity`) passent d’abord à Paddle. Un historique de paiement ne se supprime jamais : contre-passation seulement.

Plan initial, conservé :

Après confirmation expresse, et seulement une fois Paddle validé en
production : suppression des fonctions `stripe-webhook`, `paypal-webhook`
et `orange-money-webhook` et des adaptateurs correspondants ; colonnes
devenues inutiles retirées par **une migration séparée** ; liste des
secrets Stripe, PayPal et Orange Money remise à l’utilisateur, qui les
supprime lui-même. Rien de cela n’est fait dans la même étape que
l’arrivée de Paddle.

## Conséquences

* Wousson ne calcule, ne déclare ni ne reverse plus la TVA : Paddle la
  porte, et les prix affichés suivent sa règle. La section « TVA » de
  l’ADR-038 tombe.
* Les remboursements se décident chez Paddle ; le webhook en reçoit le
  résultat et le journal le garde.
* Paddle prélève sa commission sur chaque vente : la marge de l’offre se
  recalcule sur le versement net.
* Le bac à sable et la production sont deux jeux de secrets distincts ;
  le passage en production est un geste confirmé.
* `payment_providers` ne porte plus qu’une ligne active ; PayPal et
  Orange Money restent masqués jusqu’au nettoyage.

## Note du 12 décembre 2026 : écran simplifié

Paddle est proposable (`is_client_selectable = true`, migration `20261212090000`). L'écran Abonnement ne garde plus rien de l'ADR-018 : statut, formule (mensuelle ou annuelle), puis un seul bouton « Payer 22 € HT par mois » (ou « 220 € HT par an »), le montant étant lu du serveur. Un seul fournisseur proposable : aucune étape « moyen de paiement ». La référence `WSN-XXXXXX` reste interne (idempotence, rattachement du webhook) : ni bloc « Règlement en attente », ni Copier, ni Abandonner ; une intention en attente est reprise au clic suivant, à formule égale. Une ouverture qui échoue (502, 503, réponse sans page) dit « Le paiement n'a pas pu s'ouvrir. Réessayez dans un instant. ». L'historique ne montre que les règlements aboutis ou refusés. La bannière de fin d'essai invite le responsable à régler en ligne.

## Note du 12 décembre 2026 : un encaissement est toujours réglé

Constat en bac à sable : une carte de test débitée côté Paddle, et en base une intention `cancelled`, un abonnement resté `trialing` sur son ancien essai, aucun règlement. Cause : des prix Paddle portaient une période d'essai ; l'abonnement Paddle naissait `trialing` pour 0 €, et `sync_provider_subscription` annulait l'intention ouverte (« essai reporté », héritage de l'ADR-038), sans événement, en reliant l'abonnement au fournisseur. L'essai restait relié, donc couvert par les sept jours de grâce. Règles retenues (migration `20261212120000`) :

* **L'essai est à Wousson seul** (ADR-023), sans carte. Un `trialing` venu de Paddle est ignoré (`provider_trial_ignored`) : il ne relie rien, n'annule aucune intention, ne touche aucune période ni aucun statut. Les prix Paddle n'ont plus de période d'essai, et l'adaptateur ne transmet pas de fin d'essai.
* **Un encaissement l'emporte sur un abandon.** `settle_subscription_payment` règle une intention `cancelled`, `expired` ou `failed` (l'argent est chez Paddle) ; l'événement garde `previous_status`. Seuls `succeeded` et `refunded` restent fermés, l'idempotence est inchangée. Le client ne peut plus abandonner une intention déjà rattachée à une transaction Paddle (`cancel_subscription_checkout`).
* **Premier paiement** : l'abonnement commence le jour du paiement (option A). Un abonnement en essai passe `active` avec la fin de période de Paddle (jour + 1 mois ou 1 an) ; les jours d'essai restants ne se reportent pas. Ensuite une facture rejouée tard ne raccourcit jamais la période.
* **Qui est un premier paiement** : une transaction d'origine `web` ou `api` (ouverte par `payments-checkout`, payée en superposition) porte la référence ; avant, seule `web` la portait et un premier paiement était traité en renouvellement, perdu si `transaction.completed` précédait `subscription.created`. Les origines `subscription_*` sont des renouvellements.
* **Transaction à 0 €** (essai, coupon à 100 %) : journalisée et ignorée, elle ne prolonge ni n'annule rien.
* **Ordre des webhooks** : `subscription.*` avant l'encaissement relie l'abonnement mais laisse le statut et la période tels quels jusqu'au règlement ; l'encaissement avant `subscription.*` règle et relie. Même état final.
* **Le verrou** : la grâce de sept jours ne vaut que pour un `past_due` et un `active` piloté. Un `trialing` échu verrouille, relié ou non. Un essai ne bloque plus un nouveau paiement (`start_subscription_checkout`), et l'écran ne l'envoie plus vers le portail.

## Vérifications

* `has_active_access` : actif, essai, `past_due` à 6 et 8 jours,
  `active` avec `cancel_at` futur, `cancelled`, `expired`, sans abonnement ;
  cohérence avec `organization_write_locked` sur chaque cas.
* Signature : valide, mauvais secret, corps modifié, horodatage périmé
  ou futur, en-tête absent : 401 hors du cas valide.
* Idempotence : un même `event_id` rejoué n’écrit rien de plus ; deux
  événements arrivés à l’envers donnent le même état.
* `paused` et `canceled` mènent en lecture seule ; une résiliation
  programmée garde l’accès jusqu’à la fin de période payée.
* WhatsApp refuse poliment une saisie en lecture seule et renvoie au
  portail ; consultation et export restent ouverts.
* Scénario en bac à sable, avec les cartes de test Paddle : abonnement,
  passage à l’annuel, échec de paiement, grâce puis lecture seule,
  réactivation, résiliation.
