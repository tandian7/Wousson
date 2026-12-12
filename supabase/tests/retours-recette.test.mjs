// Retours de la recette du 12 decembre 2026.
//
// Chaque groupe correspond a un defaut constate sur la ferme Nord de
// l'organisation de test : ration laissee par une collecte effacee, ration
// sortie d'un stock vide a sa date, cout par alveole affiche 0,00 sans prix
// connu, sortie manuelle corrigee, refus des ventes sans majuscule.
//
// Tout se joue dans trois fermes creees ici et annulees a la fin.

import { asUser, check, expectEqual, group } from './harness.mjs';
import { ids } from './fixtures.mjs';

const FERME_1 = 'a0000000-0000-4000-8000-000000fec001';
const FERME_2 = 'a0000000-0000-4000-8000-000000fec002';
const FERME_3 = 'a0000000-0000-4000-8000-000000fec003';

async function tenter(client, sql, params = []) {
  await client.query('savepoint recette_try');
  try {
    const result = await client.query(sql, params);
    await client.query('release savepoint recette_try');
    return { ok: true, rows: result.rows };
  } catch (error) {
    await client.query('rollback to savepoint recette_try');
    await client.query('release savepoint recette_try');
    return { ok: false, rows: [], code: error.code, message: error.message };
  }
}

const one = async (client, sql, params = []) =>
  (await client.query(sql, params)).rows[0];

export async function run(client) {
  await client.query('savepoint retours_recette');
  try {
    await parcours(client);
  } finally {
    await client.query('rollback to savepoint retours_recette');
    await client.query('release savepoint retours_recette');
  }
}

