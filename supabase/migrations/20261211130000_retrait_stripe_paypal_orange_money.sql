-- Retrait de Stripe, PayPal et Orange Money : premier temps (ADR-054).
--
-- Les fonctions `stripe-webhook`, `paypal-webhook` et `orange-money-webhook`
-- et leurs adaptateurs quittent le dépôt. Les trois lignes de
-- `payment_providers` sont désactivées, pas supprimées : des abonnements,
-- des règlements ou des événements passés peuvent encore les citer par
-- clé étrangère, et un historique de paiement ne se supprime jamais.
--
-- Désactivées, elles ne sont plus lisibles par un client (policy
-- `payment_providers_select_anon`) et `start_subscription_checkout` les
-- refuse. Aucune donnée n'est touchée.
--
-- SECOND TEMPS, dans une migration séparée et après lecture de la
-- production : supprimer ces trois lignes seulement si plus aucune ligne de
-- `subscriptions`, `subscription_payments` ou `subscription_events` ne les
-- cite.

update public.payment_providers
set is_active = false,
    is_client_selectable = false
where code in ('orange_money', 'paypal', 'stripe');

comment on table public.payment_providers is
  'Moyens de paiement connus. Paddle est le seul en service (ADR-054) ; orange_money, paypal et stripe sont désactivés, conservés pour l’historique. Un fournisseur s’ajoute par une ligne et un adaptateur, jamais par une migration de contrainte.';
