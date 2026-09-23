// Les blocs de gestes (ADR-027).
//
// Le responsable attribue a chaque membre, lui compris, des blocs de
// gestes. Trois choses doivent tenir : chaque bloc ouvre ses gestes et
// ceux-la seulement ; un responsable sans bloc ne saisit rien ; seul un
// responsable change les blocs.

import { asUser, check, expectEqual, group } from './harness.mjs';
import { ids } from './fixtures.mjs';

async function attempt(client, sql, params = []) {
  await client.query('savepoint blocs_try');
  try {
    const result = await client.query(sql, params);
    await client.query('rollback to savepoint blocs_try');
    await client.query('release savepoint blocs_try');
    return { ok: true, rowCount: result.rowCount };
  } catch (error) {
    await client.query('rollback to savepoint blocs_try');
    await client.query('release savepoint blocs_try');
    return { ok: false, rowCount: 0, code: error.code };
  }
}

/** Les gestes eprouves, et le bloc qui doit les ouvrir. */
function gestes(jourLibre) {
  return [
    ['collection', 'collecte',
      `insert into public.egg_collections
         (organization_id, farm_id, collection_date, trays, operation_id)
       values ($1, $2, $3::date, 20, gen_random_uuid())`,
      [ids.orgA, ids.farmA1, jourLibre]],
    ['collection', 'mortalite',
      `insert into public.livestock_events
         (organization_id, farm_id, category, event_type, quantity,
          occurred_on, operation_id)
       values ($1, $2, 'layer', 'mortality', 1, current_date,
               gen_random_uuid())`,
      [ids.orgA, ids.farmA1]],
    ['collection', 'mise en ponte',
      `select public.record_laying_start($1, 1, current_date,
                                         gen_random_uuid())`,
      [ids.farmA1]],
    ['inventory', 'sortie d aliment',
      `insert into public.inventory_movements
         (organization_id, farm_id, item_id, movement_type, quantity,
          occurred_on, operation_id)
       values ($1, $2, $3, 'consumption', 10, current_date,
               gen_random_uuid())`,
      [ids.orgA, ids.farmA1, ids.itemA1]],
    ['sales', 'vente',
      `insert into public.sales
         (organization_id, farm_id, sale_type, quantity, unit, unit_price,
          currency, occurred_on, operation_id)
       values ($1, $2, 'eggs', 10, 'alveole', 30000, 'GNF', current_date,
               gen_random_uuid())`,
      [ids.orgA, ids.farmA1]],
    ['expenses', 'depense',
      `insert into public.expenses
         (organization_id, farm_id, category, amount, currency,
          incurred_on, operation_id)
       values ($1, $2, 'other', 1000, 'GNF', current_date,
               gen_random_uuid())`,
      [ids.orgA, ids.farmA1]],
  ];
}

const BLOCS = ['collection', 'inventory', 'sales', 'expenses'];

async function poser(client, userId, duties) {
  await client.query(
    `update public.organization_members
        set duties = $2::public.member_duty[]
      where organization_id = $1 and user_id = $3`,
    [ids.orgA, duties, userId],
  );
}

const blocsDe = async (client, userId) =>
  (
    await client.query(
      `select duties::text[] as d from public.organization_members
        where organization_id = $1 and user_id = $2`,
      [ids.orgA, userId],
    )
  ).rows[0]?.d;

