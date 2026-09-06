// Tests d'isolation RLS.
//
// Exigences de `docs/database.md` :
//     utilisateur A vers organisation A  autorise
//     utilisateur A vers organisation B  refuse
//     utilisateur sans permission
//     utilisateur desactive
//     utilisateur supprime
//     utilisateur avec role limite
//
// Chaque table metier est verifiee dans les DEUX sens : l'utilisateur voit
// bien ses propres lignes, et zero ligne de l'autre organisation. Sans le
// premier controle, un test qui compte zero ne prouverait rien.

import { asAnon, asUser, check, expectEqual, expectDenied, group } from './harness.mjs';
import { ids, TENANT_TABLES } from './fixtures.mjs';

const RLS_DENIED = '42501';

/** Compte les lignes visibles d'une organisation donnee. */
async function countFor(client, table, organizationId) {
  const column = table === 'organizations' ? 'id' : 'organization_id';
  const result = await client.query(
    `select count(*)::int as n from public.${table} where ${column} = $1`,
    [organizationId],
  );
  return result.rows[0].n;
}

export async function run(client) {
  // ===================================================================
  group('Isolation entre organisations');
  // ===================================================================

  // Tables que le farm_manager doit voir. Les finances lui sont ouvertes,
  // l'audit aussi.
  const visibleToManager = TENANT_TABLES;

  await asUser(client, ids.aManager, async () => {
    for (const table of visibleToManager) {
      const foreign = await countFor(client, table, ids.orgB);
      check(
        `${table} : le responsable de A ne voit aucune ligne de B`,
        foreign === 0,
        foreign === 0 ? '' : `${foreign} ligne(s) de l'organisation B visibles`,
      );
    }
    for (const table of visibleToManager) {
      const own = await countFor(client, table, ids.orgA);
      check(
        `${table} : le responsable de A voit bien les lignes de A`,
        own > 0,
        own > 0 ? '' : 'aucune ligne visible, le test precedent ne prouve rien',
      );
    }
  });

  await asUser(client, ids.bManager, async () => {
    let leaks = 0;
    for (const table of TENANT_TABLES) {
      leaks += await countFor(client, table, ids.orgA);
    }
    expectEqual(
      'le responsable de B ne voit aucune ligne de A, toutes tables confondues',
      leaks,
      0,
    );
  });

  // ===================================================================
  group('Statuts de compte');
  // ===================================================================

  const blockedUsers = [
    ['suspendu', ids.aSuspended],
    ['desactive', ids.aDisabled],
    ['invite non accepte', ids.aInvited],
  ];

  for (const [label, userId] of blockedUsers) {
    await asUser(client, userId, async () => {
      let visible = 0;
      for (const table of TENANT_TABLES) {
        visible += await countFor(client, table, ids.orgA);
      }
      expectEqual(
        `un membre ${label} ne voit aucune ligne de sa propre organisation`,
        visible,
        0,
      );

      const code = await expectDenied(
        client,
        `insert into public.egg_collections
           (organization_id, farm_id, collection_date, trays, operation_id)
         values ($1, $2, date '2026-03-01', 10, gen_random_uuid())`,
        [ids.orgA, ids.farmA1],
      );
      expectEqual(
        `un membre ${label} ne peut rien ecrire`,
        code,
        RLS_DENIED,
      );
    });
  }

  // ===================================================================
  group('Perimetre ferme');
  // ===================================================================

  await asUser(client, ids.aOperator, async () => {
    const a1 = await client.query(
      `select count(*)::int as n from public.farms where id = $1`,
      [ids.farmA1],
    );
    const a2 = await client.query(
      `select count(*)::int as n from public.farms where id = $1`,
      [ids.farmA2],
    );
    expectEqual(
      'un operateur rattache a la ferme A1 voit la ferme A1',
      a1.rows[0].n,
      1,
    );
    expectEqual(
      "un operateur rattache a A1 ne voit pas A2, meme organisation",
      a2.rows[0].n,
      0,
    );
  });

  await asUser(client, ids.aManager, async () => {
    const all = await client.query(
      `select count(*)::int as n from public.farms
       where id in ($1, $2)`,
      [ids.farmA1, ids.farmA2],
    );
    expectEqual(
      'un responsable voit toutes les fermes de son organisation',
      all.rows[0].n,
      2,
    );
  });

  // ===================================================================
  group('Role limite : agent de terrain');
  // ===================================================================

  await asUser(client, ids.aAgent, async () => {
    const financeTables = ['expenses', 'sales', 'payments', 'attachments'];
    for (const table of financeTables) {
      const n = await countFor(client, table, ids.orgA);
      expectEqual(`un agent de terrain ne lit pas ${table}`, n, 0);
    }

    const collections = await countFor(client, 'egg_collections', ids.orgA);
    check(
      'un agent de terrain lit les collectes de sa ferme',
      collections > 0,
      collections > 0 ? '' : 'aucune collecte visible',
    );

    const events = await countFor(client, 'livestock_events', ids.orgA);
    check(
      'un agent de terrain lit le cheptel de sa ferme',
      events > 0,
      events > 0 ? '' : 'aucun evenement visible',
    );

    // Ecritures autorisees
    await client.query('savepoint agent_writes');
    await client.query(
      `insert into public.egg_collections
         (organization_id, farm_id, collection_date, trays, units,
          operation_id)
       values ($1, $2, date '2026-03-02', 28, 5, gen_random_uuid())`,
      [ids.orgA, ids.farmA1],
    );
    check('un agent de terrain enregistre une collecte', true);

    await client.query(
      `insert into public.livestock_events
         (organization_id, farm_id, event_type, quantity,
          occurred_on, operation_id)
       values ($1, $2, 'mortality', 3, date '2026-03-02',
               gen_random_uuid())`,
      [ids.orgA, ids.farmA1],
    );
    check('un agent de terrain enregistre une mortalite', true);
    await client.query('rollback to savepoint agent_writes');
    await client.query('release savepoint agent_writes');

    // Ecritures refusees
    const culling = await expectDenied(
      client,
      `insert into public.livestock_events
         (organization_id, farm_id, event_type, quantity,
          occurred_on, operation_id)
       values ($1, $2, 'culling', 20, date '2026-03-02',
               gen_random_uuid())`,
      [ids.orgA, ids.farmA1],
    );
    expectEqual(
      'un agent de terrain ne peut pas enregistrer une reforme',
      culling,
      RLS_DENIED,
    );

    const expense = await expectDenied(
      client,
      `insert into public.expenses
         (organization_id, farm_id, category, amount, currency, incurred_on,
          operation_id)
       values ($1, $2, 'feed', 100000, 'GNF', date '2026-03-02',
               gen_random_uuid())`,
      [ids.orgA, ids.farmA1],
    );
    expectEqual(
      'un agent de terrain ne peut pas creer une depense',
      expense,
      RLS_DENIED,
    );

    const purchase = await expectDenied(
      client,
      `insert into public.inventory_movements
         (organization_id, farm_id, item_id, movement_type, quantity,
          occurred_on, operation_id)
       values ($1, $2, $3, 'purchase', 100, date '2026-03-02',
               gen_random_uuid())`,
      [ids.orgA, ids.farmA1, ids.itemA1],
    );
    expectEqual(
      'un agent de terrain ne peut pas enregistrer une entree de stock',
      purchase,
      RLS_DENIED,
    );

    await client.query('savepoint agent_out');
    await client.query(
      `insert into public.inventory_movements
         (organization_id, farm_id, item_id, movement_type, quantity,
          occurred_on, operation_id)
       values ($1, $2, $3, 'consumption', 24, date '2026-03-02',
               gen_random_uuid())`,
      [ids.orgA, ids.farmA1, ids.itemA1],
    );
    check('un agent de terrain enregistre une sortie de stock', true);
    await client.query('rollback to savepoint agent_out');
    await client.query('release savepoint agent_out');

    const member = await expectDenied(
      client,
      `insert into public.organization_members
         (organization_id, user_id, role, status)
       values ($1, $2, 'farm_manager', 'active')`,
      [ids.orgA, ids.platform],
    );
    expectEqual(
      'un agent de terrain ne peut pas s ajouter de collegue',
      member,
      RLS_DENIED,
    );
  });

  // ===================================================================
  group('Role limite : gestionnaire de ferme');
  // ===================================================================

  await asUser(client, ids.aOperator, async () => {
    const expenses = await countFor(client, 'expenses', ids.orgA);
    check(
      'un gestionnaire lit les depenses de sa ferme',
      expenses > 0,
      expenses > 0 ? '' : 'aucune depense visible',
    );

    const farm = await expectDenied(
      client,
      `insert into public.farms (organization_id, name)
       values ($1, 'Ferme creee par un operateur')`,
      [ids.orgA],
    );
    expectEqual(
      'un gestionnaire ne peut pas creer une ferme',
      farm,
      RLS_DENIED,
    );

    const invite = await expectDenied(
      client,
      `insert into public.invitations
         (organization_id, farm_id, email, role, token_hash, expires_at)
       values ($1, $2, 'x@test.invalid', 'field_agent', 'h-test',
               now() + interval '7 days')`,
      [ids.orgA, ids.farmA1],
    );
    expectEqual(
      'un gestionnaire ne peut pas inviter un utilisateur',
      invite,
      RLS_DENIED,
    );

    const invitationsVisible = await countFor(client, 'invitations', ids.orgA);
    expectEqual(
      'un gestionnaire ne lit pas les invitations',
      invitationsVisible,
      0,
    );

    const auditVisible = await countFor(client, 'audit_log', ids.orgA);
    expectEqual("un gestionnaire ne lit pas le journal d'audit", auditVisible, 0);
  });

  // ===================================================================
  group('Ecriture inter-organisations');
  // ===================================================================

  await asUser(client, ids.aManager, async () => {
    const cross = await expectDenied(
      client,
      `insert into public.farms (organization_id, name)
       values ($1, 'Ferme injectee chez le voisin')`,
      [ids.orgB],
    );
    expectEqual(
      "le responsable de A ne peut pas creer une ferme chez B",
      cross,
      RLS_DENIED,
    );

    const update = await client.query(
      `update public.farms set name = 'PIRATE' where organization_id = $1`,
      [ids.orgB],
    );
    expectEqual(
      'une mise a jour visant B ne touche aucune ligne',
      update.rowCount,
      0,
    );

    const del = await client.query(
      `delete from public.farm_members where organization_id = $1`,
      [ids.orgB],
    );
    expectEqual(
      'une suppression visant B ne touche aucune ligne',
      del.rowCount,
      0,
    );
  });

  // ===================================================================
  group('Immuabilite');
  // ===================================================================

  // Sous l'identite du GESTIONNAIRE : depuis la separation des roles, lui
  // seul tient les ecritures financieres. Ce groupe verifie l'immuabilite
  // -- un evenement ne se corrige pas, une contre-passee non plus -- et il
  // lui faut donc une identite qui aurait le droit d'ecrire. Le tester
  // avec un role qui n'a de toute facon pas ce droit ne prouverait rien.
  await asUser(client, ids.aOperator, async () => {
    const eventUpdate = await client.query(
      `update public.livestock_events set quantity = 999 where id = $1`,
      [ids.eventA1],
    );
    expectEqual(
      'un evenement de cheptel ne peut pas etre modifie',
      eventUpdate.rowCount,
      0,
    );

    const eventDelete = await client.query(
      `delete from public.livestock_events where id = $1`,
      [ids.eventA1],
    );
    expectEqual(
      'un evenement de cheptel ne peut pas etre supprime',
      eventDelete.rowCount,
      0,
    );

    // LA CONFIRMATION NE FIGE PLUS (ADR-016). C'est la cloture du mois qui
    // fige, et aucun mois de la ferme A1 n'est clos. Le detail de la
    // nouvelle regle vit dans `cloture-mensuelle.test.mjs` ; ce qui compte
    // ici est que l'ancienne immuabilite ait bien disparu.
    await client.query('savepoint confirmed_update');
    const confirmed = await client.query(
      `update public.expenses set amount = 1 where id = $1`,
      [ids.expenseConfirmed],
    );
    expectEqual(
      'une depense confirmee se corrige tant que son mois est ouvert',
      confirmed.rowCount,
      1,
    );
    await client.query('rollback to savepoint confirmed_update');
    await client.query('release savepoint confirmed_update');

    await client.query('savepoint draft_update');
    const draft = await client.query(
      `update public.expenses set status = 'confirmed' where id = $1`,
      [ids.expenseA1],
    );
    expectEqual(
      'une depense en brouillon peut encore etre confirmee',
      draft.rowCount,
      1,
    );
    await client.query('rollback to savepoint draft_update');
    await client.query('release savepoint draft_update');

    const expenseDelete = await client.query(
      `delete from public.expenses where id = $1`,
      [ids.expenseA1],
    );
    expectEqual(
      'une depense ne peut pas etre supprimee, meme en brouillon',
      expenseDelete.rowCount,
      0,
    );

    const auditInsert = await expectDenied(
      client,
      `insert into public.audit_log (organization_id, action, entity_type)
       values ($1, 'export', 'test')`,
      [ids.orgA],
    );
    expectEqual(
      "personne n'ecrit dans le journal d'audit",
      auditInsert,
      RLS_DENIED,
    );

    const auditDelete = await client.query(
      `delete from public.audit_log where organization_id = $1`,
      [ids.orgA],
    );
    expectEqual(
      "personne n'efface le journal d'audit",
      auditDelete.rowCount,
      0,
    );
  });

  // ===================================================================
  group('Acces support de la plateforme');
  // ===================================================================

  await asUser(client, ids.platform, async () => {
    const flag = await client.query(
      'select public.current_user_is_platform_admin() as v',
    );
    expectEqual(
      "l'equipe plateforme se reconnait comme telle",
      flag.rows[0].v,
      true,
    );

    const orgs = await client.query(
      `select count(*)::int as n from public.organizations`,
    );
    check(
      "l'equipe plateforme lit les organisations",
      orgs.rows[0].n >= 2,
      `${orgs.rows[0].n} organisation(s) visibles`,
    );

    // ADR-004 : aucun acces aux donnees metier sans passage audite.
    const businessTables = [
      'egg_collections',
      'livestock_events',
      'expenses',
      'sales',
      'payments',
      'inventory_movements',
    ];
    for (const table of businessTables) {
      const n = await countFor(client, table, ids.orgA);
      expectEqual(
        `l'equipe plateforme ne lit pas ${table} sans passage audite`,
        n,
        0,
      );
    }
  });

  await asUser(client, ids.aManager, async () => {
    const flag = await client.query(
      'select public.current_user_is_platform_admin() as v',
    );
    expectEqual(
      'un utilisateur client ne se voit pas comme membre de la plateforme',
      flag.rows[0].v,
      false,
    );
  });

  // ===================================================================
  group('Visiteur non authentifie');
  // ===================================================================

  await asAnon(client, async () => {
    for (const table of ['organizations', 'egg_collections', 'expenses']) {
      const code = await expectDenied(
        client,
        `select count(*) from public.${table}`,
      );
      expectEqual(
        `anon n'a aucun droit sur ${table}`,
        code,
        '42501',
      );
    }

    const platformFlag = await expectDenied(
      client,
      'select public.current_user_is_platform_admin()',
    );
    expectEqual(
      "anon ne peut pas interroger l'appartenance a la plateforme",
      platformFlag,
      '42501',
    );

    const plans = await client.query(
      `select count(*)::int as n from public.plans`,
    );
    check(
      'anon lit le catalogue des offres, pour la page tarifs',
      plans.rows[0].n > 0,
      `${plans.rows[0].n} offre(s) visibles`,
    );
  });

  // ===================================================================
  group('TRUNCATE, qui contourne RLS');
  // ===================================================================

  await asUser(client, ids.aManager, async () => {
    const code = await expectDenied(
      client,
      'truncate table public.egg_collections cascade',
    );
    check(
      'un utilisateur authentifie ne peut pas vider une table',
      code === '42501',
      code === null
        ? 'TRUNCATE a REUSSI : toutes les donnees de tous les clients sont effacables'
        : `code ${code}`,
    );
  });

  // ===================================================================
  group('Contraintes metier de l etape 2');
  // ===================================================================

  // Sous l'identite de l'AGENT : depuis la separation des roles, lui seul
  // enregistre une collecte. Ces tests portent sur les contraintes metier
  // -- une par jour, idempotence, cle etrangere -- pas sur les droits ; il
  // leur faut simplement une identite autorisee a ecrire.
  await asUser(client, ids.aAgent, async () => {
    // Une collecte par jour et par ferme.
    const duplicate = await expectDenied(
      client,
      `insert into public.egg_collections
         (organization_id, farm_id, collection_date, trays, operation_id)
       values ($1, $2, date '2026-02-10', 10, gen_random_uuid())`,
      [ids.orgA, ids.farmA1],
    );
    expectEqual(
      'une deuxieme collecte le meme jour sur la meme ferme est refusee',
      duplicate,
      '23505',
    );

    // Idempotence : rejeu d'une meme operation.
    await client.query('savepoint idem');
    const operationId = '9a9a9a9a-9a9a-4a9a-8a9a-9a9a9a9a9a9a';
    await client.query(
      `insert into public.egg_collections
         (organization_id, farm_id, collection_date, trays, operation_id)
       values ($1, $2, date '2026-03-05', 12, $3)`,
      [ids.orgA, ids.farmA1, operationId],
    );
    const replay = await expectDenied(
      client,
      `insert into public.egg_collections
         (organization_id, farm_id, collection_date, trays, operation_id)
       values ($1, $2, date '2026-03-06', 12, $3)`,
      [ids.orgA, ids.farmA1, operationId],
    );
    expectEqual(
      'un rejeu du meme operation_id ne cree pas de doublon',
      replay,
      '23505',
    );
    await client.query('rollback to savepoint idem');
    await client.query('release savepoint idem');

    // Cle etrangere : une ferme d'une autre organisation.
    const wrongOrg = await expectDenied(
      client,
      `insert into public.egg_collections
         (organization_id, farm_id, collection_date, trays, operation_id)
       values ($1, $2, date '2026-03-07', 10, gen_random_uuid())`,
      [ids.orgA, ids.farmB1],
    );
    check(
      'une collecte ne peut pas melanger l organisation A et une ferme de B',
      wrongOrg === '23503' || wrongOrg === RLS_DENIED,
      `obtenu ${wrongOrg}`,
    );

    // Colonne generee.
    const total = await client.query(
      `select trays, units, total_eggs from public.egg_collections
       where id = $1`,
      [ids.collectionA1],
    );
    const row = total.rows[0];
    expectEqual(
      `total_eggs vaut ${row.trays} alveoles x 30 + ${row.units}`,
      row.total_eggs,
      row.trays * 30 + row.units,
    );
  });

  // ===================================================================
  group('Vues calculees');
  // ===================================================================

  await asUser(client, ids.aManager, async () => {
    const population = await client.query(
      `select current_count from public.farm_populations where farm_id = $1`,
      [ids.farmA1],
    );
    expectEqual(
      'effectif reconstruit : 1000 arrivage moins 12 mortalites',
      population.rows[0]?.current_count,
      988,
    );

    const foreign = await client.query(
      `select count(*)::int as n from public.farm_populations
       where organization_id = $1`,
      [ids.orgB],
    );
    expectEqual(
      'les vues calculees respectent l isolation multi-tenant',
      foreign.rows[0].n,
      0,
    );

    const rate = await client.query(
      `select laying_rate_percent, hens_present from public.daily_laying_rates
       where farm_id = $1 and collection_date = date '2026-02-10'`,
      [ids.farmA1],
    );
    const expected = ((30 * 30 + 7) / 988) * 100;
    const actual = Number(rate.rows[0]?.laying_rate_percent);
    check(
      `taux de ponte : 907 oeufs sur 988 poules, soit ${expected.toFixed(2)} %`,
      Math.abs(actual - expected) < 0.01,
      `obtenu ${actual}`,
    );
  });

  await asUser(client, ids.aAgent, async () => {
    const balances = await client.query(
      `select count(*)::int as n from public.sale_balances`,
    );
    expectEqual(
      'un agent de terrain ne voit aucune creance',
      balances.rows[0].n,
      0,
    );
  });
}
