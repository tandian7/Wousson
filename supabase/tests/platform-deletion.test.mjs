// Suppression definitive d'une ferme ou d'une organisation.
//
// LE PLUS DESTRUCTIF DU PRODUIT. Ces deux fonctions effacent des annees de
// saisies sans retour possible. Ce fichier verifie les trois choses qui
// empechent une catastrophe :
//
//   1. aucun role client ne peut les appeler ;
//   2. le nom doit etre confirme exactement ;
//   3. la trace d'audit survit a la suppression.
//
// Plus une quatrieme, moins spectaculaire mais tout aussi couteuse : que
// la suppression ABOUTISSE quand elle est legitime. Les enfants d'une
// ferme sont en `on delete restrict` ; un ordre de purge incomplet
// laisserait l'administrateur devant une erreur PostgreSQL illisible.

import {
  asUser,
  check,
  expectEqual,
  group,
} from './harness.mjs';
import { ids } from './fixtures.mjs';

const DENIED = '42501';
const REFUSED = '22023';

async function callOrCode(client, sql, params = []) {
  await client.query('savepoint call');
  try {
    const result = await client.query(sql, params);
    await client.query('release savepoint call');
    return { ok: true, value: result.rows[0] };
  } catch (error) {
    await client.query('rollback to savepoint call');
    await client.query('release savepoint call');
    return { ok: false, code: error.code, message: error.message };
  }
}

