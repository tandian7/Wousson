# ADR-038 : Stripe pilote le cycle, la base décide de l’accès

> **Remplacée par l’[ADR-054](ADR-054-paddle-marchand-de-reference.md).** Paddle succède à Stripe ; le corps ci-dessous est conservé pour mémoire.

**Statut** : remplacée par ADR-054
**Date** : 2026-10-18
**Complète** : [ADR-018](ADR-018-reglement-d-abonnement.md), [ADR-019](ADR-019-fournisseurs-de-paiement-interchangeables.md)

## Contexte

L’ADR-019 avait laissé hors de son champ « les abonnements gérés par le
fournisseur » : chaque mois devait être un règlement ponctuel, payé à la
main. Le produit est vendu depuis la France, à 22 € HT par mois, et un
client qui doit revenir payer chaque mois finit par oublier.

L’audit du 18 octobre 2026 a relevé, dans ce qui existait :

* `stripe.ts` ouvrait Checkout en `mode: 'payment'` : aucun prélèvement
  récurrent n’était possible ;
* la résiliation ne touchait que la base : un abonnement Stripe aurait
  continué de prélever ;
* `past_due` suspendait la saisie le jour même du premier refus, alors
  que Stripe réessaie pendant des jours ;
* un remboursement Stripe ne retrouvait jamais son paiement.

## Décision

**Stripe prélève, relance et résilie. La base seule décide de ce que
l’organisation peut écrire, et seul un paiement encaissé avance la fin de
période.**

### Ce qui avance la période

Une facture **payée**, et rien d’autre. Sa fin de période est celle que
Stripe facture, pas « maintenant plus un mois ».

Stripe fait avancer `current_period_end` à chaque échéance, **même quand
le prélèvement échoue**. Recopier cette date ouvrirait un mois à un
client qui n’a pas payé. La synchronisation de l’abonnement écrit donc
son statut, sa formule et sa résiliation programmée, jamais sa période.

### Trois fonctions neutres, réservées à `service_role`

| Fonction | Rôle |
| --- | --- |
| `settle_subscription_payment` | Le premier paiement, porteur de sa référence `WSN-`. Accepte désormais la fin de période et l’abonnement du fournisseur |
| `record_provider_renewal` | Un renouvellement, qui n’a pas de référence. Crée son paiement et l’encaisse ; l’identifiant de facture le rend idempotent |
| `sync_provider_subscription` | L’état de l’abonnement : statut, résiliation programmée, formule. Ne journalise qu’un changement réel |

Aucune ne nomme Stripe. L’adaptateur traduit, le cœur décide.

### Désordre et doublons

Un événement d’abonnement n’est qu’un signal : le webhook **relit**
l’abonnement, la facture ou le remboursement chez Stripe, dans une version
d’API figée, puis écrit ce qu’il a lu. Deux événements arrivés à l’envers
écrivent le même état. C’est le principe de l’écran Ponte (ADR-030).

Un paiement s’applique une fois : l’index `(provider, provider_event_id)`
arrête l’événement rejoué, l’index `(provider, provider_payment_id)` la
facture payée deux fois.

### Sept jours de grâce

Un abonnement piloté par un fournisseur reste ouvert **sept jours** après
sa fin de période, impayé compris, le temps que Stripe réessaie et que le
client change de carte. L’essai, un abonnement manuel et un `past_due`
posé par l’équipe ne changent pas : ils suspendent comme avant.

Quand toutes les relances ont échoué, Stripe résilie. L’organisation
passe en `cancelled` : saisie suspendue, données consultables. Elle se
réabonne par un nouveau Checkout.

### Résilier

Le responsable résilie **en fin de période**, depuis le portail client de
Stripe. `request_subscription_cancellation` refuse désormais un
abonnement piloté par un fournisseur : la changer en base seule laisserait
le prélèvement courir. La résiliation immédiate reste un geste de
l’équipe, depuis le tableau de bord Stripe, et revient par webhook.

### Un seul abonnement à la fois

`start_subscription_checkout` refuse une intention quand un abonnement du
même fournisseur est déjà en cours. Deux appareils qui appuient ensemble
ne créent pas deux prélèvements mensuels.

### L’essai continue

Souscrire pendant l’essai enregistre la carte et reporte le premier
prélèvement à la fin de l’essai. Stripe exige au moins 48 heures : en
deçà, le prélèvement est immédiat.

### Un seul prix : 22 € HT

La carte se débite en euros, quelle que soit la devise que le responsable
a choisie pour ses comptes (ADR-033). Une ferme qui compte en francs
guinéens paie 22 € HT. Le client n’envoie toujours ni montant ni devise.

Chaque tarif a son prix Stripe, retrouvé par sa clé de recherche
`<plan>_<intervalle>_<devise>` (`standard_month_eur`). L’adaptateur refuse
d’ouvrir une page si le montant de Stripe diffère de `plan_prices` : un
prix changé d’un seul côté ne se facture pas en silence.

### TVA

Wousson est assujetti en France. Les prix sont hors taxe ; Stripe Tax
ajoute la TVA due selon le client, autoliquide pour une entreprise de
l’UE qui donne son numéro, et n’ajoute rien hors de l’UE.

### Le paiement se fait sur le Web

Apple et Google réservent la vente d’un abonnement numérique, dans une
application de leur magasin, à leur propre système de paiement. Les
applications iOS et Android affichent le statut et l’échéance, sans
bouton de paiement ni lien vers une page qui en porte un.

## Conséquences

* `payments-checkout` et `stripe-webhook` gardent leur forme. Une
  troisième fonction, `billing-portal`, ouvre le portail client.
* Le contrat `PaymentProvider` gagne `createPortal`, facultative. PayPal
  et Orange Money, masqués, ne changent pas.
* Une intention Stripe vit 23 heures, une session Checkout 24 : l’écran
  ne rend jamais une page déjà expirée.
* Le changement de formule passe par le portail dès qu’une seconde offre
  existe ; la synchronisation écrit la nouvelle formule.
* Une intention périmée passe à `expired` quand son organisation en
  demande une nouvelle. Aucune tâche planifiée : `pg_cron` a été retiré
  avec la démonstration, et l’écran ignore déjà une intention périmée.