export async function run(client) {
  group('Les blocs de gestes (ADR-027)');

  // Un jour du mois courant sans collecte : un refus pour doublon ne doit
  // pas passer pour un refus de droit, et un mois revolu peut avoir ete
  // cloture par une suite precedente.
  const libre = await client.query(
    `select d::date::text as jour
       from generate_series(date_trunc('month', current_date), current_date,
                            interval '1 day') d
      where not exists (
        select 1 from public.egg_collections c
         where c.farm_id = $1 and c.collection_date = d::date)
      order by d desc limit 1`,
    [ids.farmA1],
  );
  const GESTES = gestes(libre.rows[0].jour);

  // Des poussins, sans quoi la mise en ponte serait refusee pour la
  // quantite et non pour le droit.
  await client.query(
    `insert into public.livestock_events
       (organization_id, farm_id, category, event_type, quantity,
        occurred_on, operation_id)
     values ($1, $2, 'chick', 'arrival', 5, current_date - 30,
             gen_random_uuid())`,
    [ids.orgA, ids.farmA1],
  );

  expectEqual(
    'un gestionnaire garde les quatre blocs',
    (await blocsDe(client, ids.aOperator)).join(','),
    BLOCS.join(','),
  );
  expectEqual('un responsable n en a aucun', (await blocsDe(client, ids.aManager)).join(','), '');

  await asUser(client, ids.aManager, async () => {
    for (const [, geste, sql, params] of GESTES) {
      const r = await attempt(client, sql, params);
      expectEqual(`sans bloc, le responsable ne fait pas : ${geste}`, r.code, '42501');
    }
  });

  // --- Chaque bloc, seul -------------------------------------------------
  await client.query('savepoint blocs_isoles');
  for (const bloc of [...BLOCS, null]) {
    await poser(client, ids.aOperator2, bloc ? [bloc] : []);
    await asUser(client, ids.aOperator2, async () => {
      for (const [attendu, geste, sql, params] of GESTES) {
        const r = await attempt(client, sql, params);
        const doit = attendu === bloc;
        check(
          `${bloc ?? 'aucun bloc'} : ${doit ? 'fait' : 'ne fait pas'} ${geste}`,
          doit ? r.ok : r.code === '42501',
          r.ok ? 'accepte' : `refuse avec ${r.code}`,
        );
      }
    });
  }
  await client.query('rollback to savepoint blocs_isoles');
  await client.query('release savepoint blocs_isoles');

  // --- Qui attribue ------------------------------------------------------
  await asUser(client, ids.aOperator, async () => {
    const r = await attempt(
      client,
      `select public.set_member_duties($1, array['collection']::public.member_duty[])`,
      [ids.aOperator],
    );
    expectEqual('un gestionnaire ne change pas ses propres blocs', r.code, '42501');
  });

  await asUser(client, ids.platform, async () => {
    const r = await attempt(
      client,
      `update public.organization_members set duties = '{}'
        where organization_id = $1 and user_id = $2`,
      [ids.orgA, ids.aOperator],
    );
    expectEqual('l equipe plateforme ne touche pas aux blocs', r.code, '42501');
  });

  await asUser(client, ids.bManager, async () => {
    const r = await attempt(
      client,
      `select public.set_member_duties($1, '{}')`,
      [ids.aOperator],
    );
    expectEqual('un responsable ne touche pas a une autre organisation', r.code, '42501');
  });

  // Le responsable s'attribue la collecte : l'eleveur qui travaille seul.
  await asUser(client, ids.aManager, async () => {
    const rendu = await client.query(
      `select public.set_member_duties($1,
         array['sales', 'collection', 'collection']::public.member_duty[])::text[] as d`,
      [ids.aManager],
    );
    expectEqual(
      'les blocs sont rendus sans doublon, dans l ordre du type',
      rendu.rows[0].d.join(','),
      'collection,sales',
    );

    for (const [attendu, geste, sql, params] of GESTES) {
      if (attendu !== 'collection') continue;
      const r = await attempt(client, sql, params);
      check(`avec le bloc Collecte, le responsable fait : ${geste}`, r.ok, `refuse avec ${r.code}`);
    }

    const ctx = await client.query('select public.current_user_context() as c');
    expectEqual('le contexte porte les blocs', ctx.rows[0].c.duties.join(','), 'collection,sales');
    expectEqual('le role reste celui de responsable', ctx.rows[0].c.role, 'farm_manager');
  });

  const trace = await client.query(
    `select count(*)::int as n from public.audit_log
      where entity_type = 'organization_members'
        and action = 'permission_change'
        and actor_user_id = $1
        and after_data -> 'duties' ? 'collection'`,
    [ids.aManager],
  );
  check('le changement de blocs laisse une trace permission_change', trace.rows[0].n >= 1);

  // --- L'invitation porte les blocs --------------------------------------
  await asUser(client, ids.aManager, async () => {
    const parDefaut = await client.query(
      `select public.create_invitation('blocs-defaut@test.invalid',
         'farm_operator', $1) as r`,
      [ids.farmA1],
    );
    expectEqual(
      'une invitation de gestionnaire sans precision porte les quatre blocs',
      parDefaut.rows[0].r.duties.join(','),
      BLOCS.join(','),
    );

    const choisis = await client.query(
      `select public.create_invitation('blocs-choisis@test.invalid',
         'farm_operator', $1, p_duties => array['sales']::public.member_duty[]) as r`,
      [ids.farmA1],
    );
    expectEqual(
      'une invitation porte les blocs choisis',
      choisis.rows[0].r.duties.join(','),
      'sales',
    );
  });

  await poser(client, ids.aManager, []);
  expectEqual('le responsable est rendu sans bloc', (await blocsDe(client, ids.aManager)).join(','), '');
}
