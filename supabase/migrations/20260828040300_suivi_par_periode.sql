-- =====================================================================
-- Suivi par periode : jour, semaine, mois, annee
--
-- Voir docs/architecture/ADR-010-suivi-par-periode.md.
--
-- Le produit savait dire l'instant : effectif du jour, collecte du jour,
-- stock courant. Il ne savait rien dire de la duree -- or c'est la duree
-- qui fait decider.
--
-- QUATRE FONCTIONS, une par dimension. Pas seize vues : seize vues
-- diraient seize fois la meme chose et divergeraient a la premiere
-- correction.
--
-- TROIS REGLES qui les rendent justes :
--
--   1. Aucun agregat n'est stocke. On somme les evenements a chaque
--      appel, comme la vue d'effectif (ADR-003). Un total stocke derive
--      des qu'un evenement est contre-passe, et personne ne s'en apercoit.
--
--   2. `security invoker` -- c'est le defaut, et on le laisse. Ces
--      fonctions lisent avec les droits de l'appelant, donc RLS
--      s'applique. Une fonction d'agregat en `security definer` serait un
--      tunnel a travers l'isolation multi-tenant, invisible a la
--      relecture.
--
--   3. Une periode sans donnee EXISTE et vaut zero. `generate_series`
--      produit la serie complete, puis on joint les donnees. Sans cela un
--      graphique sauterait les periodes vides et ferait disparaitre une
--      chute de production au lieu de la montrer.
--
-- CONVENTION DE BORNES, identique aux quatre : `p_from` et `p_to` sont
-- toutes deux INCLUSES, et portent sur la date metier -- `collection_date`,
-- `occurred_on`, `incurred_on`, `paid_on` -- jamais sur l'horodatage
-- d'enregistrement. Une saisie faite lundi pour la journee de dimanche
-- appartient a dimanche.
-- =====================================================================


create type public.period_grain as enum ('day', 'week', 'month', 'year');

comment on type public.period_grain is
  'Maille d''agregation. Un trimestre est un regroupement de mois : on l''ajoutera si un client le demande.';


-- ---------------------------------------------------------------------
-- Serie des periodes d'une fenetre
--
-- Interne, mais nommee : elle porte la convention de decoupage, et une
-- seule definition evite que deux fonctions ne s'accordent pas sur ce
-- qu'est « la semaine du 3 mars ».
--
-- `date_trunc` connait deja les semaines ISO (lundi) et les annees
-- civiles. Reimplementer « quel lundi precede le 3 mars » serait une
-- source de bugs qu'aucun test ne rattraperait tous.
-- ---------------------------------------------------------------------

create or replace function app.period_series(
  p_grain public.period_grain,
  p_from  date,
  p_to    date
)
returns table (period_start date, period_end date)
language sql
immutable
set search_path = ''
as $fn$
  select
    d::date as period_start,
    (d + ('1 ' || p_grain::text)::interval - interval '1 day')::date as period_end
  from generate_series(
    date_trunc(p_grain::text, p_from::timestamp),
    date_trunc(p_grain::text, p_to::timestamp),
    ('1 ' || p_grain::text)::interval
  ) as d;
$fn$;

comment on function app.period_series(public.period_grain, date, date) is
  'Serie complete des periodes d''une fenetre, y compris celles sans donnee.';


-- ---------------------------------------------------------------------
-- Production
--
-- Oeufs ramasses, alveoles, casses, sales, taux de ponte moyen.
--
-- LE TAUX DE PONTE N'EST PAS UNE MOYENNE DE TAUX. Moyenner les taux
-- quotidiens donnerait un poids egal a un jour a 500 poules et a un jour
-- a 50. On divise le total d'oeufs de la periode par la somme des poules
-- presentes chaque jour -- c'est-a-dire le nombre d'oeufs qu'une poule a
-- reellement pondu en moyenne, ce que l'eleveur veut savoir.
-- ---------------------------------------------------------------------

