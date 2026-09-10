-- =====================================================================
-- L'offre a deux prix, parce qu'elle a deux publics
--
--   150 000 GNF   Orange Money, en Guinee
--        17 EUR   PayPal et carte bancaire, depuis l'Europe
--
-- CE N'EST PAS UNE CONVERSION. Aucun taux n'est applique nulle part, et
-- c'est delibere : un prix qui suit le change se met a bouger tout seul,
-- et un client qui a paye 17 EUR le mois dernier en paierait 18 ce mois-ci
-- sans que personne ne l'ait decide. Ce sont DEUX PRIX PUBLIES, chacun
-- rond dans sa monnaie, et ils se revisent a la main.
--
-- POURQUOI L'EURO EXISTE ICI. Le proprietaire d'une ferme guineenne vit
-- souvent en Europe : il paie l'abonnement, sa famille ou son gerant tient
-- l'exploitation. Sans tarif en euros, ce client n'avait aucun moyen de
-- payer -- ni PayPal ni Stripe ne facturent en GNF (ADR-019).
--
-- L'ECART EST ASSUME. 150 000 GNF ne valent pas exactement 17 EUR au cours
-- du jour. Deux marches, deux pouvoirs d'achat, deux prix : c'est une
-- decision commerciale, pas une erreur d'arrondi.
--
-- `plans.price_amount` RESTE A 150 000 GNF : c'est le prix de reference,
-- celui du marche principal, celui que la page tarifs annonce en premier.
-- =====================================================================

insert into public.plan_prices (plan_id, currency, billing_interval, amount)
select p.id, 'EUR', 'month', 17
from public.plans p
where p.code = 'standard'
on conflict (plan_id, currency, billing_interval) do update
  set amount = excluded.amount,
      is_active = true;

comment on column public.plan_prices.amount is
  'Prix publie dans cette devise. Jamais converti depuis une autre : deux marches, deux prix, revises a la main.';
