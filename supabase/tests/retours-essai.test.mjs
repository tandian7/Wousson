// Retours de l'essai du 18 novembre 2026.
//
// Chaque groupe correspond à un défaut constaté sur un vrai compte :
// alertes d'une ancienne organisation, collectes réclamées avant les
// pondeuses, stock bas qui ne partait pas, nom d'une autre personne,
// seconde ferme introuvable, fiche entreprise verrouillée, réforme vendue
// sans quitter le cheptel, coût de l'alvéole suivant la caisse, taux de
// ponte recalculé par une mise en ponte du même jour.
//
// Tout se joue dans deux fermes créées ici et annulées à la fin.

import { asUser, check, expectEqual, group } from './harness.mjs';
import { ids } from './fixtures.mjs';

const FERME_X = 'a0000000-0000-4000-8000-0000000000e7';
const FERME_Y = 'a0000000-0000-4000-8000-0000000000e8';
const NEUF = 'e0000000-0000-4000-8000-00000000ee19';

async function tenter(client, sql, params = []) {
  await client.query('savepoint essai_try');
  try {
    const result = await client.query(sql, params);
    await client.query('release savepoint essai_try');
    return { ok: true, rows: result.rows };
  } catch (error) {
    await client.query('rollback to savepoint essai_try');
    await client.query('release savepoint essai_try');
    return { ok: false, rows: [], code: error.code, message: error.message };
  }
}

const one = async (client, sql, params = []) =>
  (await client.query(sql, params)).rows[0];

const refresh = (client) => client.query('select public.refresh_notifications()');

export async function run(client) {
  await client.query('savepoint retours_essai');
  try {
    await parcours(client);
  } finally {
    await client.query('rollback to savepoint retours_essai');
    await client.query('release savepoint retours_essai');
  }
}

