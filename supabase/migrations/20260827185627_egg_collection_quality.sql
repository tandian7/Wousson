-- =====================================================================
-- Oeufs casses et oeufs sales
--
-- `docs/roles-access.md` decrit la saisie de l'agent terrain :
--
--   > La collecte d'oeufs, une fois par jour, le soir, en alveoles de
--   > trente oeufs plus les oeufs a l'unite, AVEC LES CASSES ET LES SALES.
--
-- La table ne les portait pas. L'ecart ne se voyait pas tant qu'aucun
-- ecran de collecte n'existait ; il se verrait des la premiere saisie.
--
-- POURQUOI DEUX COLONNES ET NON UNE DEDUCTION.
--
-- Un oeuf casse est produit : il compte dans le taux de ponte, qui mesure
-- la performance des poules. Il n'est pas vendable au prix normal : il ne
-- compte pas dans la recette. Les fondre dans le total fausserait la
-- marge ; les soustraire du total fausserait le taux de ponte. Il faut
-- donc les deux nombres, et `total_eggs` reste la production brute.
--
-- Migration ADDITIVE : colonnes avec valeur par defaut, aucune ligne
-- existante n'est touchee, aucune ecriture en cours ne casse.
-- =====================================================================

alter table public.egg_collections
  add column if not exists broken integer not null default 0,
  add column if not exists dirty  integer not null default 0;

comment on column public.egg_collections.broken is
  'Oeufs casses. Produits donc comptes dans le taux de ponte, mais non '
  'vendables au prix normal.';

comment on column public.egg_collections.dirty is
  'Oeufs sales. Meme raisonnement que les casses : produits, mais '
  'decotes a la vente.';


-- Un compte d'oeufs ne peut pas etre negatif.
alter table public.egg_collections
  add constraint egg_collections_quality_positive
  check (broken >= 0 and dirty >= 0);

-- On ne peut pas casser plus d'oeufs qu'on n'en a ramasses.
--
-- La contrainte porte sur `total_eggs`, colonne generee : elle reste vraie
-- quelle que soit la facon dont l'agent a reparti sa saisie entre alveoles
-- et unites.
alter table public.egg_collections
  add constraint egg_collections_quality_within_total
  check (broken + dirty <= total_eggs);
