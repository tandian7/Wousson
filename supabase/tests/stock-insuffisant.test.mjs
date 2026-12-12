// Le stock ne passe jamais sous zero (ADR-034).
//
// Avant, seul le compteur de la feuille Aliment plafonnait une sortie, en
// silence. Une perte saisie depuis Stocks, ou un appel direct a l'API,
// laissait `inventory_levels` afficher un niveau negatif.
//
// La concurrence -- deux sorties simultanees du meme sac -- repose sur le
// verrou de la ligne d'article, comme `payment-concurrency.mjs` le montre
// pour les reglements. Une seule connexion ne peut pas la rejouer ici.

import { asUser, check, expectEqual, group } from './harness.mjs';
import { ids } from './fixtures.mjs';

const VIOLATION = '23514';

async function tenter(client, sql, params = []) {
  await client.query('savepoint s');
  try {
    const r = await client.query(sql, params);
    await client.query('release savepoint s');
    return { ok: true, rows: r.rows };
  } catch (error) {
    await client.query('rollback to savepoint s');
    await client.query('release savepoint s');
    return { ok: false, code: error.code, message: error.message };
  }
}

const mouvement = (client, itemId, type, quantite) =>
  tenter(
    client,
    `insert into public.inventory_movements
       (organization_id, farm_id, item_id, movement_type, quantity,
        occurred_on, notes, operation_id)
     values ($1, $2, $3, $4, $5, current_date, 'sonde', gen_random_uuid())`,
    [ids.orgA, ids.farmA1, itemId, type, quantite],
  );

const niveau = async (client, itemId) => {
  const r = await client.query(
    `select coalesce(current_quantity, 0) as q
       from public.inventory_levels where item_id = $1`,
    [itemId],
  );
  return Number(r.rows[0]?.q ?? 0);
};

export async function run(client) {
  const item = (
    await client.query(
      `insert into public.inventory_items
         (organization_id, farm_id, name, category, unit, livestock_category)
       values ($1, $2, 'Sonde stock insuffisant', 'feed', 'kg', 'layer')
       returning id`,
      [ids.orgA, ids.farmA1],
    )
  ).rows[0].id;

  // ===================================================================
  group('Une sortie ne depasse pas le stock');
  // ===================================================================

  await asUser(client, ids.aOperator2, async () => {
    const vide = await mouvement(client, item, 'consumption', 1);
    check(
      'sortir d un article sans aucune entree : refuse',
      !vide.ok && vide.code === VIOLATION,
      vide.code ?? 'ACCEPTE',
    );
    expectEqual(
      'le message dit ce qui reste et ce qui etait demande',
      vide.message,
      'Stock insuffisant : 0 disponible, 1 demandé',
    );

    const achat = await mouvement(client, item, 'adjustment_in', 100);
    check('une entree de 100 : acceptee', achat.ok, achat.code ?? '');

    const conso = await mouvement(client, item, 'consumption', 60);
    check('puis une consommation de 60 : acceptee', conso.ok, conso.code ?? '');

    const perte = await mouvement(client, item, 'loss', 41);
    check(
      'une perte de 41 sur 40 restants : refusee',
      !perte.ok && perte.code === VIOLATION,
      perte.code ?? 'ACCEPTE',
    );
    expectEqual('et le niveau n a pas bouge', await niveau(client, item), 40);

    // LE DERNIER KILO SORT. Une regle qui refuserait de vider le stock
    // empecherait de finir un sac.
    const solde = await mouvement(client, item, 'loss', 40);
    check('une perte egale au stock restant : acceptee', solde.ok, solde.code ?? '');
    expectEqual('le stock est a zero, pas en dessous', await niveau(client, item), 0);

    for (const type of ['adjustment_out', 'transfer_out']) {
      const sortie = await mouvement(client, item, type, 1);
      check(
        `${type} sur un stock vide : refuse`,
        !sortie.ok && sortie.code === VIOLATION,
        sortie.code ?? 'ACCEPTE',
      );
    }

    // Une entree passe toujours, meme sur un stock vide : c'est elle qui
    // le remet a niveau.
    const ajustement = await mouvement(client, item, 'adjustment_in', 5);
    check('une entree sur un stock vide : acceptee', ajustement.ok, ajustement.code ?? '');

    const decimale = await mouvement(client, item, 'consumption', 4.5);
    check('une sortie decimale dans le stock : acceptee', decimale.ok, decimale.code ?? '');
    expectEqual('il reste un demi-kilo', await niveau(client, item), 0.5);
  });
}
