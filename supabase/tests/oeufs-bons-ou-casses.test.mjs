// Un œuf est bon ou cassé (ADR-053).
//
// La colonne `dirty` reste en base jusqu'à la seconde migration : une valeur
// envoyée par l'ancienne version de l'application ne doit plus rien changer.

import { asUser, check, expectEqual, group } from './harness.mjs';
import { ids } from './fixtures.mjs';

const FERME = 'a0000000-0000-4000-8000-0000000000f3';

export async function run(client) {
  await client.query('savepoint oeufs_bons');
  try {
    await parcours(client);
  } finally {
    await client.query('rollback to savepoint oeufs_bons');
    await client.query('release savepoint oeufs_bons');
  }
}

async function parcours(client) {
  // ===================================================================
  group('Œufs : un œuf est bon ou cassé (ADR-053)');
  // ===================================================================

  const { j } = (await client.query(
    `select ((now() at time zone o.timezone)::date - 1)::text as j
       from public.organizations o where o.id = $1`, [ids.orgA])).rows[0];

  await client.query(
    `insert into public.farms (id, organization_id, name) values ($1, $2, 'Ferme Œufs bons')`,
    [FERME, ids.orgA]);
  await client.query(
    `insert into public.farm_members (organization_id, farm_id, user_id) values ($1, $2, $3)`,
    [ids.orgA, FERME, ids.aOperator]);

  // 90 œufs, 6 cassés, et 10 « sales » envoyés par l'ancienne version.
  await client.query(
    `insert into public.egg_collections
       (organization_id, farm_id, collection_date, trays, units, broken, dirty, operation_id)
     values ($1, $2, $3::date, 3, 0, 6, 10, gen_random_uuid())`,
    [ids.orgA, FERME, j]);

  const stock = await asUser(client, ids.aOperator, () =>
    client.query(`select public.egg_stock($1, $2::date) as n`, [FERME, j]));
  expectEqual('le stock ne retranche que les cassés : 90 - 6', stock.rows[0].n, 84);

  const periode = await asUser(client, ids.aOperator, () =>
    client.query(
      `select * from public.production_by_period($1, 'day', $2::date, $2::date)`,
      [FERME, j]));
  const ligne = periode.rows[0] ?? {};
  expectEqual('le suivi par période rend les cassés', Number(ligne.broken), 6);
  check('et plus aucun œuf sale', !('dirty' in ligne), Object.keys(ligne).join(','));
}
