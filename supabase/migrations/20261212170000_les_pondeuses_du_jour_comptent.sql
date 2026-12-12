-- Les pondeuses d'un jour comptent tous les événements de ce jour
--
-- Recette du 12 décembre 2026, ferme Nord : 460 œufs, 500 pondeuses et 50
-- poussins mis en ponte le jour même. Le formulaire de collecte affichait
-- 87,6 % (460 / 525), Ponte et Accueil 96,8 % (460 / 475) : depuis
-- 20261119160000, `layers_counted_on` retirait la mise en ponte du jour.
--
-- Une seule définition : les pondeuses présentes à la date, événements du
-- jour compris (arrivage, mise en ponte, mortalité, réforme, transfert).
-- C'est celle de `farm_population_at`, que lisent l'effectif, le
-- formulaire de collecte et la ration (ADR-047). Le taux de ponte, la
-- lecture par période et la ration suivent, puisqu'ils appellent cette
-- fonction.

create or replace function public.layers_counted_on(
  p_farm_id uuid,
  p_on_date date
)
returns integer
language sql
stable
set search_path = ''
as $fn$
  select public.farm_population_at(p_farm_id, p_on_date, 'layer');
$fn$;

comment on function public.layers_counted_on(uuid, date) is
  'Pondeuses au dénominateur du taux de ponte d''un jour : l''effectif de '
  'pondeuses à cette date, événements du jour compris.';
