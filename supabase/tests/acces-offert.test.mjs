// Accès offert : une organisation exemptée n'est jamais restreinte par le
// non-paiement, et personne côté client ne peut poser l'exemption
// (ADR-054, précisions du 11 décembre 2026).
//
// Tout tourne sous un point de sauvegarde annulé.

import { asUser, check, expectEqual, group } from './harness.mjs';
import { ids } from './fixtures.mjs';

const DENIED = '42501';

async function tenter(client, sql, params = []) {
  await client.query('savepoint essai_offert');
  try {
    const result = await client.query(sql, params);
    await client.query('release savepoint essai_offert');
    return { ok: true, rows: result.rows };
  } catch (error) {
    await client.query('rollback to savepoint essai_offert');
    await client.query('release savepoint essai_offert');
    return { ok: false, code: error.code, rows: [] };
  }
}

async function echue(client, org) {
  await client.query('delete from public.subscriptions where organization_id = $1', [org]);
  await client.query(
    `insert into public.subscriptions
       (organization_id, plan_id, status, current_period_start, current_period_end, provider)
     select $1, p.id, 'trialing', now() - interval '2 months',
            now() - interval '1 month', 'manual'
       from public.plans p where p.code = 'standard'`,
    [org],
  );
}

const verrou = async (client, org) =>
  (await client.query('select app.organization_write_locked($1) as v', [org])).rows[0].v;

export async function run(client) {
  await client.query('savepoint suite_acces_offert');

  await echue(client, ids.orgA);
  await echue(client, ids.orgB);
  await client.query('delete from public.billing_exemptions');

  // ===================================================================
  group('Accès offert : le verrou lève pour l’organisation exemptée seule');
  // ===================================================================

  expectEqual('A échue : verrouillée', await verrou(client, ids.orgA), true);
  expectEqual('B échue : verrouillée', await verrou(client, ids.orgB), true);

  await client.query(
    `insert into public.billing_exemptions (organization_id, reason) values ($1, 'test')`,
    [ids.orgB],
  );

  expectEqual('B exemptée : plus de verrou', await verrou(client, ids.orgB), false);
  expectEqual('A, non exemptée : inchangée', await verrou(client, ids.orgA), true);

  const accesB = await asUser(client, ids.bManager, () =>
    tenter(client, 'select public.has_active_access($1) as v', [ids.orgB]),
  );
  expectEqual('has_active_access suit : B', accesB.rows[0]?.v, true);
  const accesA = await asUser(client, ids.aManager, () =>
    tenter(client, 'select public.has_active_access($1) as v', [ids.orgA]),
  );
  expectEqual('has_active_access suit : A reste fermée', accesA.rows[0]?.v, false);

  const vuB = await asUser(client, ids.bManager, () =>
    tenter(client, 'select public.organization_billing_exempt() as v'),
  );
  const vuA = await asUser(client, ids.aManager, () =>
    tenter(client, 'select public.organization_billing_exempt() as v'),
  );
  expectEqual('l’application lit l’exemption : B', vuB.rows[0]?.v, true);
  expectEqual('l’application lit l’exemption : A', vuA.rows[0]?.v, false);

  // ===================================================================
  group('Accès offert : aucun client ne pose ni ne lit l’exemption');
  // ===================================================================

  for (const [libelle, userId, sql, params] of [
    ['un responsable ne l’insère pas', ids.aManager,
      `insert into public.billing_exemptions (organization_id, reason) values ($1, 'x')`, [ids.orgA]],
    ['un responsable ne la retire pas', ids.bManager,
      'delete from public.billing_exemptions where organization_id = $1', [ids.orgB]],
    ['un responsable ne la modifie pas', ids.bManager,
      `update public.billing_exemptions set reason = 'x' where organization_id = $1`, [ids.orgB]],
    ['un responsable ne la lit pas', ids.bManager,
      'select * from public.billing_exemptions', []],
    ['l’équipe plateforme ne l’insère pas non plus', ids.platform,
      `insert into public.billing_exemptions (organization_id, reason) values ($1, 'x')`, [ids.orgA]],
  ]) {
    const r = await asUser(client, userId, () => tenter(client, sql, params));
    check(libelle, !r.ok && r.code === DENIED, r.code);
  }

  expectEqual('A n’a pas été exemptée', await verrou(client, ids.orgA), true);

  // ===================================================================
  group('Accès offert : trace et tableau de bord');
  // ===================================================================

  const trace = await client.query(
    `select count(*)::int as n from public.audit_log
      where entity_type = 'billing_exemptions' and organization_id = $1`,
    [ids.orgB],
  );
  check('la pose est dans le journal d’audit', trace.rows[0].n >= 1, `${trace.rows[0].n}`);

  const tableau = await asUser(client, ids.platform, () =>
    tenter(client, 'select public.platform_dashboard() as v'),
  );
  const abonnements = tableau.rows[0]?.v?.subscriptions ?? {};
  check('le tableau de bord compte l’accès offert', abonnements.exempt >= 1, JSON.stringify(abonnements));

  await client.query('rollback to savepoint suite_acces_offert');
  await client.query('release savepoint suite_acces_offert');
}
