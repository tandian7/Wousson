-- « Predateur » et « Ecrasement » s'affichaient dans la feuille de saisie.
--
-- Ces cinq causes ne viennent pas du terrain : c'est NOUS qui les posons a
-- la creation de chaque organisation. Elles s'affichaient donc sans accent
-- dans le selecteur, a cote de libelles que l'exploitant, lui, ecrit
-- correctement.
--
-- DEUX GESTES, ET PAS UN TROISIEME :
--
--   1. le declencheur, pour les organisations a venir ;
--   2. les lignes deja posees, la ou elles portent encore notre faute.
--
-- CE QUI N'EST PAS TOUCHE : `livestock_events.notes`. La cause choisie y
-- est recopiee en toutes lettres au moment de la declaration. Ces lignes
-- sont un CONSTAT date, pas une liste de choix : les reecrire changerait
-- ce qu'un exploitant a enregistre, et le journal d'audit ne pourrait plus
-- le lui montrer. Un historique ancien affichera donc « Predateur ». C'est
-- le prix de l'exactitude, et il est juste.

create or replace function app.seed_mortality_causes()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  insert into public.mortality_causes (organization_id, label, position)
  values
    (new.id, 'Maladie',    1),
    (new.id, 'Chaleur',    2),
    (new.id, 'Prédateur',  3),
    (new.id, 'Écrasement', 4),
    (new.id, 'Inconnue',   5)
  on conflict (organization_id, label) do nothing;

  return null;
end;
$fn$;


-- Les libelles deja poses.
--
-- LE `not exists` N'EST PAS DECORATIF. `mortality_causes_unique_label`
-- interdit deux fois le meme libelle dans une organisation : si quelqu'un
-- a deja saisi « Prédateur » a la main a cote du notre, la mise a jour
-- echouerait et emporterait toute la migration. On laisse alors la ligne
-- fautive en place plutot que de casser le deploiement -- elle sera
-- visible, et supprimable d'un clic.
update public.mortality_causes as c
   set label = 'Prédateur'
 where c.label = 'Predateur'
   and not exists (
     select 1 from public.mortality_causes as autre
      where autre.organization_id = c.organization_id
        and autre.label = 'Prédateur'
   );

update public.mortality_causes as c
   set label = 'Écrasement'
 where c.label = 'Ecrasement'
   and not exists (
     select 1 from public.mortality_causes as autre
      where autre.organization_id = c.organization_id
        and autre.label = 'Écrasement'
   );
