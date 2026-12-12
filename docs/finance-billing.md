# Finances, abonnements, paiements et fichiers

## Données financières

Sensibles par nature. Toute opération financière importante est traçable, idempotente, validée et auditable.

Pas de suppression physique d'une transaction financière importante sans stratégie d'audit. Utiliser des statuts :

```
draft
confirmed
cancelled
reversed
```

Une correction se fait par contre-écriture (`reversed`), pas par suppression.

### Ce qui fige une écriture

**La clôture de sa période, pas son statut** ([ADR-016](architecture/ADR-016-cloture-mensuelle.md)).
Tant que le mois est ouvert, le gestionnaire corrige et annule ses écritures,
confirmées comprises ; une fois le mois clôturé par le responsable, plus rien
n'y entre. La clôture couvre les six tables datées de la ferme, et pas
seulement les trois financières : le coût par alvéole d'un mois arrêté
dépend aussi de sa production.

Une seule ligne reste immuable dans un mois ouvert : celle qui porte
`reversed`, dont une contrepartie dépend.

`draft` n'immobilise donc plus rien. Il ne dit que ce qu'il dit : une
écriture en préparation, qui ne compte dans aucun total tant qu'elle n'est
pas confirmée.

L'application ne propose donc plus le brouillon à la saisie : une dépense
naît confirmée, comme une vente. Un brouillon plus ancien se confirme quand
on le reprend. Le statut reste en base pour ces lignes-là.

Il n'y a pas de réouverture. Une erreur découverte après clôture se répare
par une écriture d'ajustement datée du mois courant.

Périmètre : dépenses catégorisées (aliment, santé, énergie, personnel) avec justificatifs, ventes d'œufs et de poules de réforme, facturation, paiements, créances clients et états de paiement.

## Abonnements

Produit payant. Les informations d'abonnement vivent en base :

```
plans                    l'offre commerciale
plan_prices              ce qui est réellement débité, par devise
subscriptions            l'abonnement courant d'une organisation
subscription_payments    les règlements, de l'intention au dénouement
subscription_events      le journal, et la clé d'idempotence des webhooks
payment_providers        les moyens de paiement connus
```

`subscription_payments` et non `payments` : ce dernier nom est pris depuis
l'origine par les encaissements de ventes d'œufs de la ferme. Deux questions
différentes, deux tables.

Le frontend n'est jamais la source de vérité du statut d'abonnement. Le backend détermine :

```
active
trialing
past_due
cancelled
expired
```

Les limites de plan sont contrôlées côté serveur, pas seulement masquées dans l'UI.

`subscriptions` n'a **aucune policy d'écriture**, et `subscription_payments`
non plus. Les deux ne sont écrites que par des fonctions `security definer` :
un abonnement change parce qu'un paiement a eu lieu, jamais parce que
quelqu'un a touché un bouton.

### Ce qui ouvre l'accès

Un règlement confirmé côté serveur, et rien d'autre. Jamais une redirection
vers une `success_url` : le client peut l'ouvrir lui-même.

`settle_subscription_payment` étend la période depuis
`greatest(now(), current_period_end)` — payer en avance ne perd pas les
jours restants, payer en retard ne les rattrape pas.

Quand le fournisseur pilote l'abonnement (Paddle, ADR-054), la fin de
période est celle de la **transaction terminée**, jamais celle que
l'abonnement affiche.

## Paiements

Abstraction obligatoire, posée par
[ADR-019](architecture/ADR-019-fournisseurs-de-paiement-interchangeables.md) :

```
PaymentProvider                     supabase/functions/_shared/payments/
└── PaddleProvider                  paddle.ts
```

Le domaine métier ne dépend jamais directement de l'API d'un fournisseur. Le cœur — des
fonctions PostgreSQL — ne reçoit que cinq valeurs neutres : fournisseur,
identifiant d'événement, référence, montant, devise.

**Un fournisseur s'ajoute par une ligne dans `payment_providers`, un fichier
d'adaptateur et un dossier `<code>-webhook`.** Ni le SQL, ni Flutter, ni
l'API interne ne changent.

