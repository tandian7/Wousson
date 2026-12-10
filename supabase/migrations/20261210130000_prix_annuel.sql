-- Le prix annuel de la formule standard : 220 EUR HT, deux mois offerts
-- sur douze (ADR-054).
--
-- Il doit valoir le prix Paddle `PADDLE_PRICE_STANDARD_YEAR_EUR` :
-- l'adaptateur refuse d'ouvrir un paiement si les deux diffèrent.

insert into public.plan_prices (plan_id, currency, billing_interval, amount)
select p.id, 'EUR', 'year', 220
from public.plans p
where p.code = 'standard'
on conflict (plan_id, currency, billing_interval) do update
  set amount = excluded.amount,
      is_active = true;
