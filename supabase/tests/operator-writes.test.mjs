// Ce que le gestionnaire peut ecrire : stocks, ventes, depenses,
// encaissements.
//
// Ces verifications portent sur les cinq ecrans qui viennent d'etre
// construits, et sur les deux regles qui les encadrent :
//
//   1. UNE ECRITURE SE CORRIGE TANT QUE SON MOIS EST OUVERT (ADR-016).
//      Les policies `*_update` exigeaient `status = 'draft'` : le
//      gestionnaire se retirait le droit de se corriger d'un geste qu'il
//      faisait seul. C'est la cloture du mois qui fige desormais, et elle
//      est verifiee dans `cloture-mensuelle.test.mjs`.
//
//   2. UN MOUVEMENT DE STOCK NE SE MODIFIE PAS. Il n'a aucune policy de
//      mise a jour : on le contre-passe.

import { asUser, check, expectDenied, expectEqual, group } from './harness.mjs';
import { ids } from './fixtures.mjs';

const DENIED = '42501';

async function attempt(client, sql, params = []) {
  await client.query('savepoint op_try');
  try {
    const result = await client.query(sql, params);
    await client.query('rollback to savepoint op_try');
    await client.query('release savepoint op_try');
    return { ok: true, rowCount: result.rowCount };
  } catch (error) {
    await client.query('rollback to savepoint op_try');
    await client.query('release savepoint op_try');
    return { ok: false, rowCount: 0, code: error.code };
  }
}