async function parcours(client) {
  const { j } = await one(client,
    `select (now() at time zone o.timezone)::date::text as j
       from public.organizations o where o.id = $1`, [ids.orgA]);
  const jour = (decalage) => `date '${j}' - ${decalage}`;

  // Deux fermes : X porte 100 pondeuses depuis avant-hier, Y sert au taux.
  await client.query(
    `insert into public.farms (id, organization_id, name) values
       ($1, $3, 'Ferme Essai X'), ($2, $3, 'Ferme Essai Y')`,
    [FERME_X, FERME_Y, ids.orgA]);
  for (const ferme of [FERME_X, FERME_Y]) {
    await client.query(
      `insert into public.farm_members (organization_id, farm_id, user_id)
       values ($1, $2, $3)`, [ids.orgA, ferme, ids.aOperator]);
  }
  await client.query(
    `insert into public.livestock_events
       (organization_id, farm_id, category, event_type, quantity,
        occurred_on, is_initial, operation_id)
     values ($1, $2, 'layer', 'arrival', 100, ${jour(2)}, true, gen_random_uuid())`,
    [ids.orgA, FERME_X]);

  // ===================================================================
  group('Essai : une collecte n est reclamee que les jours avec pondeuses');
  // ===================================================================

  await asUser(client, ids.aOperator, () => refresh(client));
  const collectes = (await client.query(
    `select occurred_on::text as d, title, body from public.notifications
      where user_id = $1 and subject_id = $2 and kind = 'collection_missing'
      order by occurred_on`, [ids.aOperator, FERME_X])).rows;
  expectEqual('deux jours reclames : avant-hier et hier', collectes.length, 2);
  check('aucun jour avant l arrivage',
    collectes.every((n) => n.d >= collectes[0].d), collectes.map((n) => n.d).join(', '));
  expectEqual('le titre porte son accent',
    collectes[0]?.title, 'Collecte non saisie à Ferme Essai X');
  check('le texte porte ses accents et son apostrophe',
    collectes[0]?.body.startsWith('Aucune collecte n’a été enregistrée pour la journée du'),
    collectes[0]?.body);

  await client.query(
    `insert into public.egg_collections
       (organization_id, farm_id, collection_date, trays, units, operation_id)
     values ($1, $2, ${jour(1)}, 30, 0, gen_random_uuid())`, [ids.orgA, FERME_X]);
  await asUser(client, ids.aOperator, () => refresh(client));
  const restantes = await one(client,
    `select count(*)::int as n from public.notifications
      where user_id = $1 and subject_id = $2 and kind = 'collection_missing'`,
    [ids.aOperator, FERME_X]);
  expectEqual('la collecte saisie efface son alerte', restantes.n, 1);

  // ===================================================================
  group('Essai : un stock reapprovisionne perd son alerte');
  // ===================================================================

  const article = await one(client,
    `insert into public.inventory_items
       (organization_id, farm_id, name, category, unit, reorder_threshold)
     values ($1, $2, 'Plateaux essai', 'packaging', 'unite', 1000) returning id`,
    [ids.orgA, FERME_X]);
  const entrer = (quantite) => client.query(
    `insert into public.inventory_movements
       (organization_id, farm_id, item_id, movement_type, quantity,
        occurred_on, operation_id)
     values ($1, $2, $3, 'purchase', $4, ${jour(1)}, gen_random_uuid())`,
    [ids.orgA, FERME_X, article.id, quantite]);

  await entrer(1250.5);
  await client.query(`update public.inventory_items set reorder_threshold = 1500 where id = $1`, [article.id]);
  await asUser(client, ids.aOperator, () => refresh(client));
  const bas = await one(client,
    `select body from public.notifications
      where user_id = $1 and subject_id = $2 and kind = 'inventory_low'`,
    [ids.aOperator, article.id]);
  expectEqual('le chiffre s ecrit a la francaise',
    bas?.body, `Il reste 1${' '}250,5 unite sur un seuil de 1${' '}500 unite à Ferme Essai X.`);

  await entrer(100);
  await asUser(client, ids.aOperator, () => refresh(client));
  const encore = await one(client,
    `select body from public.notifications
      where user_id = $1 and subject_id = $2 and kind = 'inventory_low'`,
    [ids.aOperator, article.id]);
  expectEqual('toujours bas : l alerte porte le chiffre du moment',
    encore?.body, `Il reste 1${' '}350,5 unite sur un seuil de 1${' '}500 unite à Ferme Essai X.`);

  await entrer(500);
  await asUser(client, ids.aOperator, () => refresh(client));
  const partie = await one(client,
    `select count(*)::int as n from public.notifications
      where user_id = $1 and subject_id = $2 and kind = 'inventory_low'`,
    [ids.aOperator, article.id]);
  expectEqual('au-dessus du seuil, l alerte disparait', partie.n, 0);

  // ===================================================================
  group('Essai : une alerte ne survit pas au depart de son destinataire');
  // ===================================================================

  // Une alerte d'une organisation dont il n'est pas membre : ce que
  // l'essai a vu, avec Tandian Badiar.
  await client.query(
    `insert into public.notifications
       (organization_id, farm_id, user_id, kind, subject_id, occurred_on, title, body)
     values ($1, $2, $3, 'collection_missing', $2, ${jour(3)}, 'Collecte non saisie à Ferme Labe', 'x')`,
    [ids.orgB, ids.farmB1, ids.aOperator]);
  const etrangeres = await asUser(client, ids.aOperator, () => client.query(
    `select 1 from public.notifications where organization_id = $1`, [ids.orgB]));
  expectEqual('une alerte d une autre organisation ne se lit pas',
    etrangeres.rowCount, 0);
  const siennes = await asUser(client, ids.aOperator, () => client.query(
    `select 1 from public.notifications where organization_id = $1`, [ids.orgA]));
  check('les siennes se lisent toujours', siennes.rowCount > 0, `${siennes.rowCount}`);

  await client.query(
    `delete from public.organization_members
      where user_id = $1 and organization_id = $2`, [ids.aOperator, ids.orgA]);
  const apresDepart = await one(client,
    `select count(*)::int as n from public.notifications
      where user_id = $1 and organization_id = $2`, [ids.aOperator, ids.orgA]);
  expectEqual('le depart efface sa boite de cette organisation', apresDepart.n, 0);
  await client.query(
    `insert into public.organization_members
       (organization_id, user_id, role, status, duties)
     values ($1, $2, 'farm_operator', 'active', enum_range(null::public.member_duty))`,
    [ids.orgA, ids.aOperator]);

  // ===================================================================
  group('Essai : creer son organisation confirme son nom');
  // ===================================================================

  await client.query(
    `insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at)
     values ($1, '00000000-0000-0000-0000-000000000000', 'authenticated',
             'authenticated', 'revenant@test.invalid', now())`, [NEUF]);
  await client.query(`update public.profiles set full_name = 'Ancien Nom' where id = $1`, [NEUF]);
  await asUser(client, NEUF, async () => {
    await client.query('select public.accept_legal_documents()');
    const vide = await tenter(client,
      `select public.create_own_organization('Org', 'Ferme', gen_random_uuid(), null, '  ')`);
    expectEqual('un nom vide est refuse', vide.code, '22023');
    const cree = await tenter(client,
      `select public.create_own_organization('Org revenant', 'Ferme revenant',
         gen_random_uuid(), null, ' Aïssatou Diallo ') as r`);
    check('l organisation est creee', cree.ok, cree.message ?? '');
  });
  const profil = await one(client, `select full_name from public.profiles where id = $1`, [NEUF]);
  expectEqual('le profil porte le nom confirme', profil.full_name, 'Aïssatou Diallo');

  // ===================================================================
  group('Essai : le responsable ouvre une ferme (ADR-042)');
  // ===================================================================

  const OP = 'f0000000-0000-4000-8000-0000000fa4e1';
  const ouvrir = (nom, op = 'gen_random_uuid()', org = ids.orgA) => tenter(client,
    `select public.create_farm($1, $2, ${op}) as r`, [org, nom]);

  await asUser(client, ids.aManager, async () => {
    const premiere = await ouvrir('Ferme de Dubréka', `'${OP}'`);
    check('le responsable ouvre une ferme', premiere.ok && premiere.rows[0].r.created,
      premiere.message ?? '');
    const rejeu = await ouvrir('Ferme de Dubréka', `'${OP}'`);
    expectEqual('le rejeu rend la meme ferme',
      rejeu.rows[0]?.r.farm_id, premiere.rows[0]?.r.farm_id);
    expectEqual('sans en creer une seconde', rejeu.rows[0]?.r.created, false);
    const doublon = await ouvrir('ferme de dubréka');
    expectEqual('un nom deja pris est refuse', doublon.code, '23505');
    const visible = await client.query(`select 1 from public.farms where id = $1`,
      [premiere.rows[0]?.r.farm_id]);
    expectEqual('il la voit aussitot', visible.rowCount, 1);
    const ailleurs = await ouvrir('Intrus', 'gen_random_uuid()', ids.orgB);
    expectEqual('pas dans une autre organisation', ailleurs.code, '42501');
  });
  await asUser(client, ids.aOperator, async () => {
    const gestionnaire = await ouvrir('Ferme du gestionnaire');
    expectEqual('le gestionnaire n ouvre pas de ferme', gestionnaire.code, '42501');
  });

  // ===================================================================
  group('Essai : le responsable tient sa fiche entreprise (ADR-043)');
  // ===================================================================

  const fiche = (email = 'contact@ferme.test') => tenter(client,
    `select public.update_legal_identity('Ferme Alpha SARL', 'SARL', '123456789',
       'GN.TCC.2026.B.00001', 'Réel simplifié', 'Kipé, Conakry', '+224 620 00 00 00', $1)`,
    [email]);

  await asUser(client, ids.aOperator, async () => {
    expectEqual('le gestionnaire ne touche pas a la fiche', (await fiche()).code, '42501');
  });
  await asUser(client, ids.aManager, async () => {
    expectEqual('une adresse mal formee est refusee',
      (await fiche('pas-une-adresse')).code, '22023');
    const ok = await fiche();
    check('le responsable remplit sa fiche', ok.ok, ok.message ?? '');
  });
  const org = await one(client,
    `select legal_name, tax_id, trade_register, address from public.organizations where id = $1`,
    [ids.orgA]);
  expectEqual('la raison sociale est enregistree', org.legal_name, 'Ferme Alpha SARL');
  expectEqual('le NIF aussi', org.tax_id, '123456789');
  const trace = await one(client,
    `select count(*)::int as n from public.audit_log
      where entity_type = 'organizations' and entity_id = $1
        and actor_user_id = $2 and action = 'update'`, [ids.orgA, ids.aManager]);
  check('le changement est journalise', trace.n >= 1, `${trace.n}`);

  // ===================================================================
  group('Essai : la vente de reforme sort les betes du cheptel (ADR-044)');
  // ===================================================================

  const pondeuses = async () => (await one(client,
    `select public.farm_population_at($1, ${jour(0)}, 'layer') as n`, [FERME_X])).n;
  expectEqual('100 pondeuses avant la vente', await pondeuses(), 100);

  const vente = await asUser(client, ids.aOperator, () => tenter(client,
    `insert into public.sales
       (organization_id, farm_id, sale_type, quantity, unit, unit_price, currency,
        status, occurred_on, culled_count, operation_id)
     values ($1, $2, 'cull_hens', 5, 'poule', 50000, 'GNF', 'confirmed',
             ${jour(1)}, 5, gen_random_uuid())
     returning id, culling_event_id`, [ids.orgA, FERME_X]));
  check('la vente de reforme est acceptee', vente.ok, vente.message ?? '');
  check('elle porte son evenement de reforme', vente.rows[0]?.culling_event_id != null);
  expectEqual('5 poules vendues, 95 restent', await pondeuses(), 95);

  const venteId = vente.rows[0]?.id;
  await asUser(client, ids.aOperator, () => tenter(client,
    `update public.sales set culled_count = 8, quantity = 8 where id = $1`, [venteId]));
  expectEqual('corriger la vente corrige la reforme', await pondeuses(), 92);

  await asUser(client, ids.aOperator, () => tenter(client,
    `update public.sales set status = 'cancelled' where id = $1`, [venteId]));
  expectEqual('annuler la vente rend les betes', await pondeuses(), 100);
  await asUser(client, ids.aOperator, () => tenter(client,
    `update public.sales set status = 'confirmed' where id = $1`, [venteId]));
  expectEqual('la retablir les ressort', await pondeuses(), 92);

  const forge = await asUser(client, ids.aOperator, () => tenter(client,
    `update public.sales set culling_event_id = null where id = $1 returning culling_event_id`,
    [venteId]));
  check('le lien ne se defait pas depuis le client', forge.rows[0]?.culling_event_id != null);

  const tropDeBetes = await asUser(client, ids.aOperator, () => tenter(client,
    `insert into public.sales
       (organization_id, farm_id, sale_type, quantity, unit, unit_price, currency,
        status, occurred_on, culled_count, operation_id)
     values ($1, $2, 'cull_hens', 500, 'poule', 1000, 'GNF', 'confirmed',
             ${jour(1)}, 500, gen_random_uuid())`, [ids.orgA, FERME_X]));
  expectEqual('plus de betes que l effectif : refuse', tropDeBetes.code, '23514');
  check('et le message le dit', /pondeuses passerait/.test(tropDeBetes.message ?? ''),
    tropDeBetes.message ?? '');

  const oeufsAvecBetes = await asUser(client, ids.aOperator, () => tenter(client,
    `insert into public.sales
       (organization_id, farm_id, sale_type, quantity, unit, unit_price, currency,
        status, occurred_on, culled_count, operation_id)
     values ($1, $2, 'eggs', 1, 'alveole', 1000, 'GNF', 'confirmed',
             ${jour(1)}, 3, gen_random_uuid())`, [ids.orgA, FERME_X]));
  expectEqual('une vente d oeufs ne sort pas de betes', oeufsAvecBetes.code, '23514');

  // ===================================================================
  group('Essai : le cout de l alveole suit la consommation (ADR-045)');
  // ===================================================================

  const aliment = await one(client,
    `insert into public.inventory_items
       (organization_id, farm_id, name, category, unit, livestock_category,
        daily_ration_per_hen)
     values ($1, $2, 'Aliment essai', 'feed', 'kg', 'layer', 0.12) returning id`,
    [ids.orgA, FERME_X]);
  await client.query(
    `insert into public.inventory_movements
       (organization_id, farm_id, item_id, movement_type, quantity, occurred_on,
        unit_cost, currency, is_opening, operation_id)
     values ($1, $2, $3, 'adjustment_in', 100, ${jour(2)}, 5000, 'GNF', true,
             gen_random_uuid())`, [ids.orgA, FERME_X, aliment.id]);

  const achat = await asUser(client, ids.aOperator, () => tenter(client,
    `select public.record_feed_purchase(
       p_farm_id => $1, p_item_id => $2, p_amount => 1200000,
       p_incurred_on => ${jour(1)}, p_package_count => 200, p_package_unit => 'kg',
       p_operation_id => gen_random_uuid()) as r`, [FERME_X, aliment.id]));
  check('l achat de 200 kg entre en stock', achat.ok, achat.message ?? '');

  await client.query(
    `insert into public.inventory_movements
       (organization_id, farm_id, item_id, movement_type, quantity, occurred_on,
        destination, operation_id)
     values ($1, $2, $3, 'consumption', 60, ${jour(1)}, 'layer', gen_random_uuid())`,
    [ids.orgA, FERME_X, aliment.id]);
  await client.query(
    `insert into public.expenses
       (organization_id, farm_id, category, amount, currency, status, incurred_on,
        operation_id)
     values ($1, $2, 'energy', 30000, 'GNF', 'confirmed', ${jour(1)}, gen_random_uuid())`,
    [ids.orgA, FERME_X]);

  const cout = await asUser(client, ids.aManager, () => one(client,
    `select * from public.production_cost_by_period($1, 'day', ${jour(1)}, ${jour(1)})
      where currency = 'GNF'`, [FERME_X]));

  // 100 kg a 5 000 et 200 kg a 6 000 : 5 666,67 le kilo ; 60 kg sortis.
  expectEqual('la caisse compte l achat', Number(cout.expenses), 1230000);
  expectEqual('l achat d aliment est isole', Number(cout.feed_purchases), 1200000);
  expectEqual('l aliment consomme est valorise au cout moyen',
    Number(cout.feed_cost), 340000);
  expectEqual('les autres depenses restent', Number(cout.other_costs), 30000);
  expectEqual('le cout de production ne compte pas l achat',
    Number(cout.production_cost), 370000);
  expectEqual('30 alveoles produites', Number(cout.trays_produced), 30);
  expectEqual('soit 12 333,33 par alveole', Number(cout.cost_per_tray), 12333.33);
  expectEqual('la marge d exploitation retire le cout, pas la caisse',
    Number(cout.operating_margin), Number(cout.sales) - 370000);

  // ===================================================================
  // Recette du 12 decembre 2026 : la regle du lendemain (20261119160000)
  // donnait deux taux pour un meme jour. Les pondeuses d'un jour comptent
  // tous les evenements de ce jour, mise en ponte comprise.
  group('Recette : une mise en ponte compte le jour meme');
  // ===================================================================

  await client.query(
    `insert into public.livestock_events
       (organization_id, farm_id, category, event_type, quantity,
        occurred_on, is_initial, operation_id)
     values ($1, $2, 'layer', 'arrival', 100, ${jour(3)}, true, gen_random_uuid()),
            ($1, $2, 'chick', 'arrival', 50, ${jour(3)}, true, gen_random_uuid())`,
    [ids.orgA, FERME_Y]);
  await client.query(
    `insert into public.egg_collections
       (organization_id, farm_id, collection_date, trays, units, operation_id)
     values ($1, $2, ${jour(1)}, 3, 0, gen_random_uuid())`, [ids.orgA, FERME_Y]);

  const taux = async () => one(client,
    `select hens_present, laying_rate_percent::numeric as rate
       from public.daily_laying_rates where farm_id = $1`, [FERME_Y]);
  expectEqual('90 oeufs pour 100 pondeuses : 90 %', Number((await taux()).rate), 90);

  await client.query(
    `with g as (select gen_random_uuid() as id)
     insert into public.livestock_events
       (organization_id, farm_id, category, event_type, quantity, occurred_on,
        transfer_group_id, operation_id)
     select $1::uuid, $2::uuid, 'chick'::public.livestock_category, 'laying_start_out'::public.flock_event_type, 50, ${jour(1)}, g.id, gen_random_uuid() from g
     union all
     select $1::uuid, $2::uuid, 'layer'::public.livestock_category, 'laying_start_in'::public.flock_event_type, 50, ${jour(1)}, g.id, gen_random_uuid() from g`,
    [ids.orgA, FERME_Y]);

  const apres = await taux();
  expectEqual('les betes mises en ponte le jour meme comptent',
    Number(apres.hens_present), 150);
  expectEqual('90 oeufs pour 150 pondeuses : 60 %', Number(apres.rate), 60);

  const periode = await asUser(client, ids.aManager, () => one(client,
    `select laying_rate_percent::numeric as rate
       from public.production_by_period($1, 'day', ${jour(1)}, ${jour(1)})`, [FERME_Y]));
  expectEqual('la lecture par periode suit la meme regle', Number(periode.rate), 60);

  const effectif = await one(client,
    `select public.layers_counted_on($1, ${jour(1)}) as n,
            public.farm_population_at($1, ${jour(1)}, 'layer') as present`, [FERME_Y]);
  expectEqual('une seule definition : l effectif de pondeuses du jour',
    effectif.n, effectif.present);
  // ===================================================================
  group('Essai : on ne vend pas plus d oeufs qu il n en a ete ramasse (ADR-046)');
  // ===================================================================

  const vendreOeufs = (alveoles, decalage, unite = 'alveole') =>
    asUser(client, ids.aOperator, () => tenter(client,
      `insert into public.sales
         (organization_id, farm_id, sale_type, quantity, unit, unit_price,
          currency, status, occurred_on, operation_id)
       values ($1, $2, 'eggs', $3, $4, 40000, 'GNF', 'confirmed',
               ${jour(decalage)}, gen_random_uuid())`,
      [ids.orgA, FERME_Y, alveoles, unite]));

  // Ferme Y : une seule collecte, hier, de 90 oeufs.
  check('2 alveoles sur 3 ramassees : acceptee', (await vendreOeufs(2, 1)).ok);
  const deTrop = await vendreOeufs(2, 1);
  expectEqual('2 de plus depasseraient le stock : refusee', deTrop.code, '23514');
  check('le message donne le stock et la demande',
    /30 œufs disponibles .* la vente en demande 60/.test(deTrop.message ?? ''),
    deTrop.message ?? '');
  expectEqual('avant la collecte, aucun oeuf a vendre',
    (await vendreOeufs(1, 2)).code, '23514');
  check('une vente au kilo ne se convertit pas, et passe',
    (await vendreOeufs(5, 1, 'kg')).ok);
  const stockOeufs = await asUser(client, ids.aOperator, () => one(client,
    `select public.egg_stock($1, ${jour(1)}) as n`, [FERME_Y]));
  expectEqual('le stock d oeufs se lit : 30', stockOeufs.n, 30);
  const stockAilleurs = await asUser(client, ids.bManager, () => tenter(client,
    `select public.egg_stock($1, ${jour(1)})`, [FERME_Y]));
  expectEqual('pas celui d une autre organisation', stockAilleurs.code, '42501');

  // ===================================================================
  group('Essai : la collecte deduit la ration (ADR-047)');
  // ===================================================================

  const rations = [];
  for (const [nom, ration, stock] of [['Ponte essai', 0.1, 50], ['Complement essai', 1, 5]]) {
    const article = await one(client,
      `insert into public.inventory_items
         (organization_id, farm_id, name, category, unit, livestock_category,
          daily_ration_per_hen)
       values ($1, $2, $3, 'feed', 'kg', 'layer', $4) returning id`,
      [ids.orgA, FERME_Y, nom, ration]);
    await client.query(
      `insert into public.inventory_movements
         (organization_id, farm_id, item_id, movement_type, quantity,
          occurred_on, is_opening, operation_id)
       values ($1, $2, $3, 'adjustment_in', $4, ${jour(3)}, true, gen_random_uuid())`,
      [ids.orgA, FERME_Y, article.id, stock]);
    rations.push(article.id);
  }

  const collecte = await asUser(client, ids.aOperator, () => tenter(client,
    `insert into public.egg_collections
       (organization_id, farm_id, collection_date, trays, units, operation_id)
     values ($1, $2, ${jour(2)}, 3, 0, gen_random_uuid())`, [ids.orgA, FERME_Y]));
  check('la collecte est enregistree', collecte.ok, collecte.message ?? '');

  const sortie = async (item, decalage) => (await client.query(
    `select quantity::numeric as q, source::text as source, notes
       from public.inventory_movements
      where item_id = $1 and movement_type = 'consumption'
        and occurred_on = ${jour(decalage)}`, [item])).rows;

  const ponte = await sortie(rations[0], 2);
  expectEqual('0,1 kg x 100 pondeuses : 10 kg sortis', Number(ponte[0]?.q), 10);
  expectEqual('marques automatiques', ponte[0]?.source, 'auto_feed_ratio');
  const complement = await sortie(rations[1], 2);
  expectEqual('limitee au stock : 5 kg au lieu de 100', Number(complement[0]?.q), 5);
  check('et la note le dit', /limitée au stock/.test(complement[0]?.notes ?? ''),
    complement[0]?.notes ?? '');

  await client.query(
    `insert into public.inventory_movements
       (organization_id, farm_id, item_id, movement_type, quantity,
        occurred_on, destination, operation_id)
     values ($1, $2, $3, 'consumption', 7, ${jour(0)}, 'layer', gen_random_uuid())`,
    [ids.orgA, FERME_Y, rations[0]]);
  await asUser(client, ids.aOperator, () => tenter(client,
    `insert into public.egg_collections
       (organization_id, farm_id, collection_date, trays, units, operation_id)
     values ($1, $2, ${jour(0)}, 3, 0, gen_random_uuid())`, [ids.orgA, FERME_Y]));
  const deja = await sortie(rations[0], 0);
  expectEqual('une consommation deja saisie n est pas doublee', deja.length, 1);
  expectEqual('elle reste celle saisie', Number(deja[0]?.q), 7);
  expectEqual('un stock vide ne sort rien',
    (await sortie(rations[1], 0)).length, 0);
}