create or replace function public.production_by_period(
  p_farm_id uuid,
  p_grain   public.period_grain,
  p_from    date,
  p_to      date
)
returns table (
  period_start       date,
  period_end         date,
  total_eggs         bigint,
  trays              bigint,
  units              bigint,
  broken             bigint,
  dirty              bigint,
  collection_days    integer,
  laying_rate_percent numeric
)
language sql
stable
set search_path = ''
as $fn$
  select
    s.period_start,
    s.period_end,
    coalesce(sum(c.total_eggs), 0)::bigint as total_eggs,
    coalesce(sum(c.trays), 0)::bigint      as trays,
    coalesce(sum(c.units), 0)::bigint      as units,
    coalesce(sum(c.broken), 0)::bigint     as broken,
    coalesce(sum(c.dirty), 0)::bigint      as dirty,
    count(c.id)::integer                   as collection_days,
    round(
      (coalesce(sum(c.total_eggs), 0)::numeric * 100)
        / nullif(
            sum(public.farm_population_at(p_farm_id, c.collection_date)),
            0
          ),
      2
    ) as laying_rate_percent
  from app.period_series(p_grain, p_from, p_to) s
  left join public.egg_collections c
    on c.farm_id = p_farm_id
   and c.collection_date between s.period_start and s.period_end
   and c.collection_date between p_from and p_to
  group by s.period_start, s.period_end
  order by s.period_start;
$fn$;

comment on function public.production_by_period(uuid, public.period_grain, date, date) is
  'Production d''oeufs par periode. Taux de ponte = oeufs de la periode / poules-jours, jamais une moyenne de taux.';


-- ---------------------------------------------------------------------
-- Cheptel
--
-- Effectif de fin de periode, arrivages, mortalites, reformes, taux de
-- mortalite.
--
-- L'effectif de fin est lu par `farm_population_at`, pas somme sur la
-- periode : un effectif est un etat, pas un flux. Additionner les
-- effectifs de douze mois n'aurait aucun sens.
-- ---------------------------------------------------------------------

create or replace function public.livestock_by_period(
  p_farm_id uuid,
  p_grain   public.period_grain,
  p_from    date,
  p_to      date
)
returns table (
  period_start          date,
  period_end            date,
  arrivals              bigint,
  mortalities           bigint,
  cullings              bigint,
  transfers_in          bigint,
  transfers_out         bigint,
  closing_count         integer,
  mortality_rate_percent numeric
)
language sql
stable
set search_path = ''
as $fn$
  select
    s.period_start,
    s.period_end,
    coalesce(sum(e.quantity) filter (where e.event_type = 'arrival'), 0)::bigint,
    coalesce(sum(e.quantity) filter (where e.event_type = 'mortality'), 0)::bigint,
    coalesce(sum(e.quantity) filter (where e.event_type = 'culling'), 0)::bigint,
    coalesce(sum(e.quantity) filter (where e.event_type = 'transfer_in'), 0)::bigint,
    coalesce(sum(e.quantity) filter (where e.event_type = 'transfer_out'), 0)::bigint,
    public.farm_population_at(p_farm_id, least(s.period_end, p_to)) as closing_count,
    -- Rapporte a l'effectif de DEBUT de periode : mesurer une mortalite
    -- sur l'effectif de fin la sous-estimerait d'autant qu'elle a ete
    -- forte, ce qui est exactement le mauvais sens.
    round(
      (coalesce(sum(e.quantity) filter (where e.event_type = 'mortality'), 0)::numeric * 100)
        / nullif(
            public.farm_population_at(p_farm_id, s.period_start - 1),
            0
          ),
      2
    ) as mortality_rate_percent
  from app.period_series(p_grain, p_from, p_to) s
  left join public.livestock_events e
    on e.farm_id = p_farm_id
   and e.occurred_on between s.period_start and s.period_end
   and e.occurred_on between p_from and p_to
  group by s.period_start, s.period_end
  order by s.period_start;
$fn$;

comment on function public.livestock_by_period(uuid, public.period_grain, date, date) is
  'Mouvements de cheptel par periode. Le taux de mortalite se rapporte a l''effectif de debut de periode.';


-- ---------------------------------------------------------------------
-- Aliment
--
-- Consommation d'aliment et ratio par poule et par jour.
--
-- CLAUDE.md : « consommation d'aliment deductible automatiquement d'un
-- ratio (par exemple 120 g/jour/poule) ». Cette fonction donne le ratio
-- REEL, qui permet de comparer la theorie a ce qui sort du magasin.
--
-- Ne compte que la categorie `feed` : le materiel et les medicaments
-- fausseraient un ratio exprime en grammes par poule.
-- ---------------------------------------------------------------------

