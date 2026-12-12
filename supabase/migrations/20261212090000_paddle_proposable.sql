-- Paddle est proposable aux clients (ADR-054).
--
-- La colonne a été passée à `true` directement en production le
-- 12 décembre 2026, à l'ouverture du paiement en ligne. Cette migration
-- aligne l'historique du dépôt sur la production ; elle ne change rien là où
-- la valeur est déjà posée, et peut être rejouée.

update public.payment_providers
set is_client_selectable = true
where code = 'paddle'
  and is_active
  and is_client_selectable is distinct from true;
