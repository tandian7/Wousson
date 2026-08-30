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

Périmètre : dépenses catégorisées (aliment, santé, énergie, personnel) avec justificatifs, ventes d'œufs et de poules de réforme, facturation, paiements, créances clients et états de paiement.

## Abonnements

Produit payant. Les informations d'abonnement vivent en base :

```
subscriptions
plans
subscription_events
payments
```

Le frontend n'est jamais la source de vérité du statut d'abonnement. Le backend détermine :

```
active
trialing
past_due
cancelled
expired
```

Les limites de plan sont contrôlées côté serveur, pas seulement masquées dans l'UI.

## Paiements

Abstraction obligatoire :

```
PaymentProvider
├── Stripe
├── LocalMobileMoney
└── FutureProvider
```

Le domaine métier ne dépend jamais directement des APIs Stripe. Prévoir dès le départ les moyens de paiement locaux d'Afrique de l'Ouest (mobile money).

Les webhooks de paiement sont authentifiés, idempotents, journalisés et rejouables.

## Storage

Supabase Storage pour les justificatifs, factures, photos et documents.

* Aucun fichier public par défaut.
* URLs signées et temporaires lorsque nécessaire.
* Les permissions d'accès respectent l'organisation et le scope ferme.
* Un justificatif est rattaché à l'opération financière qu'il justifie, avec son auteur et son horodatage.

## Multi-devise

Le modèle doit supporter plusieurs devises et plusieurs pays. Stocker montant et devise ensemble, jamais un montant nu. Marché initial : GNF (Guinée), unité de vente l'alvéole de 30 œufs.