create or replace function public.feed_by_period(
  p_farm_id uuid,
  p_grain   public.period_grain,
  p_from    date,
  p_to      date
)
returns table (
  period_start       date,
  period_end         date,
  consumed           numeric,
  purchased          numeric,
  hen_days           bigint,
  per_hen_per_day    numeric
)
language sql
stable
set search_path = ''
as $fn$
  with mouvements as (
    select
      s.period_start,
      s.period_end,
      coalesce(sum(m.quantity) filter (
        where m.movement_type in ('consumption', 'loss')
      ), 0) as consumed,
      coalesce(sum(m.quantity) filter (
        where m.movement_type = 'purchase'
      ), 0) as purchased
    from app.period_series(p_grain, p_from, p_to) s
    left join public.inventory_movements m
      on m.farm_id = p_farm_id
     and m.occurred_on between s.period_start and s.period_end
     and m.occurred_on between p_from and p_to
     and exists (
       select 1 from public.inventory_items i
        where i.id = m.item_id
          and i.category = 'feed'
     )
    group by s.period_start, s.period_end
  ),
  -- Poules-jours : la somme des effectifs quotidiens. C'est le
  -- denominateur juste d'un ratio « par poule et par jour » quand
  -- l'effectif bouge en cours de periode.
  presence as (
    select
      s.period_start,
      sum(public.farm_population_at(p_farm_id, j::date))::bigint as hen_days
    from app.period_series(p_grain, p_from, p_to) s
    cross join lateral generate_series(
      greatest(s.period_start, p_from),
      least(s.period_end, p_to),
      interval '1 day'
    ) as j
    group by s.period_start
  )
  select
    m.period_start,
    m.period_end,
    m.consumed,
    m.purchased,
    p.hen_days,
    round(m.consumed / nullif(p.hen_days, 0), 4) as per_hen_per_day
  from mouvements m
  join presence p on p.period_start = m.period_start
  order by m.period_start;
$fn$;

comment on function public.feed_by_period(uuid, public.period_grain, date, date) is
  'Aliment consomme et achete par periode. Le ratio par poule se divise par les poules-jours, pas par l''effectif de fin.';


-- ---------------------------------------------------------------------
-- Finances
--
-- Depenses, ventes, encaissements, marge.
--
-- NE COMPTE QUE LES ECRITURES CONFIRMEES. Un brouillon n'est pas une
-- depense : le faire entrer dans une marge donnerait un resultat qui
-- change quand quelqu'un ouvre un formulaire.
--
-- LA DEVISE N'EST PAS CONVERTIE. `docs/finance-billing.md` interdit
-- d'additionner deux devises, et cette fonction ne fait pas exception :
-- elle rend une ligne par devise. Une ferme guineenne n'en a qu'une, mais
-- masquer le probleme produirait un jour un total faux qui aurait l'air
-- juste.
-- ---------------------------------------------------------------------

