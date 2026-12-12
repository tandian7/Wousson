// Le paiement Paddle : abonnement mensuel seulement (ADR-054, ADR-058).
//
// Ce qui est vérifié : le client n'envoie jamais de montant ; le tarif vient
// de plan_prices ; l'annuel est refusé et ne s'ouvre pas ; une intention
// ouverte se reprend ; l'identifiant de transaction du fournisseur est rendu
// quand il existe.
//
// Tout tourne sous un point de sauvegarde annulé : l'organisation B ressort
// dans l'état où elle est entrée.

import { asUser, check, expectEqual, group } from './harness.mjs';
import { ids } from './fixtures.mjs';

const DENIED = '42501';
const INVALID = '22023';

async function tenter(client, sql, params = []) {
  await client.query('savepoint essai_paddle_checkout');
  try {
    const result = await client.query(sql, params);
    await client.query('release savepoint essai_paddle_checkout');
    return { ok: true, value: result.rows[0]?.r };
  } catch (error) {
    await client.query('rollback to savepoint essai_paddle_checkout');
    await client.query('release savepoint essai_paddle_checkout');
    return { ok: false, code: error.code, message: error.message };
  }
}

const ouvrir = (client, periode) =>
  asUser(client, ids.bManager, () =>
    tenter(
      client,
      `select public.start_subscription_checkout('standard', 'paddle', null, $1) as r`,
      [periode],
    ),
  );

export async function run(client) {
  await client.query('savepoint suite_paddle_checkout');

  await client.query(
    `update public.payment_providers set is_client_selectable = true
     where code = 'paddle'`,
  );
  await client.query(
    'delete from public.subscription_payments where organization_id = $1',
    [ids.orgB],
  );
  await client.query(
    'delete from public.subscriptions where organization_id = $1',
    [ids.orgB],
  );

  // ===================================================================
  group('Paddle : la base lit le tarif mensuel');
  // ===================================================================

  const mensuel = await ouvrir(client, 'month');
  check('le mensuel s’ouvre', mensuel.ok, mensuel.message ?? '');
  expectEqual('mensuel : 22', Number(mensuel.value?.amount), 22);
  expectEqual('mensuel : en euros', mensuel.value?.currency?.trim(), 'EUR');
  expectEqual('mensuel : périodicité', mensuel.value?.billing_interval, 'month');

  const sans = await ouvrir(client, null);
  expectEqual('sans périodicité : le mensuel, comme avant', sans.value?.billing_interval, 'month');
  check('sans périodicité : la même intention est reprise', sans.value?.reference === mensuel.value?.reference);

  const annuel = await ouvrir(client, 'year');
  check('l’annuel est refusé', !annuel.ok && annuel.code === INVALID, annuel.code);
  check(
    'le refus est écrit en français',
    annuel.message === 'Wousson ne propose que l’abonnement mensuel.',
    annuel.message,
  );
  const intentions = await client.query(
    `select count(*)::int as n from public.subscription_payments
      where organization_id = $1 and billing_interval = 'year'`,
    [ids.orgB],
  );
  expectEqual('aucune intention annuelle n’est ouverte', intentions.rows[0].n, 0);

  const reprise = await ouvrir(client, 'month');
  check('le mensuel se reprend', reprise.value?.reference === mensuel.value?.reference);
  expectEqual('reprise signalée', reprise.value?.reused, true);

  const inconnue = await ouvrir(client, 'week');
  check('une périodicité inconnue est refusée', !inconnue.ok && inconnue.code === INVALID, inconnue.code);

  // ===================================================================
  group('Paddle : l’identifiant de transaction suit l’intention');
  // ===================================================================

  expectEqual(
    'sans page de paiement, aucun identifiant',
    mensuel.value?.provider_payment_id,
    null,
  );

  await client.query(
    `update public.subscription_payments
        set provider_payment_id = 'txn_test_1',
            checkout_url = 'https://pay.example.test/?_ptxn=txn_test_1'
      where reference = $1`,
    [mensuel.value.reference],
  );
  const apres = await ouvrir(client, 'month');
  expectEqual('l’identifiant est rendu à la reprise', apres.value?.provider_payment_id, 'txn_test_1');
  expectEqual('et l’adresse aussi', apres.value?.checkout_url, 'https://pay.example.test/?_ptxn=txn_test_1');

  // ===================================================================
  group('Paddle : seul le responsable ouvre un paiement');
  // ===================================================================

  const intrus = await asUser(client, ids.aManager, () =>
    tenter(
      client,
      `select public.start_subscription_checkout('standard', 'paddle', $1, 'month') as r`,
      [ids.orgB],
    ),
  );
  check('le responsable d’une autre organisation est refusé', !intrus.ok && intrus.code === DENIED, intrus.code);

  await client.query('rollback to savepoint suite_paddle_checkout');
  await client.query('release savepoint suite_paddle_checkout');
}
