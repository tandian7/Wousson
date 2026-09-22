-- =====================================================================
-- La langue du compte est bornee : francais ou anglais
--
-- Voir docs/architecture/ADR-022-deux-langues-francais-et-anglais.md
--
-- `profiles.locale` existe depuis la premiere migration, avec 'fr' par
-- defaut, mais rien ne la lisait et rien ne bornait sa valeur.
-- L'application la lit desormais au demarrage : une valeur qu'elle ne
-- connait pas ('de', 'fr-FR', une chaine vide) la ferait retomber sur le
-- francais sans que personne sache pourquoi le choix n'a pas tenu.
--
-- CE QUE FAIT CETTE MIGRATION
--
--   1. Ramene toute valeur hors bornes sur la langue la plus proche :
--      'en' si elle commence par « en », 'fr' sinon. L'application n'a
--      jamais ecrit cette colonne avant l'ADR-022 : une valeur hors bornes
--      ne peut venir que d'une ecriture manuelle, et ne porte aucun choix
--      qu'on perdrait.
--   2. Pose la contrainte.
--
-- CE QU'ELLE NE FAIT PAS
--
--   Aucune policy nouvelle : `profiles_update` autorise deja chacun a
--   reecrire son propre profil, et lui seul.
--
--   Une troisieme langue ne s'ajoute pas ici : c'est une nouvelle
--   decision (ADR-022), puis une nouvelle migration.
-- =====================================================================

update public.profiles
   set locale = case when lower(locale) like 'en%' then 'en' else 'fr' end
 where locale not in ('fr', 'en');

alter table public.profiles
  add constraint profiles_locale_check check (locale in ('fr', 'en'));

comment on column public.profiles.locale is
  'Langue de l''interface : fr (par defaut) ou en. Le compte fait foi ; l''appareil en garde une copie pour l''ecran de connexion (ADR-022).';
