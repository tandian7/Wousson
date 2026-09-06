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

Il n'y a pas de réouverture. Une erreur découverte après clôture se répare
par une écriture d'ajustement datée du mois courant.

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