export async function run(client) {
  // ===================================================================
  group('Suppression definitive : reservee a l equipe plateforme');
  // ===================================================================

  const clients = [
    ['un responsable', ids.aManager],
    ['un gestionnaire', ids.aOperator],
    ['un agent terrain', ids.aAgent],
  ];

  for (const [label, userId] of clients) {
    await asUser(client, userId, async () => {
      const farm = await callOrCode(
        client,
        'select public.delete_farm($1, $2) as v',
        [ids.farmA1, 'Ferme A1'],
      );
      check(
        `${label} ne supprime aucune ferme`,
        !farm.ok && farm.code === DENIED,
        `attendu ${DENIED}, obtenu ${farm.code ?? 'succes'}`,
      );

      const org = await callOrCode(
        client,
        'select public.delete_organization($1, $2) as v',
        [ids.orgA, 'Organisation A'],
      );
      check(
        `${label} ne supprime aucune organisation`,
        !org.ok && org.code === DENIED,
        `attendu ${DENIED}, obtenu ${org.code ?? 'succes'}`,
      );
    });
  }

  // ===================================================================
  group('Le nom doit etre confirme');
  // ===================================================================

  await asUser(client, ids.platform, async () => {
    const wrong = await callOrCode(
      client,
      'select public.delete_farm($1, $2) as v',
      [ids.farmA1, 'un nom qui n est pas le bon'],
    );
    check(
      'un nom qui ne correspond pas arrete la suppression',
      !wrong.ok && wrong.code === REFUSED,
      `attendu ${REFUSED}, obtenu ${wrong.code ?? 'succes'}`,
    );

    const empty = await callOrCode(
      client,
      'select public.delete_farm($1, $2) as v',
      [ids.farmA1, ''],
    );
    check(
      'un nom vide ne suffit pas',
      !empty.ok && empty.code === REFUSED,
      `attendu ${REFUSED}, obtenu ${empty.code ?? 'succes'}`,
    );

    const missing = await callOrCode(
      client,
      'select public.delete_farm($1, $2) as v',
      ['00000000-0000-0000-0000-000000000000', 'peu importe'],
    );
    check(
      'une ferme inexistante est refusee, pas ignoree',
      !missing.ok && missing.code === REFUSED,
      `attendu ${REFUSED}, obtenu ${missing.code ?? 'succes'}`,
    );
  });
  // ===================================================================
  group('Une ferme chargee se supprime entierement');
  // ===================================================================

  // COMPTE HORS SESSION, et c'est indispensable : un platform_admin ne lit
  // aucune donnee metier (ADR-004). Compter sous son identite renverrait
  // zero avant comme apres, et l'assertion ne prouverait rien.
  const before = await client.query(
    `select
       (select count(*) from public.sales where farm_id = $1)            as sales,
       (select count(*) from public.expenses where farm_id = $1)         as expenses,
       (select count(*) from public.egg_collections where farm_id = $1)  as collections,
       (select count(*) from public.livestock_events where farm_id = $1) as events,
       (select count(*) from public.inventory_items where farm_id = $1)  as items,
       (select name from public.farms where id = $1)                     as name`,
    [ids.farmA1],
  );
  const farm = before.rows[0];

  check(
    'la ferme de test porte bien des donnees',
    Number(farm.sales) + Number(farm.expenses) + Number(farm.collections) > 0,
    'sans donnees, ce test ne prouverait pas que la purge fonctionne',
  );

  await asUser(client, ids.platform, async () => {
    const done = await callOrCode(
      client,
      'select public.delete_farm($1, $2) as v',
      [ids.farmA1, farm.name],
    );
    check(
      'la ferme est supprimee malgre ses enregistrements',
      done.ok,
      done.message ?? '',
    );
  });

  const after = await client.query(
    `select
       (select count(*) from public.farms where id = $1)                    as farms,
       (select count(*) from public.sales where farm_id = $1)               as sales,
       (select count(*) from public.expenses where farm_id = $1)            as expenses,
       (select count(*) from public.egg_collections where farm_id = $1)     as collections,
       (select count(*) from public.livestock_events where farm_id = $1)    as events,
       (select count(*) from public.inventory_items where farm_id = $1)     as items,
       (select count(*) from public.inventory_movements where farm_id = $1) as movements`,
    [ids.farmA1],
  );

  for (const [key, value] of Object.entries(after.rows[0])) {
    expectEqual(`plus aucun enregistrement : ${key}`, Number(value), 0);
  }

  // ===================================================================
  group('La trace survit a ce qu elle decrit');
  // ===================================================================

  const trace = await client.query(
    `select action, entity_type, is_platform_actor, farm_id,
            before_data->>'name' as name
       from public.audit_log
      where entity_type = 'farm' and entity_id = $1
      order by id desc
      limit 1`,
    [ids.farmA1],
  );

  check(
    'la suppression de la ferme est journalisee',
    trace.rows.length === 1,
    'aucune entree d audit apres la suppression',
  );

  if (trace.rows.length === 1) {
    const entry = trace.rows[0];
    expectEqual('action journalisee', entry.action, 'delete');
    expectEqual('acteur plateforme', entry.is_platform_actor, true);
    check(
      'le nom de la ferme disparue reste lisible',
      typeof entry.name === 'string' && entry.name.length > 0,
      'la trace ne dit pas ce qui a ete supprime',
    );
    check(
      'la trace garde la ferme, qui n existe plus',
      entry.farm_id === ids.farmA1,
      'farm_id perdu : la trace ne se rattache plus a rien',
    );
  }

  // ===================================================================
  group('Une organisation emporte ses fermes et ses membres');
  // ===================================================================

  const orgBefore = await client.query(
    `select name,
            (select count(*) from public.farms where organization_id = $1) as farms,
            (select count(*) from public.organization_members
              where organization_id = $1) as members
       from public.organizations where id = $1`,
    [ids.orgB],
  );
  const org = orgBefore.rows[0];

  check(
    'l organisation de test porte bien une ferme et des membres',
    Number(org.farms) > 0 && Number(org.members) > 0,
    'sans contenu, la cascade ne serait pas eprouvee',
  );

  await asUser(client, ids.platform, async () => {
    const done = await callOrCode(
      client,
      'select public.delete_organization($1, $2) as v',
      [ids.orgB, org.name],
    );
    check('l organisation est supprimee', done.ok, done.message ?? '');
  });

  const orgAfter = await client.query(
    `select
       (select count(*) from public.organizations where id = $1)             as orgs,
       (select count(*) from public.farms where organization_id = $1)        as farms,
       (select count(*) from public.organization_members
         where organization_id = $1)                                         as members,
       (select count(*) from public.invitations where organization_id = $1)  as invitations,
       (select count(*) from public.subscriptions where organization_id = $1) as subscriptions`,
    [ids.orgB],
  );

  for (const [key, value] of Object.entries(orgAfter.rows[0])) {
    expectEqual(`plus rien sous l organisation : ${key}`, Number(value), 0);
  }

  // LES COMPTES NE SONT PAS SUPPRIMES. Seule l'appartenance disparait : la
  // personne peut etre reinvitee ailleurs, et ses saisies passees dans
  // d'autres organisations restent attribuables.
  const account = await client.query(
    'select count(*) as n from auth.users where id = $1',
    [ids.bManager],
  );
  expectEqual(
    'le compte du responsable existe toujours',
    Number(account.rows[0].n),
    1,
  );
}