export async function run(client) {
  // ===================================================================
  group('Ecran Stocks : le gestionnaire tient le magasin');
  // ===================================================================

  await asUser(client, ids.aOperator, async () => {
    const item = await attempt(
      client,
      `insert into public.inventory_items
         (organization_id, farm_id, name, category, unit, reorder_threshold)
       values ($1, $2, 'Alveoles vides', 'packaging', 'unite', 200)`,
      [ids.orgA, ids.farmA1],
    );
    check('un gestionnaire cree un article', item.ok, `code ${item.code}`);

    const purchase = await attempt(
      client,
      `insert into public.inventory_movements
         (organization_id, farm_id, item_id, movement_type, quantity,
          occurred_on, unit_cost, currency, operation_id)
       values ($1, $2, $3, 'purchase', 1000, current_date, 6000, 'GNF',
               gen_random_uuid())`,
      [ids.orgA, ids.farmA1, ids.itemA1],
    );
    check(
      'un gestionnaire receptionne une livraison, avec son cout',
      purchase.ok,
      `code ${purchase.code}`,
    );

    // SORTIR L'ALIMENT EST UN GESTE DE TERRAIN. L'ecran Stocks du
    // gestionnaire ne propose que perte, correction et transfert : si un
    // jour il proposait `consumption`, ce test tomberait avant que le
    // bouton n'atteigne un client.
    const consumption = await expectDenied(
      client,
      `insert into public.inventory_movements
         (organization_id, farm_id, item_id, movement_type, quantity,
          occurred_on, operation_id)
       values ($1, $2, $3, 'consumption', 24, current_date,
               gen_random_uuid())`,
      [ids.orgA, ids.farmA1, ids.itemA1],
    );
    expectEqual(
      'un gestionnaire ne distribue pas l aliment aux poules',
      consumption,
      DENIED,
    );
  });

  // ===================================================================
  group('Un mouvement de stock se contre-passe, il ne se modifie pas');
  // ===================================================================

  await asUser(client, ids.aOperator, async () => {
    const update = await attempt(
      client,
      `update public.inventory_movements set quantity = 1 where farm_id = $1`,
      [ids.farmA1],
    );
    expectEqual(
      'aucun mouvement de stock ne se modifie',
      update.rowCount,
      0,
    );

    const removal = await attempt(
      client,
      `delete from public.inventory_movements where farm_id = $1`,
      [ids.farmA1],
    );
    expectEqual(
      'aucun mouvement de stock ne se supprime',
      removal.rowCount,
      0,
    );

    // LE CHEMIN AUTORISE : un mouvement inverse qui porte sa reference.
    const reversal = await attempt(
      client,
      `insert into public.inventory_movements
         (organization_id, farm_id, item_id, movement_type, quantity,
          occurred_on, reverses_movement_id, operation_id)
       select $1, $2, m.item_id, 'adjustment_out', m.quantity, current_date,
              m.id, gen_random_uuid()
         from public.inventory_movements m
        where m.farm_id = $2
        limit 1`,
      [ids.orgA, ids.farmA1],
    );
    check(
      'la correction passe par un mouvement inverse',
      reversal.ok,
      `code ${reversal.code}`,
    );
  });

  // ===================================================================
  group('Ecran Depenses : reprenable tant que le mois est ouvert');
  // ===================================================================

  await asUser(client, ids.aOperator, async () => {
    // Les fixtures posent une depense `draft` et une `confirmed`.
    const draft = await attempt(
      client,
      `update public.expenses set amount = 123456 where id = $1`,
      [ids.expenseA1],
    );
    expectEqual(
      'une depense en brouillon se reprend',
      draft.rowCount,
      1,
    );

    const confirmed = await attempt(
      client,
      `update public.expenses set amount = 1 where id = $1`,
      [ids.expenseConfirmed],
    );
    expectEqual(
      'une depense confirmee se reprend aussi, le mois etant ouvert',
      confirmed.rowCount,
      1,
    );

    const removal = await attempt(
      client,
      `delete from public.expenses where id = $1`,
      [ids.expenseA1],
    );
    expectEqual('aucune depense ne se supprime', removal.rowCount, 0);
  });

  // ===================================================================
  group('Ecran Ventes : le client est saisi, pas choisi');
  // ===================================================================

  await asUser(client, ids.aOperator, async () => {
    // LE NOM DU CLIENT EST DU TEXTE LIBRE. Il n'y a aucune table de
    // clients, et c'est une decision produit : un acheteur de marche ne
    // revient pas forcement.
    const sale = await attempt(
      client,
      `insert into public.sales
         (organization_id, farm_id, sale_type, quantity, unit, unit_price,
          currency, status, occurred_on, customer_name, customer_phone,
          operation_id)
       values ($1, $2, 'eggs', 40, 'alveole', 42000, 'GNF', 'confirmed',
               current_date, 'Passant du marche', '620000000',
               gen_random_uuid())`,
      [ids.orgA, ids.farmA1],
    );
    check(
      'un gestionnaire enregistre une vente avec un client saisi a la volee',
      sale.ok,
      `code ${sale.code}`,
    );

    // Une vente anonyme reste possible : exiger un nom ferait inventer
    // des « Client ».
    const anonymous = await attempt(
      client,
      `insert into public.sales
         (organization_id, farm_id, sale_type, quantity, unit, unit_price,
          currency, status, occurred_on, operation_id)
       values ($1, $2, 'eggs', 3, 'alveole', 42000, 'GNF', 'confirmed',
               current_date, gen_random_uuid())`,
      [ids.orgA, ids.farmA1],
    );
    check(
      'une vente au comptant peut rester anonyme',
      anonymous.ok,
      `code ${anonymous.code}`,
    );

    const removal = await attempt(
      client,
      `delete from public.sales where id = $1`,
      [ids.saleA1],
    );
    expectEqual('aucune vente ne se supprime', removal.rowCount, 0);
  });

  // ===================================================================
  group('Encaissements : la devise est verrouillee sur la vente');
  // ===================================================================

  await asUser(client, ids.aOperator, async () => {
    const payment = await attempt(
      client,
      `insert into public.payments
         (organization_id, sale_id, amount, currency, method, paid_on,
          operation_id)
       values ($1, $2, 500000, 'GNF', 'mobile_money', current_date,
               gen_random_uuid())`,
      [ids.orgA, ids.saleA1],
    );
    check(
      'un gestionnaire encaisse un reglement',
      payment.ok,
      `code ${payment.code}`,
    );

    // UN REGLEMENT DANS UNE AUTRE DEVISE EST REFUSE PAR LA BASE, par une
    // cle etrangere a trois colonnes. Sans elle, un total melangerait deux
    // monnaies et aurait l'air juste.
    const wrongCurrency = await attempt(
      client,
      `insert into public.payments
         (organization_id, sale_id, amount, currency, method, paid_on,
          operation_id)
       values ($1, $2, 100, 'EUR', 'cash', current_date, gen_random_uuid())`,
      [ids.orgA, ids.saleA1],
    );
    expectEqual(
      'un reglement en euros sur une vente en francs est refuse',
      wrongCurrency.code,
      '23503',
    );
  });

  // ===================================================================
  group('Les creances se lisent, elles ne se fabriquent pas');
  // ===================================================================

  await asUser(client, ids.aOperator, async () => {
    const balances = await client.query(
      `select outstanding_amount from public.sale_balances
        where sale_id = $1`,
      [ids.saleA1],
    );

    // Les fixtures : vente confirmee de 120 x 32 000 = 3 840 000, reglee
    // a hauteur de 2 000 000.
    expectEqual(
      'le reste du est calcule, jamais stocke',
      Number(balances.rows[0]?.outstanding_amount),
      3840000 - 2000000,
    );
  });

  // ===================================================================
  group('Le responsable lit les comptes, il ne les tient pas');
  // ===================================================================

  await asUser(client, ids.aManager, async () => {
    const expense = await expectDenied(
      client,
      `insert into public.expenses
         (organization_id, farm_id, category, amount, currency, incurred_on,
          operation_id)
       values ($1, $2, 'feed', 1000, 'GNF', current_date, gen_random_uuid())`,
      [ids.orgA, ids.farmA1],
    );
    expectEqual('un responsable ne saisit pas une depense', expense, DENIED);

    const sale = await expectDenied(
      client,
      `insert into public.sales
         (organization_id, farm_id, sale_type, quantity, unit, unit_price,
          currency, occurred_on, operation_id)
       values ($1, $2, 'eggs', 10, 'alveole', 42000, 'GNF', current_date,
               gen_random_uuid())`,
      [ids.orgA, ids.farmA1],
    );
    expectEqual('un responsable ne saisit pas une vente', sale, DENIED);

    const movement = await expectDenied(
      client,
      `insert into public.inventory_movements
         (organization_id, farm_id, item_id, movement_type, quantity,
          occurred_on, operation_id)
       values ($1, $2, $3, 'purchase', 10, current_date, gen_random_uuid())`,
      [ids.orgA, ids.farmA1, ids.itemA1],
    );
    expectEqual(
      'un responsable ne receptionne pas une livraison',
      movement,
      DENIED,
    );

    // Il LIT tout, en revanche : c'est ce qui alimente son tableau de bord.
    const readable = await client.query(
      `select
         (select count(*) from public.expenses where farm_id = $1) as depenses,
         (select count(*) from public.sales where farm_id = $1) as ventes,
         (select count(*) from public.inventory_levels where farm_id = $1)
           as stocks`,
      [ids.farmA1],
    );
    const row = readable.rows[0];
    check(
      'un responsable lit depenses, ventes et stocks',
      Number(row.depenses) > 0 &&
        Number(row.ventes) > 0 &&
        Number(row.stocks) > 0,
      `depenses=${row.depenses} ventes=${row.ventes} stocks=${row.stocks}`,
    );
  });

  // ===================================================================
  group('Le responsable ne compte pas les oeufs');
  // ===================================================================
  //
  // La saisie de la collecte lui a ete ouverte le temps d'une ADR, puis
  // reprise avant toute migration (ADR-011, abandonnee). Ce groupe existe
  // pour que la reprise tienne : compter les oeufs est le geste de
  // l'agent, et le partager rendrait indiscernable qui a reellement compte.

  await asUser(client, ids.aManager, async () => {
    const entry = await attempt(
      client,
      `insert into public.egg_collections
         (organization_id, farm_id, collection_date, trays, units,
          operation_id)
       values ($1, $2, date '2026-05-17', 24, 7, gen_random_uuid())`,
      [ids.orgA, ids.farmA1],
    );
    expectEqual(
      'un responsable n enregistre aucune collecte',
      entry.code,
      DENIED,
    );

    const rewrite = await attempt(
      client,
      `update public.egg_collections set trays = 99 where id = $1`,
      [ids.collectionA1],
    );
    expectEqual(
      'un responsable ne reecrit pas une collecte enregistree',
      rewrite.rowCount,
      0,
    );
  });

  // ===================================================================
  group('L agent terrain reste hors des finances');
  // ===================================================================

  await asUser(client, ids.aAgent, async () => {
    for (const table of ['expenses', 'sales', 'payments', 'attachments']) {
      const rows = await client.query(
        `select count(*)::int as n from public.${table}`,
      );
      expectEqual(
        `un agent ne lit meme pas ${table}`,
        rows.rows[0].n,
        0,
      );
    }
  });
}
