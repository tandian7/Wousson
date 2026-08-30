-- =====================================================================
-- Durcissement des droits de table.
--
-- Supabase accorde par defaut a `anon` et `authenticated` la totalite des
-- droits sur les tables du schema public :
--
--     DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE
--
-- Deux de ces droits echappent a RLS :
--
--   TRUNCATE  n'est PAS soumis aux politiques de securite. Un role qui le
--             detient peut vider une table entiere, toutes organisations
--             confondues, sans qu'aucune policy ne s'y oppose. C'est la
--             faille la plus grave du jeu de droits par defaut.
--
--   TRIGGER   permet d'attacher du code arbitraire a une table, donc
--             d'observer ou de modifier des lignes qui ne devraient jamais
--             etre visibles.
--
-- REFERENCES permet de deduire l'existence de lignes par violation de cle
-- etrangere. Marginal, mais inutile a un client.
--
-- On ne garde donc que les quatre droits dont l'application a besoin, et
-- RLS reste seule juge de ce qu'ils atteignent.
-- =====================================================================


-- =====================================================================
-- anon : aucun acces aux donnees metier
--
-- L'application exige une authentification pour tout. Le seul besoin
-- public est le catalogue des offres, pour la page tarifs du site.
-- =====================================================================

revoke all on all tables in schema public from anon;
revoke all on all sequences in schema public from anon;
revoke all on all functions in schema public from anon;

grant select on public.plans to anon;


-- =====================================================================
-- authenticated : lecture et ecriture, rien de plus
-- =====================================================================

revoke all on all tables in schema public from authenticated;
grant select, insert, update, delete on all tables in schema public to authenticated;

-- Les vues calculees sont en `security_invoker` : les politiques des
-- tables sous-jacentes s'y appliquent. Le droit de lecture suffit.
grant select on public.flock_populations   to authenticated;
grant select on public.daily_laying_rates  to authenticated;
grant select on public.inventory_levels    to authenticated;
grant select on public.sale_balances       to authenticated;


-- =====================================================================
-- Tables futures
--
-- Les droits par defaut de Supabase s'appliqueraient a nouveau a toute
-- table creee ensuite. On les redefinit pour le role qui execute les
-- migrations, afin que le durcissement soit acquis une fois pour toutes.
-- =====================================================================

alter default privileges for role postgres in schema public
  revoke all on tables from anon;

alter default privileges for role postgres in schema public
  revoke all on tables from authenticated;

alter default privileges for role postgres in schema public
  grant select, insert, update, delete on tables to authenticated;

comment on schema public is
  'Donnees applicatives. anon n''a acces qu''a public.plans. authenticated '
  'dispose de select, insert, update et delete, jamais de truncate ni de '
  'trigger, qui contournent RLS. Voir la migration harden_grants.';