Les webhooks de paiement sont authentifiés, idempotents, journalisés et
rejouables :

* un point d'entrée par fournisseur — un point unique aurait dû deviner de
  qui vient la requête avant d'avoir vérifié quoi que ce soit ;
* **secret absent : 503**, jamais un passage ;
* l'idempotence est portée par l'index unique
  `subscription_events (provider, provider_event_id)`, donc par PostgreSQL et
  non par une lecture suivie d'une écriture ;
* 200 même sur un refus métier — montant insuffisant, référence inconnue —
  sans quoi le fournisseur rejoue indéfiniment le même refus.

### Approuvé n'est pas encaissé

La fermeture de la page de paiement ne prouve rien, et un message de webhook
n'est qu'un signal : l'adaptateur **relit** l'abonnement ou la transaction
chez le fournisseur avant d'écrire. Seul l'événement d'encaissement
(`transaction.completed`) règle, et le rail garde un seul chemin de règlement.

### Le montant ne vient jamais du client

Il est lu dans `plan_prices`, et la devise déduite de l'intersection entre
ce que le fournisseur débite et ce que le plan publie. L'API interne
n'accepte que `{provider, plan_code}` : il n'y a aucun champ montant à
falsifier.

## Storage

Supabase Storage pour les justificatifs, factures, photos et documents.

* Aucun fichier public par défaut.
* URLs signées et temporaires lorsque nécessaire.
* Les permissions d'accès respectent l'organisation et le scope ferme.
* Un justificatif est rattaché à l'opération financière qu'il justifie, avec son auteur et son horodatage.

## Multi-devise

Le modèle doit supporter plusieurs devises et plusieurs pays. Stocker montant et devise ensemble, jamais un montant nu. Marché initial : GNF (Guinée), unité de vente l'alvéole de 30 œufs.

### La devise de l’exploitation

L’organisation compte dans une seule devise : GNF, XOF, XAF, EUR ou USD. Le responsable la choisit dans ses réglages d’exploitation tant qu’aucun montant n’est enregistré ; ensuite elle ne change plus que par le support. Tout montant nouveau est dans cette devise, et la base refuse les autres. L’euro et le dollar s’affichent et se saisissent avec leurs centimes, les francs sans. Voir [ADR-033](architecture/ADR-033-le-responsable-choisit-la-devise.md).

Cette devise n’est pas celle de l’abonnement, qui se déduit des tarifs publiés (ci-dessous).

Ce n'est pas une précaution théorique côté abonnement : **Paddle ne facture
pas en GNF.** L'abonnement se paie en euros.

### Paddle, marchand de référence

*Accès offert : la table `billing_exemptions` (sans policy, posée par migration) lève le verrou d'une organisation ; voir l'ADR-054.*

[ADR-054](architecture/ADR-054-paddle-marchand-de-reference.md), qui remplace
l'ADR-038. Paddle est *Merchant of Record* : il encaisse, facture, gère la
TVA, prélève, relance et rembourse. Paiement par carte uniquement, abonnement
mensuel seul (22 € HT, [ADR-058](architecture/ADR-058-abonnement-mensuel-seulement.md)) ;
le montant vit chez Paddle et dans `plan_prices`. Le tarif annuel est
désactivé en base et `year` est refusé au checkout.

* **Checkout** : `payments-checkout` crée la transaction côté serveur, au tarif
  que la base arrête (mensuel ; `year` est refusé, le client n'envoie
  jamais de montant). L'organisation voyage dans
  `custom_data`. La réponse porte `overlay` : jeton client public, environnement
  et identifiant de transaction. Sur le Web, Paddle.js s'ouvre en
  superposition ; sur Android et iOS, le navigateur du système ouvre
  `checkout_url`. Après la fermeture, l'écran relit `subscription_payments` :
  « paiement en cours de confirmation » tant que le webhook n'est pas arrivé,
  « confirmé » seulement quand le serveur le dit.
