// Annuler une vente annule ses reglements (ADR-059).
//
// Recette du 12 decembre 2026 : une reforme vendue comptant ne s'annulait
// pas, l'application n'offrant aucun moyen de contre-passer son reglement.
// Tout se joue dans une ferme creee ici et annulee a la fin.

import { asUser, check, expectEqual, group } from './harness.mjs';
import { ids } from './fixtures.mjs';

const FERME = 'a0000000-0000-4000-8000-000000fec059';

async function tenter(client, sql, params = []) {
  await client.query('savepoint vente_try');
  try {
    const result = await client.query(sql, params);
    await client.query('release savepoint vente_try');
    return { ok: true, rows: result.rows };
  } catch (error) {
    await client.query('rollback to savepoint vente_try');
    await client.query('release savepoint vente_try');
    return { ok: false, rows: [], code: error.code, message: error.message };
  }
}

const one = async (client, sql, params = []) =>
  (await client.query(sql, params)).rows[0];

export async function run(client) {
  await client.query('savepoint annuler_vente');
  try {
    await parcours(client);
  } finally {
    await client.query('rollback to savepoint annuler_vente');
    await client.query('release savepoint annuler_vente');
  }
}

async function parcours(client) {
  const { j } = await one(client,
    `select (now() at time zone o.timezone)::date::text as j
       from public.organizations o where o.id = $1`, [ids.orgA]);
  const jour = (decalage) => `date '${j}' - ${decalage}`;

  await client.query(
    `insert into public.farms (id, organization_id, name) values ($1, $2, 'Ferme vente')`,
    [FERME, ids.orgA]);
  await client.query(
    `insert into public.farm_members (organization_id, farm_id, user_id)
     values ($1, $2, $3)`, [ids.orgA, FERME, ids.aOperator]);
  await client.query(
    `insert into public.livestock_events
       (organization_id, farm_id, category, event_type, quantity,
        occurred_on, is_initial, operation_id)
     values ($1, $2, 'layer', 'arrival', 100, ${jour(40)}, true, gen_random_uuid())`,
    [ids.orgA, FERME]);

  const pondeuses = async () => (await one(client,
    `select public.farm_population_at($1, ${jour(0)}, 'layer') as n`, [FERME])).n;
  const annuler = (user, vente) => asUser(client, user, () => tenter(client,
    `select public.cancel_sale($1) as r`, [vente]));
  const statuts = async (vente) => one(client,
    `select s.status::text as vente,
            (select string_agg(p.status::text, ',' order by p.created_at)
               from public.payments p where p.sale_id = s.id) as reglements
       from public.sales s where s.id = $1`, [vente]);

  // ===================================================================
  group('ADR-059 : annuler une vente payee annule ses reglements');
  // ===================================================================

  const vente = await asUser(client, ids.aOperator, () => tenter(client,
    `select public.record_sale(
       p_farm_id => $1, p_sale_type => 'cull_hens', p_quantity => 2,
       p_unit => 'poule', p_unit_price => 25000, p_occurred_on => ${jour(1)},
       p_operation_id => gen_random_uuid(), p_customer_name => 'Client vente',
       p_culled_count => 2, p_paid_amount => 50000) as r`, [FERME]));
  check('une reforme de 2 poules vendue payee', vente.ok, vente.message ?? '');
  const venteId = vente.rows[0]?.r.sale_id;
  expectEqual('elle sort 2 pondeuses', await pondeuses(), 98);

  const etranger = await annuler(ids.bManager, venteId);
  expectEqual('une autre organisation est refusee', etranger.code, '42501');
  const sansBloc = await annuler(ids.aManager, venteId);
  expectEqual('un responsable sans le bloc Ventes est refuse', sansBloc.code, '42501');
  expectEqual('et rien n a bouge', (await statuts(venteId)).vente, 'confirmed');

  const avantAudit = (await one(client,
    `select count(*)::int as n from public.audit_log
      where entity_id = $1 or entity_id in (select id from public.payments where sale_id = $1)`,
    [venteId])).n;

  const premiere = await annuler(ids.aOperator, venteId);
  check('le gestionnaire l annule', premiere.ok, premiere.message ?? '');
  expectEqual('un reglement annule avec elle',
    premiere.rows[0]?.r.cancelled_payments, 1);
  const apres = await statuts(venteId);
  expectEqual('la vente est annulee', apres.vente, 'cancelled');
  expectEqual('son reglement aussi', apres.reglements, 'cancelled');
  expectEqual('les 2 poules reviennent au cheptel', await pondeuses(), 100);

  const lecture = await asUser(client, ids.aOperator, () => one(client,
    `select coalesce(sum(sales), 0)::numeric as ventes,
            coalesce(sum(collected), 0)::numeric as encaisse
       from public.finance_by_period($1, 'day', ${jour(1)}, ${jour(1)})`, [FERME]));
  expectEqual('le chiffre d affaires ne la compte plus', Number(lecture.ventes), 0);
  expectEqual('les encaissements non plus', Number(lecture.encaisse), 0);
  const creance = await asUser(client, ids.aOperator, () => one(client,
    `select count(*)::int as n from public.sale_balances where sale_id = $1`, [venteId]));
  expectEqual('elle sort des creances', creance.n, 0);

  const traces = (await one(client,
    `select count(*)::int as n from public.audit_log
      where entity_id = $1 or entity_id in (select id from public.payments where sale_id = $1)`,
    [venteId])).n;
  expectEqual('deux traces : la vente et son reglement', traces - avantAudit, 2);

  const seconde = await annuler(ids.aOperator, venteId);
  check('un second appel passe', seconde.ok, seconde.message ?? '');
  expectEqual('et dit que c etait deja fait', seconde.rows[0]?.r.already_cancelled, true);
  expectEqual('sans rien reecrire', (await one(client,
    `select count(*)::int as n from public.audit_log
      where entity_id = $1 or entity_id in (select id from public.payments where sale_id = $1)`,
    [venteId])).n - avantAudit, 2);
  expectEqual('sans rendre deux fois les poules', await pondeuses(), 100);

  // ===================================================================
  group('ADR-059 : retablir une vente ne retablit pas ses reglements');
  // ===================================================================

  const retablie = await asUser(client, ids.aOperator, () => tenter(client,
    `update public.sales set status = 'confirmed' where id = $1`, [venteId]));
  check('la vente se retablit', retablie.ok, retablie.message ?? '');
  expectEqual('le reglement reste annule', (await statuts(venteId)).reglements, 'cancelled');
  const due = await asUser(client, ids.aOperator, () => one(client,
    `select outstanding_amount::numeric as reste from public.sale_balances where sale_id = $1`,
    [venteId]));
  expectEqual('elle redevient due en entier', Number(due?.reste), 50000);
  expectEqual('les poules ressortent', await pondeuses(), 98);

  // ===================================================================
  group('ADR-059 : une vente d un mois clos ne s annule pas');
  // ===================================================================

  const { mois } = await one(client,
    `select (date_trunc('month', date '${j}') - interval '1 month')::date::text as mois`);
  const ancienne = await one(client,
    `insert into public.sales
       (organization_id, farm_id, sale_type, quantity, unit, unit_price, currency,
        status, occurred_on, customer_name, operation_id)
     values ($1, $2, 'other', 1, 'sac', 10000, 'GNF', 'confirmed', date '${mois}' + 4,
             'Client ancien', gen_random_uuid()) returning id`, [ids.orgA, FERME]);
  await client.query(
    `insert into public.payments
       (organization_id, sale_id, amount, currency, method, paid_on, operation_id)
     values ($1, $2, 10000, 'GNF', 'cash', date '${mois}' + 4, gen_random_uuid())`,
    [ids.orgA, ancienne.id]);
  await client.query(
    `insert into public.period_closures (organization_id, farm_id, period_month)
     values ($1, $2, date '${mois}')`, [ids.orgA, FERME]);

  const close = await annuler(ids.aOperator, ancienne.id);
  expectEqual('le mois clos refuse', close.code, '22023');
  check('et le dit', /cl[oô]tur/i.test(close.message ?? ''), close.message ?? '');
  const intacte = await statuts(ancienne.id);
  expectEqual('la vente reste confirmee', intacte.vente, 'confirmed');
  expectEqual('son reglement aussi', intacte.reglements, 'confirmed');
}
