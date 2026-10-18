// Une collecte ou une mortalite s'efface, et le journal le garde (ADR-028).
//
// Chaque cas pose ses propres lignes : les suites suivantes lisent les
// fixtures, on ne les efface pas.

import { asUser, check, expectEqual, group } from './harness.mjs';
import { ids } from './fixtures.mjs';

const DENIED = '42501';

async function essai(client, sql, params = []) {
  await client.query('savepoint effacement');
  try {
    const result = await client.query(sql, params);
    await client.query('release savepoint effacement');
    return { ok: true, count: result.rowCount };
  } catch (error) {
    await client.query('rollback to savepoint effacement');
    await client.query('release savepoint effacement');
    return { ok: false, code: error.code, message: error.message };
  }
}

/// Execute `fn`, puis annule tout ce qu'il a ecrit.
async function puisAnnuler(client, fn) {
  await client.query('savepoint parenthese');
  try {
    return await fn();
  } finally {
    await client.query('rollback to savepoint parenthese');
    await client.query('release savepoint parenthese');
  }
}

async function collecte(client, jour, farm = ids.farmA1, org = ids.orgA) {
  const r = await client.query(
    `insert into public.egg_collections
       (organization_id, farm_id, collection_date, trays, units, operation_id)
     values ($1, $2, $3, 12, 4, gen_random_uuid())
     returning id`,
    [org, farm, jour],
  );
  return r.rows[0].id;
}

async function evenement(client, type, jour, quantite = 5) {
  const r = await client.query(
    `insert into public.livestock_events
       (organization_id, farm_id, category, event_type, quantity,
        occurred_on, is_initial, operation_id)
     values ($1, $2, 'layer', $3::public.flock_event_type, $4, $5, false,
             gen_random_uuid())
     returning id`,
    [ids.orgA, ids.farmA1, type, quantite, jour],
  );
  return r.rows[0].id;
}

const existe = async (client, table, id) =>
  (await client.query(`select 1 from public.${table} where id = $1`, [id]))
    .rowCount === 1;

const effacer = (client, table, id) =>
  essai(client, `delete from public.${table} where id = $1`, [id]);