create or replace function public.finance_by_period(
  p_farm_id uuid,
  p_grain   public.period_grain,
  p_from    date,
  p_to      date
)
returns table (
  period_start date,
  period_end   date,
  currency     public.currency_code,
  expenses     numeric,
  sales        numeric,
  collected    numeric,
  margin       numeric
)
language sql
stable
set search_path = ''
as $fn$
  with devises as (
    -- Les devises reellement employees par cette ferme. Croiser toutes
    -- les devises connues produirait des lignes a zero pour des monnaies
    -- que la ferme n'a jamais vues.
    select distinct currency from public.expenses where farm_id = p_farm_id
    union
    select distinct currency from public.sales where farm_id = p_farm_id
  ),
  grille as (
    select s.period_start, s.period_end, d.currency
    from app.period_series(p_grain, p_from, p_to) s
    cross join devises d
  )
  select
    g.period_start,
    g.period_end,
    g.currency,
    coalesce((
      select sum(x.amount) from public.expenses x
       where x.farm_id = p_farm_id
         and x.currency = g.currency
         and x.status = 'confirmed'
         and x.incurred_on between greatest(g.period_start, p_from)
                               and least(g.period_end, p_to)
    ), 0) as expenses,
    coalesce((
      select sum(v.total_amount) from public.sales v
       where v.farm_id = p_farm_id
         and v.currency = g.currency
         and v.status = 'confirmed'
         and v.occurred_on between greatest(g.period_start, p_from)
                               and least(g.period_end, p_to)
    ), 0) as sales,
    coalesce((
      select sum(pa.amount) from public.payments pa
       join public.sales v on v.id = pa.sale_id
       where v.farm_id = p_farm_id
         and pa.currency = g.currency
         and pa.status = 'confirmed'
         and pa.paid_on between greatest(g.period_start, p_from)
                            and least(g.period_end, p_to)
    ), 0) as collected,
    coalesce((
      select sum(v.total_amount) from public.sales v
       where v.farm_id = p_farm_id
         and v.currency = g.currency
         and v.status = 'confirmed'
         and v.occurred_on between greatest(g.period_start, p_from)
                               and least(g.period_end, p_to)
    ), 0)
    - coalesce((
      select sum(x.amount) from public.expenses x
       where x.farm_id = p_farm_id
         and x.currency = g.currency
         and x.status = 'confirmed'
         and x.incurred_on between greatest(g.period_start, p_from)
                               and least(g.period_end, p_to)
    ), 0) as margin
  from grille g
  order by g.period_start, g.currency;
$fn$;

comment on function public.finance_by_period(uuid, public.period_grain, date, date) is
  'Depenses, ventes, encaissements et marge par periode et PAR DEVISE. Seules les ecritures confirmees comptent.';


-- ---------------------------------------------------------------------
-- Cout de production par alveole
--
-- Regle fondatrice de CLAUDE.md : « cout de production reel par alveole
-- et marge nette accessibles en moins de trois clics ». Elle n'etait pas
-- atteignable sans agregat par periode.
--
-- Une alveole vaut 30 oeufs. On divise les depenses confirmees de la
-- periode par les alveoles produites dans la meme periode -- et non par
-- les alveoles vendues, qui repondraient a une autre question.
-- ---------------------------------------------------------------------

create or replace function public.production_cost_by_period(
  p_farm_id uuid,
  p_grain   public.period_grain,
  p_from    date,
  p_to      date
)
returns table (
  period_start   date,
  period_end     date,
  currency       public.currency_code,
  expenses       numeric,
  total_eggs     bigint,
  trays_produced numeric,
  cost_per_tray  numeric
)
language sql
stable
set search_path = ''
as $fn$
  select
    f.period_start,
    f.period_end,
    f.currency,
    f.expenses,
    p.total_eggs,
    round(p.total_eggs::numeric / 30, 2) as trays_produced,
    -- Null, et non zero, quand rien n'a ete produit : un cout par alveole
    -- de zero laisserait croire a une production gratuite.
    round(
      f.expenses / nullif(p.total_eggs::numeric / 30, 0),
      2
    ) as cost_per_tray
  from public.finance_by_period(p_farm_id, p_grain, p_from, p_to) f
  join public.production_by_period(p_farm_id, p_grain, p_from, p_to) p
    on p.period_start = f.period_start
  order by f.period_start, f.currency;
$fn$;

comment on function public.production_cost_by_period(uuid, public.period_grain, date, date) is
  'Cout de production par alveole de 30 oeufs. Null si rien n''a ete produit, jamais zero.';


-- ---------------------------------------------------------------------
-- Droits
--
-- `authenticated` seulement. Ces fonctions lisent avec les droits de
-- l'appelant : sans session, elles ne renverraient rien de toute facon,
-- mais on ne les expose pas a `anon` pour autant.
-- ---------------------------------------------------------------------

grant execute on function public.production_by_period(uuid, public.period_grain, date, date) to authenticated;
grant execute on function public.livestock_by_period(uuid, public.period_grain, date, date) to authenticated;
grant execute on function public.feed_by_period(uuid, public.period_grain, date, date) to authenticated;
grant execute on function public.finance_by_period(uuid, public.period_grain, date, date) to authenticated;
grant execute on function public.production_cost_by_period(uuid, public.period_grain, date, date) to authenticated;
grant execute on function app.period_series(public.period_grain, date, date) to authenticated;