* **Écran Abonnement** (12 décembre 2026) : statut, un seul bouton
  « Payer … HT par mois » (montant lu de `plan_prices`). Un seul
  moyen proposable : pas de choix de moyen ; plusieurs : la liste revient. La
  référence `WSN-…` reste interne, jamais montrée pour un paiement hébergé ;
  Échec d'ouverture : message unique, sans référence. L'historique ne montre
  que les règlements aboutis ou refusés (date, montant, formule). La bannière de
  fin d'essai invite le responsable à régler en ligne.
* **Lien de paiement par défaut** (Paddle, Checkout settings) :
  `https://wousson.com/pay/`. Paddle y ajoute `?_ptxn=txn_...` ; la page
  statique `/pay` (et `/en/pay`, `noindex`, hors plan du site) charge Paddle.js,
  ouvre la transaction et renvoie vers l'application, sans jamais dire « payé ».
  Le domaine `wousson.com` doit être approuvé chez Paddle. Le jeton client
  public est posé à la construction du site : `NEXT_PUBLIC_PADDLE_CLIENT_TOKEN`.
* **Webhook `paddle-webhook`** : `--no-verify-jwt`, en-tête `Paddle-Signature`
  (HMAC SHA-256, horodatage contrôlé), 401 sinon ; idempotence par
  `event_id` ; seule `transaction.completed` avance la période.
* **Statuts** : `active` et `trialing` tels quels, `past_due` avec sept jours
  de grâce, `paused` vers `expired`, `canceled` vers `cancelled`.
* **Accès** : `has_active_access(org_id)` est la seule source de vérité.
  Sans accès : lecture seule, consultation et export possibles, rien de
  supprimé. L'application et `whatsapp-webhook` passent par la même garde.
* **Portail** : `billing-portal` renvoie le portail client Paddle (carte,
  résiliation, factures).
* **Prix hors taxe** ; la TVA est celle de Paddle.
* Stripe, PayPal et Orange Money sont retirés (confirmation du 11 décembre
  2026) : fonctions, adaptateurs et secrets en premier temps, lignes
  désactivées dans `payment_providers` (historiques conservés). Les lignes
  elles-mêmes tombent dans un second temps ; voir l'ADR-054.

### L'offre a deux prix, parce qu'elle a deux publics

| Devise | Montant mensuel, hors taxe | Réglé par |
| --- | --- | --- |
| GNF | 150 000 | aucun moyen de paiement en ligne (prix de référence) |
| EUR | 22 | carte bancaire, par Paddle |

La carte bancaire ne débite que l'euro : une organisation qui compte en
GNF paie 22 € HT (ADR-054).

Le propriétaire d'une ferme guinéenne vit souvent en Europe : il paie
l'abonnement, sa famille ou son gérant tient l'exploitation. Sans tarif en
euros, ce client n'avait aucun moyen de payer.

**Ce n'est pas une conversion.** Aucun taux n'est appliqué nulle part : ce
sont deux prix publiés, chacun rond dans sa monnaie, révisés à la main. Un
prix qui suivrait le change se mettrait à bouger tout seul, et un client
ayant payé 22 EUR le mois dernier en paierait 23 ce mois-ci sans que
personne ne l'ait décidé. L'écart avec le cours du jour est assumé : deux
marchés, deux pouvoirs d'achat.

`plans.price_amount` reste à 150 000 GNF — le prix de référence, celui du
marché principal, celui que la page tarifs annonce en premier.

Un fournisseur sans tarif dans une devise qu'il accepte est refusé **avant**
que le client ne parte, avec un message qui le dit — et non sur la page du
fournisseur, où personne ne saurait pourquoi. L'écran éteint d'ailleurs son
bouton et affiche le montant à côté de chaque moyen de paiement : on ne
redirige personne sans lui avoir dit ce qu'il allait payer.

Publier une troisième devise est une ligne :

```sql
insert into public.plan_prices (plan_id, currency, billing_interval, amount)
select id, 'USD', 'month', 19 from public.plans where code = 'standard';
```
