# ADR-058 : Abonnement mensuel seulement

**Statut** : acceptée
**Date** : 2026-12-12
**Amende** : [ADR-054](ADR-054-paddle-marchand-de-reference.md), section « Formules et prix »
**Liée à** : [ADR-023](ADR-023-inscription-en-libre-service.md)

## Contexte

L'ADR-054 prévoyait deux formules : mensuelle (22 € HT) et annuelle
(220 € HT, deux mois offerts). Le produit n'est pas assez mûr pour
demander un engagement d'un an, et l'annuel double la surface à tenir :
un second prix chez Paddle, un second tarif en base, un choix à l'écran,
des clauses dans les conditions de vente.

Aucun paiement annuel n'a jamais été encaissé, en production comme en
bac à sable utile : rien à rembourser, rien à migrer.

## Décision

**Wousson ne vend qu'un abonnement mensuel, 22 € HT par mois. Tout ce qui
concerne l'annuel disparaît.**

* Le tarif annuel de `plan_prices` est désactivé ; `start_subscription_checkout`
  refuse `year` avec un message clair. Sa signature ne change pas : une
  application déjà installée, qui envoie `month`, continue de fonctionner.
* `payments-checkout` et l'adaptateur Paddle ne connaissent plus que
  `PADDLE_PRICE_STANDARD_MONTH_EUR`.
* L'écran Abonnement perd le choix de formule ; le site et les conditions
  de vente ne parlent plus que du mensuel.

## Conséquences

* Le type `billing_interval` et la colonne des paiements gardent la valeur
  `year` : l'historique reste lisible et le règlement sait toujours
  calculer une période annuelle si un jour la formule revient. Rien n'est
  supprimé de la base.
* Le prix annuel chez Paddle doit être archivé à la main, et le secret
  `PADDLE_PRICE_STANDARD_YEAR_EUR` retiré des secrets Supabase.
* Revenir à l'annuel demandera une nouvelle ADR : réactiver la ligne de
  `plan_prices`, recréer le prix chez Paddle, rouvrir le choix à l'écran.
