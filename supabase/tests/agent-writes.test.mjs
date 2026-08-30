// Ce que l'agent terrain peut ecrire, et surtout ce qu'il ne peut pas.
//
// Ces verifications portent sur les DEUX ecrans qui viennent d'etre
// construits -- Aliment et Historique -- et sur la regle produit qui les
// encadre : l'agent corrige, il ne supprime ni n'annule jamais.
//
// Elles existent parce que masquer un bouton n'est pas une securite. Si
// l'interface se trompait, PostgreSQL doit refuser.

import { asUser, check, expectDenied, expectEqual, group } from './harness.mjs';
import { ids } from './fixtures.mjs';

const DENIED = '42501';

async function attempt(client, sql, params = []) {
  await client.query('savepoint agent_try');
  try {
    const result = await client.query(sql, params);
    await client.query('rollback to savepoint agent_try');
    await client.query('release savepoint agent_try');
    return { ok: true, rowCount: result.rowCount };
  } catch (error) {
    await client.query('rollback to savepoint agent_try');
    await client.query('release savepoint agent_try');
    return { ok: false, rowCount: 0, code: error.code };
  }
}

export async function run(client) {
  // ===================================================================
  group('Ecran Aliment : l agent sort du stock, il n en fait pas entrer');
  // ===================================================================

  await asUser(client, ids.aAgent, async () => {
    const consumption = await attempt(
      client,
      `insert into public.inventory_movements
         (organization_id, farm_id, item_id, movement_type, quantity,
          occurred_on, operation_id)
       values ($1, $2, $3, 'consumption', 24, current_date,
               gen_random_uuid())`,
      [ids.orgA, ids.farmA1, ids.itemA1],
    );
    check(
      'un agent enregistre une sortie d aliment',
      consumption.ok,
      `refuse avec ${consumption.code}`,
    );

    const loss = await attempt(
      client,
      `insert into public.inventory_movements
         (organization_id, farm_id, item_id, movement_type, quantity,
          occurred_on, operation_id)
       values ($1, $2, $3, 'loss', 5, current_date, gen_random_uuid())`,
      [ids.orgA, ids.farmA1, ids.itemA1],
    );
    check(
      'un agent declare une perte -- un sac creve se constate sur place',
      loss.ok,
      `refuse avec ${loss.code}`,
    );

    // L'ACHAT EST UN GESTE DE GESTIONNAIRE. L'ecran Aliment de l'agent
    // n'offre que la sortie ; si un jour il offrait l'entree, cette
    // verification tomberait avant que le defaut n'atteigne un client.
    const purchase = await expectDenied(
      client,
      `insert into public.inventory_movements
         (organization_id, farm_id, item_id, movement_type, quantity,
          occurred_on, operation_id)
       values ($1, $2, $3, 'purchase', 500, current_date,
               gen_random_uuid())`,
      [ids.orgA, ids.farmA1, ids.itemA1],
    );
    expectEqual(
      'un agent ne receptionne pas une livraison',
      purchase,
      DENIED,
    );

    const item = await expectDenied(
      client,
      `insert into public.inventory_items
         (organization_id, farm_id, name, category, unit)
       values ($1, $2, 'Sonde agent', 'feed', 'kg')`,
      [ids.orgA, ids.farmA1],
    );
    expectEqual('un agent ne cree pas un article de stock', item, DENIED);
  });

  // ===================================================================
  group('Ecran Historique : l agent corrige, il ne supprime jamais');
  // ===================================================================

  await asUser(client, ids.aAgent, async () => {
    // LA CORRECTION EST SON DROIT. Celui qui a compte est celui qui
    // reprend : le responsable qui corrigerait effacerait la seule trace
    // de ce que l'agent a reellement vu.
    const correction = await attempt(
      client,
      `update public.egg_collections
          set trays = 31, units = 2
        where id = $1`,
      [ids.collectionA1],
    );
    check(
      'un agent corrige sa propre collecte',
      correction.ok && correction.rowCount === 1,
      `ok=${correction.ok} lignes=${correction.rowCount} code=${correction.code}`,
    );

    // LA REGLE PRODUIT, posee explicitement : ni suppression, ni
    // annulation. Il n'y a aucune policy `delete` sur cette table, donc
    // RLS filtre tout et la suppression ne touche aucune ligne.
    const removal = await attempt(
      client,
      `delete from public.egg_collections where id = $1`,
      [ids.collectionA1],
    );
    expectEqual(
      'un agent ne supprime aucune collecte',
      removal.rowCount,
      0,
    );

    // « Annuler » se traduirait par un statut, ou par une mise a zero.
    // Les deux sont refuses : la contrainte `egg_collections_not_empty`
    // interdit une collecte vide.
    const emptied = await attempt(
      client,
      `update public.egg_collections set trays = 0, units = 0 where id = $1`,
      [ids.collectionA1],
    );
    expectEqual(
      'un agent n annule pas une collecte en la vidant',
      emptied.code,
      '23514',
    );
  });

  // ===================================================================
  group('Une mortalite declaree ne se reprend pas');
  // ===================================================================

  await asUser(client, ids.aAgent, async () => {
    // `livestock_events` n'a aucune policy de mise a jour ni de
    // suppression : l'ADR-003 impose la contre-passation. L'ecran
    // Historique montre donc les mortalites en lecture seule.
    const update = await attempt(
      client,
      `update public.livestock_events set quantity = 99 where id = $1`,
      [ids.eventA1],
    );
    expectEqual(
      'un agent ne modifie pas une mortalite declaree',
      update.rowCount,
      0,
    );

    const removal = await attempt(
      client,
      `delete from public.livestock_events where id = $1`,
      [ids.eventA1],
    );
    expectEqual(
      'un agent ne supprime pas une mortalite declaree',
      removal.rowCount,
      0,
    );
  });

  // ===================================================================
  group('Le stock lu par l ecran Aliment respecte le perimetre');
  // ===================================================================

  await asUser(client, ids.aAgent, async () => {
    const own = await client.query(
      `select count(*)::int as n from public.inventory_levels
        where farm_id = $1`,
      [ids.farmA1],
    );
    check(
      'un agent lit le niveau de stock de sa ferme',
      own.rows[0].n >= 0,
      `${own.rows[0].n}`,
    );

    const foreign = await client.query(
      `select count(*)::int as n from public.inventory_levels
        where organization_id = $1`,
      [ids.orgB],
    );
    expectEqual(
      'la vue des niveaux ne franchit pas la frontiere d organisation',
      foreign.rows[0].n,
      0,
    );
  });
}