async function parcours(client) {
  const { j } = await one(client,
    `select (now() at time zone o.timezone)::date::text as j
       from public.organizations o where o.id = $1`, [ids.orgA]);
  const jour = (decalage) => `date '${j}' - ${decalage}`;

  for (const [ferme, nom] of [[FERME_1, 'Recette 1'], [FERME_2, 'Recette 2'],
                              [FERME_3, 'Recette 3']]) {
    await client.query(
      `insert into public.farms (id, organization_id, name) values ($1, $2, $3)`,
      [ferme, ids.orgA, nom]);
    await client.query(
      `insert into public.farm_members (organization_id, farm_id, user_id)
       values ($1, $2, $3)`, [ids.orgA, ferme, ids.aOperator]);
    await client.query(
      `insert into public.livestock_events
         (organization_id, farm_id, category, event_type, quantity,
          occurred_on, is_initial, operation_id)
       values ($1, $2, 'layer', 'arrival', 100, ${jour(10)}, true, gen_random_uuid())`,
      [ids.orgA, ferme]);
  }

  const article = async (ferme, entree, decalage, prix) => {
    const item = await one(client,
      `insert into public.inventory_items
         (organization_id, farm_id, name, category, unit, livestock_category,
          daily_ration_per_hen)
       values ($1, $2, 'Aliment recette', 'feed', 'kg', 'layer', 0.1) returning id`,
      [ids.orgA, ferme]);
    await client.query(
      `insert into public.inventory_movements
         (organization_id, farm_id, item_id, movement_type, quantity,
          occurred_on, unit_cost, currency, is_opening, operation_id)
       values ($1, $2, $3, 'adjustment_in', $4, ${jour(decalage)}, $5,
               case when $5::numeric is null then null else 'GNF' end,
               true, gen_random_uuid())`,
      [ids.orgA, ferme, item.id, entree, prix]);
    return item.id;
  };

  const collecter = (ferme, decalage) => asUser(client, ids.aOperator, () => tenter(client,
    `insert into public.egg_collections
       (organization_id, farm_id, collection_date, trays, units, operation_id)
     values ($1, $2, ${jour(decalage)}, 3, 0, gen_random_uuid()) returning id`,
    [ids.orgA, ferme]));

  const rations = async (item, decalage) => (await client.query(
    `select id, quantity::numeric as q, notes,
            app.movement_net_effect(id)::numeric as net
       from public.inventory_movements
      where item_id = $1 and source = 'auto_feed_ratio'
        and occurred_on = ${jour(decalage)}
      order by created_at`, [item])).rows;

  const stock = async (item) => Number((await one(client,
    `select coalesce(sum(case when movement_type in ('purchase', 'adjustment_in', 'transfer_in')
                              then quantity else -quantity end), 0)::numeric as s
       from public.inventory_movements where item_id = $1`, [item])).s);

  // ===================================================================
  group('Recette : effacer une collecte rend sa ration (ADR-047, ADR-036)');
  // ===================================================================

  const ponte = await article(FERME_1, 100, 10, 500);
  const premiere = await collecter(FERME_1, 3);
  check('la collecte est enregistree', premiere.ok, premiere.message ?? '');
  const sortie = (await rations(ponte, 3))[0];
  expectEqual('elle sort 10 kg', Number(sortie?.q), 10);
  expectEqual('le stock tombe a 90', await stock(ponte), 90);

  const efface = await asUser(client, ids.aOperator, () => tenter(client,
    `delete from public.egg_collections where id = $1`, [premiere.rows[0].id]));
  check('la collecte s efface', efface.ok, efface.message ?? '');

  const retours = (await client.query(
    `select movement_type::text as type, quantity::numeric as q, notes, created_by
       from public.inventory_movements where reverses_movement_id = $1`,
    [sortie.id])).rows;
  expectEqual('une annulation liee a la ration', retours.length, 1);
  expectEqual('qui fait rentrer ce qui etait sorti', retours[0]?.type, 'adjustment_in');
  expectEqual('les 10 kg', Number(retours[0]?.q), 10);
  check('la note dit pourquoi', /effacée : ration rendue/.test(retours[0]?.notes ?? ''),
    retours[0]?.notes ?? '');
  expectEqual('signee par qui a efface', retours[0]?.created_by, ids.aOperator);
  expectEqual('le stock revient a 100', await stock(ponte), 100);
  check('la sortie d origine reste, barree',
    (await rations(ponte, 3)).length === 1 && Number((await rations(ponte, 3))[0].net) === 0);

  const consomme = await asUser(client, ids.aManager, () => one(client,
    `select consumed::numeric as c
       from public.feed_by_period($1, 'day', ${jour(3)}, ${jour(3)})`, [FERME_1]));
  expectEqual('et ne compte plus comme consommee', Number(consomme.c), 0);

  const ressaisie = await collecter(FERME_1, 3);
  check('la collecte se ressaisit', ressaisie.ok, ressaisie.message ?? '');
  const apres = await rations(ponte, 3);
  expectEqual('et sort de nouveau sa ration', apres.filter((r) => Number(r.net) > 0).length, 1);
  expectEqual('le stock retombe a 90', await stock(ponte), 90);

  const nouvelle = apres.find((r) => Number(r.net) > 0);
  const annule = await asUser(client, ids.aOperator, () => tenter(client,
    `select public.cancel_stock_movement($1, 'Ration rendue a la main', gen_random_uuid())`,
    [nouvelle.id]));
  check('la ration s annule a la main', annule.ok, annule.message ?? '');
  await asUser(client, ids.aOperator, () => tenter(client,
    `delete from public.egg_collections where id = $1`, [ressaisie.rows[0].id]));
  const doubles = await one(client,
    `select count(*)::int as n from public.inventory_movements
      where reverses_movement_id = $1`, [nouvelle.id]);
  expectEqual('une ration deja annulee ne l est pas deux fois', doubles.n, 1);
  expectEqual('le stock reste a 100', await stock(ponte), 100);

  // ===================================================================
  group('Recette : la ration se plafonne au stock de sa date (ADR-047)');
  // ===================================================================

  // Ferme 2 : le seul aliment entre aujourd'hui, la collecte de rattrapage
  // date d'il y a quatre jours.
  const achatDuJour = await article(FERME_2, 100, 0, 450);
  check('rattrapage d un jour sans stock : la collecte passe',
    (await collecter(FERME_2, 4)).ok);
  expectEqual('et rien ne sort d un stock vide a sa date',
    (await rations(achatDuJour, 4)).length, 0);
  check('la collecte du jour passe', (await collecter(FERME_2, 0)).ok);
  expectEqual('et sort sa ration', Number((await rations(achatDuJour, 0))[0]?.q), 10);

  // Ferme 3 : 100 kg depuis dix jours, 95 kg sortis avant-hier, 50 kg
  // rentres hier. Une collecte d'il y a cinq jours ne peut sortir que 5 kg
  // sans rendre le stock d'avant-hier negatif, bien qu'il en reste 55.
  const sansPrix = await article(FERME_3, 100, 10, null);
  await client.query(
    `insert into public.inventory_movements
       (organization_id, farm_id, item_id, movement_type, quantity,
        occurred_on, destination, notes, operation_id)
     values ($1, $2, $3, 'consumption', 95, ${jour(2)}, 'layer', null, gen_random_uuid()),
            ($1, $2, $3, 'adjustment_in', 50, ${jour(1)}, null, 'Retrouve', gen_random_uuid())`,
    [ids.orgA, FERME_3, sansPrix]);
  check('la collecte passe', (await collecter(FERME_3, 5)).ok);
  const limitee = (await rations(sansPrix, 5))[0];
  expectEqual('limitee au point bas qui suit : 5 kg', Number(limitee?.q), 5);
  check('et la note le dit', /limitée au stock/.test(limitee?.notes ?? ''),
    limitee?.notes ?? '');
  const avantHier = await one(client,
    `select coalesce(sum(case when movement_type in ('purchase', 'adjustment_in', 'transfer_in')
                              then quantity else -quantity end), 0)::numeric as s
       from public.inventory_movements
      where item_id = $1 and occurred_on <= ${jour(2)}`, [sansPrix]);
  expectEqual('aucune date ne passe sous zero', Number(avantHier.s), 0);

  // ===================================================================
  group('Recette : un cout par alveole inconnu ne vaut pas zero (ADR-045)');
  // ===================================================================

  for (const [ferme, decalage] of [[FERME_3, 5], [FERME_2, 0]]) {
    await client.query(
      `insert into public.expenses
         (organization_id, farm_id, category, amount, currency, status,
          incurred_on, operation_id)
       values ($1, $2, 'energy', 3000, 'GNF', 'confirmed', ${jour(decalage)},
               gen_random_uuid())`, [ids.orgA, ferme]);
  }
  const coutDe = (ferme, decalage) => asUser(client, ids.aManager, () => one(client,
    `select * from public.production_cost_by_period($1, 'day', ${jour(decalage)}, ${jour(decalage)})
      where currency = 'GNF'`, [ferme]));

  const inconnu = await coutDe(FERME_3, 5);
  expectEqual('5 kg sortis sans prix', Number(inconnu.unvalued_feed), 5);
  expectEqual('le cout par alveole n est pas calcule', inconnu.cost_per_tray, null);
  expectEqual('la marge reste lisible', Number(inconnu.operating_margin), -3000);

  const connu = await coutDe(FERME_2, 0);
  expectEqual('aliment valorise : 10 kg a 450', Number(connu.feed_cost), 4500);
  expectEqual('le cout par alveole se calcule : 7 500 / 3', Number(connu.cost_per_tray), 2500);

  // ===================================================================
  group('Recette : une sortie manuelle se corrige par un mouvement lie (ADR-036)');
  // ===================================================================

  const manuelle = await asUser(client, ids.aOperator, () => tenter(client,
    `insert into public.inventory_movements
       (organization_id, farm_id, item_id, movement_type, quantity,
        occurred_on, destination, operation_id)
     values ($1, $2, $3, 'consumption', 50, ${jour(0)}, 'layer', gen_random_uuid())
     returning id`, [ids.orgA, FERME_2, achatDuJour]));
  check('une sortie manuelle de 50 kg', manuelle.ok, manuelle.message ?? '');

  const hausse = await asUser(client, ids.aOperator, () => tenter(client,
    `insert into public.inventory_movements
       (organization_id, farm_id, item_id, movement_type, quantity,
        occurred_on, notes, operation_id)
     values ($1, $2, $3, 'adjustment_in', 10, ${jour(0)}, 'Inventaire', gen_random_uuid())`,
    [ids.orgA, FERME_2, achatDuJour]));
  check('une correction en hausse separee', hausse.ok, hausse.message ?? '');
  expectEqual('ne change pas la consommation : 60 kg a 450',
    Number((await coutDe(FERME_2, 0)).feed_cost), 27000);

  const corrige = await asUser(client, ids.aOperator, () => tenter(client,
    `select public.correct_stock_movement($1, 40, 'Pesee refaite', gen_random_uuid())`,
    [manuelle.rows[0].id]));
  check('la sortie se corrige de 50 a 40 kg', corrige.ok, corrige.message ?? '');
  expectEqual('la consommation suit : 50 kg a 450',
    Number((await coutDe(FERME_2, 0)).feed_cost), 22500);

  // ===================================================================
  group('Recette : les refus des ventes et des stocks prennent une majuscule');
  // ===================================================================

  const vendre = (montant) => asUser(client, ids.aOperator, () => tenter(client,
    `select public.record_sale(
       p_farm_id => $1, p_sale_type => 'cull_hens', p_quantity => 1,
       p_unit => 'poule', p_unit_price => 50000, p_occurred_on => ${jour(1)},
       p_operation_id => gen_random_uuid(), p_customer_name => 'Client recette',
       p_culled_count => 1, p_paid_amount => $2) as r`, [FERME_1, montant]));

  const payee = await vendre(50000);
  check('une reforme vendue payee', payee.ok, payee.message ?? '');
  const annulerPayee = await asUser(client, ids.aOperator, () => tenter(client,
    `update public.sales set status = 'cancelled' where id = $1`,
    [payee.rows[0].r.sale_id]));
  expectEqual('son annulation est refusee tant que l argent y est rattache',
    annulerPayee.code, '23514');
  check('et le refus commence par une majuscule',
    /^Cette vente porte/.test(annulerPayee.message ?? ''), annulerPayee.message ?? '');

  const credit = await asUser(client, ids.aOperator, () => tenter(client,
    `select public.record_sale(
       p_farm_id => $1, p_sale_type => 'cull_hens', p_quantity => 1,
       p_unit => 'poule', p_unit_price => 50000, p_occurred_on => ${jour(1)},
       p_operation_id => gen_random_uuid(), p_customer_name => 'Client recette',
       p_culled_count => 1)`, [FERME_1]));
  check('une vente a credit sans fiche : le refus commence par une majuscule',
    /^Une vente à crédit/.test(credit.message ?? ''), credit.message ?? '');

  const oeufs = await asUser(client, ids.aOperator, () => tenter(client,
    `insert into public.sales
       (organization_id, farm_id, sale_type, quantity, unit, unit_price,
        currency, status, occurred_on, operation_id)
     values ($1, $2, 'eggs', 100, 'alveole', 40000, 'GNF', 'confirmed',
             ${jour(0)}, gen_random_uuid())`, [ids.orgA, FERME_2]));
  check('stock d oeufs insuffisant : le refus commence par une majuscule',
    /^Stock d’œufs insuffisant/.test(oeufs.message ?? ''), oeufs.message ?? '');
}
