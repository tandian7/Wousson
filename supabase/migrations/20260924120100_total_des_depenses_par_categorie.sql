-- =====================================================================
-- Le total des depenses d'une periode, par categorie d'animal
--
-- La liste des depenses affiche le total de la periode choisie, filtre
-- compris : poussins, pondeuses ou communes. `finance_by_period` ne
-- distingue pas la categorie. Additionner la liste dans l'application
-- compterait mal au-dela des lignes chargees.
--
-- MEME REGLE que `finance_by_period` : confirmees seulement, sur
-- `incurred_on`, par devise. Pour 'all', les deux totaux sont egaux, et un
-- test le verifie.
-- =====================================================================

create or replace function public.expense_totals(
  p_farm_id uuid,
  p_from    date,
  p_to      date,
  p_scope   text default 'all'
)
returns table (
  currency public.currency_code,
  amount   numeric
)
language sql
stable
set search_path = ''
as $fn$
  select x.currency, sum(x.amount)
  from public.expenses x
  where x.farm_id = p_farm_id
    and x.status = 'confirmed'
    and x.incurred_on between p_from and p_to
    and case p_scope
          when 'all' then true
          when 'chick' then x.livestock_category = 'chick'
          when 'layer' then x.livestock_category = 'layer'
          when 'shared' then x.livestock_category is null
          else false
        end
  group by x.currency
  order by x.currency;
$fn$;

comment on function public.expense_totals(uuid, date, date, text) is
  'Depenses confirmees d une periode, par devise, filtrees par categorie '
  'd animal : all, chick, layer, shared. S execute avec les droits de '
  'l appelant : RLS borne ce qu il lit.';

revoke all on function public.expense_totals(uuid, date, date, text)
  from public, anon;
grant execute on function public.expense_totals(uuid, date, date, text)
  to authenticated;