export async function run(client) {
  // ===================================================================
  group('Effacement : le bloc Collecte efface collecte et mortalite');
  // ===================================================================

  const c1 = await collecte(client, '2024-05-03');
  const r1 = await asUser(client, ids.aOperator, () =>
    effacer(client, 'egg_collections', c1),
  );
  check('la collecte est effacee', r1.ok && r1.count === 1, JSON.stringify(r1));
  check('elle n existe plus', !(await existe(client, 'egg_collections', c1)));

  const trace = await client.query(
    `select actor_user_id, action::text, before_data
       from public.audit_log
      where entity_type = 'egg_collections' and entity_id = $1`,
    [c1],
  );
  expectEqual('une ligne d audit', trace.rowCount, 1);
  expectEqual('qui a efface', trace.rows[0]?.actor_user_id, ids.aOperator);
  expectEqual('l action est delete', trace.rows[0]?.action, 'delete');
  expectEqual(
    'le contenu efface est garde',
    trace.rows[0]?.before_data?.trays,
    12,
  );

  const m1 = await evenement(client, 'mortality', '2024-05-04');
  const r2 = await asUser(client, ids.aOperator, () =>
    effacer(client, 'livestock_events', m1),
  );
  check('la mortalite est effacee', r2.ok && r2.count === 1, JSON.stringify(r2));

  // ===================================================================
  group('Effacement : le responsable efface sans le bloc');
  // ===================================================================

  const duties = await client.query(
    `select duties::text[] as d from public.organization_members
      where organization_id = $1 and user_id = $2`,
    [ids.orgA, ids.aManager],
  );
  check(
    'le responsable des fixtures n a pas le bloc Collecte',
    !(duties.rows[0]?.d ?? []).includes('collection'),
  );

  const c2 = await collecte(client, '2024-05-05');
  const r3 = await asUser(client, ids.aManager, () =>
    effacer(client, 'egg_collections', c2),
  );
  check('le responsable efface une collecte', r3.ok && r3.count === 1);

  const m2 = await evenement(client, 'mortality', '2024-05-05');
  const r4 = await asUser(client, ids.aManager, () =>
    effacer(client, 'livestock_events', m2),
  );
  check('le responsable efface une mortalite', r4.ok && r4.count === 1);

  // ===================================================================
  group('Effacement : ce qui ne s efface pas');
  // ===================================================================

  // Un refus RLS sur un delete ne leve rien : il touche zero ligne.
  // L'arrivage s'efface depuis l'ADR-037 : voir arrivage.test.mjs.
  const reforme = await evenement(client, 'culling', '2024-05-06', 50);
  const r5 = await asUser(client, ids.aOperator, () =>
    effacer(client, 'livestock_events', reforme),
  );
  check(
    'une reforme ne s efface pas',
    r5.count === 0 && (await existe(client, 'livestock_events', reforme)),
  );

  await puisAnnuler(client, async () => {
    await client.query(
      `update public.organization_members
          set duties = array_remove(duties, 'collection')
        where organization_id = $1 and user_id = $2`,
      [ids.orgA, ids.aOperator2],
    );
    const c = await collecte(client, '2024-05-07');
    const r = await asUser(client, ids.aOperator2, () =>
      effacer(client, 'egg_collections', c),
    );
    check(
      'un gestionnaire sans le bloc Collecte n efface pas',
      r.count === 0 && (await existe(client, 'egg_collections', c)),
    );
  });

  const c3 = await collecte(client, '2024-05-08');
  const r6 = await asUser(client, ids.bManager, () =>
    effacer(client, 'egg_collections', c3),
  );
  check(
    'une autre organisation n efface pas',
    r6.count === 0 && (await existe(client, 'egg_collections', c3)),
  );

  // ===================================================================
  group('Effacement : mois clos et abonnement echu');
  // ===================================================================

  await puisAnnuler(client, async () => {
    const c = await collecte(client, '2024-06-02');
    const m = await evenement(client, 'mortality', '2024-06-02');
    await client.query(
      `insert into public.period_closures
         (organization_id, farm_id, period_month)
       values ($1, $2, date '2024-06-01')`,
      [ids.orgA, ids.farmA1],
    );

    const rc = await asUser(client, ids.aOperator, () =>
      effacer(client, 'egg_collections', c),
    );
    check(
      'une collecte d un mois clos ne s efface pas',
      !rc.ok && (await existe(client, 'egg_collections', c)),
      rc.message ?? 'acceptee',
    );

    const rm = await asUser(client, ids.aOperator, () =>
      effacer(client, 'livestock_events', m),
    );
    check(
      'une mortalite d un mois clos ne s efface pas',
      !rm.ok && (await existe(client, 'livestock_events', m)),
      rm.message ?? 'acceptee',
    );
  });

  await puisAnnuler(client, async () => {
    const c = await collecte(client, '2024-05-09');
    await client.query(
      `insert into public.subscriptions
         (organization_id, plan_id, status, current_period_start,
          current_period_end, provider)
       select $1, p.id, 'expired', now() - interval '2 months',
              now() - interval '1 day', 'manual'
         from public.plans p where p.code = 'standard'
       on conflict (organization_id) do update
         set status = excluded.status,
             current_period_end = excluded.current_period_end`,
      [ids.orgA],
    );

    const r = await asUser(client, ids.aOperator, () =>
      effacer(client, 'egg_collections', c),
    );
    check(
      'un abonnement echu suspend aussi l effacement',
      !r.ok && r.code === DENIED,
      r.code ?? 'acceptee',
    );
  });

  // ===================================================================
  group('Total des depenses : meme regle que finance_by_period');
  // ===================================================================

  await asUser(client, ids.aManager, async () => {
    const totals = await client.query(
      `select currency::text, amount from public.expense_totals($1, $2, $3)`,
      [ids.farmA1, '2026-02-01', '2026-02-28'],
    );
    const finance = await client.query(
      `select currency::text, expenses from public.finance_by_period(
         $1, 'month', $2, $3)`,
      [ids.farmA1, '2026-02-01', '2026-02-28'],
    );

    const gnf = totals.rows.find((r) => r.currency === 'GNF');
    const ref = finance.rows.find((r) => r.currency === 'GNF');
    expectEqual(
      'toutes categories : le total egale celui de finance_by_period',
      Number(gnf?.amount),
      Number(ref?.expenses),
    );

    const parts = await Promise.all(
      ['chick', 'layer', 'shared'].map(async (scope) => {
        const r = await client.query(
          `select amount from public.expense_totals($1, $2, $3, $4)
            where currency = 'GNF'`,
          [ids.farmA1, '2026-02-01', '2026-02-28', scope],
        );
        return Number(r.rows[0]?.amount ?? 0);
      }),
    );
    expectEqual(
      'les trois categories font le total',
      parts.reduce((a, b) => a + b, 0),
      Number(gnf?.amount),
    );

    const inconnu = await client.query(
      `select * from public.expense_totals($1, $2, $3, 'poules')`,
      [ids.farmA1, '2026-02-01', '2026-02-28'],
    );
    expectEqual('une categorie inconnue ne compte rien', inconnu.rowCount, 0);
  });

  await asUser(client, ids.bManager, async () => {
    const r = await client.query(
      `select * from public.expense_totals($1, $2, $3)`,
      [ids.farmA1, '2026-01-01', '2026-12-31'],
    );
    expectEqual('une autre organisation ne lit aucun total', r.rowCount, 0);
  });
}
