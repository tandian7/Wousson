-- =====================================================================
-- Retirer la file de synchronisation
--
-- Voir docs/architecture/ADR-008-supabase-source-unique.md.
--
-- L'application ne parle plus qu'a Supabase : plus de miroir SQLite, plus
-- de file locale, donc plus de registre serveur de cette file.
--
-- CE QUI DISPARAIT
--
--   public.sync_operations          le registre lui-meme, ses 3 policies
--                                   et ses 3 index
--   public.sync_status              vocabulaire d'etat de la file
--   public.sync_operation_type      vocabulaire d'operation
--
-- CE QUI RESTE, ET POURQUOI
--
--   Les colonnes `operation_id` des tables metier, avec leur contrainte
--   `unique (organization_id, operation_id)`.
--
--   L'idempotence n'a jamais dependu de cette table. Le reseau peut couper
--   APRES que le serveur a ecrit mais AVANT que la reponse arrive :
--   l'utilisateur reessaie, et c'est la contrainte d'unicite de la table
--   metier -- pas le registre -- qui refuse le doublon. Le commentaire de
--   la migration d'origine le disait deja : « La protection ne depend donc
--   pas de l'ecriture prealable d'une ligne ici. »
--
--   Retirer `operation_id` reviendrait a rendre chaque reessai capable de
--   creer une seconde mortalite ou une seconde collecte. C'est exactement
--   la perte de donnees que le produit ne peut pas se permettre.
--
-- DONNEES PERDUES
--
--   Les lignes de `sync_operations` disparaissent. Elles ne portent aucune
--   donnee metier : les collectes, mortalites et mouvements vivent dans
--   leurs propres tables et ne sont pas touches. Le journal d'audit non
--   plus.
-- =====================================================================

drop policy if exists sync_operations_update on public.sync_operations;
drop policy if exists sync_operations_insert on public.sync_operations;
drop policy if exists sync_operations_select on public.sync_operations;

-- Les index et la contrainte d'unicite tombent avec la table.
drop table if exists public.sync_operations;

-- Les deux enums n'etaient references que par cette table. On les retire
-- sans `cascade` : si une colonne les utilisait encore ailleurs, cette
-- migration doit echouer bruyamment plutot que la supprimer en silence.
drop type if exists public.sync_status;
drop type if exists public.sync_operation_type;


-- =====================================================================
-- La collecte n'a pas d'horaire
--
-- Regle corrigee : « une collecte par jour et par lot ». Le produit
-- disait « le soir », ce qui n'a jamais ete une contrainte -- l'agent
-- ramasse quand il ramasse. La contrainte de la base, elle, etait deja
-- juste : `unique (flock_id, collection_date)` porte sur la journee, pas
-- sur une heure.
--
-- Rien ne change dans le schema. Seuls les commentaires mentaient, et un
-- commentaire faux dans le catalogue est lu par le prochain qui ouvre la
-- table. Les migrations d'origine sont deja appliquees : on ne les
-- reecrit pas, on corrige ici.
-- =====================================================================

comment on table public.egg_collections is
  'Collecte d''oeufs. Une par jour et par lot, sans contrainte d''horaire, saisie en alveoles de 30 plus les unites.';

comment on constraint egg_collections_one_per_day on public.egg_collections is
  'Regle metier, pas dedoublonnage : deux saisies le meme jour sont un conflit a arbitrer.';
