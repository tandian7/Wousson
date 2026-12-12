// Un paiement encaissé par Paddle est toujours réglé (ADR-054, 12 décembre 2026).
//
// Scénarios : une intention abandonnée puis encaissée se règle quand même ;
// une transaction ne se règle qu'une fois ; un essai du fournisseur ne relie
// rien ; l'ordre des webhooks ne change pas le résultat ; un essai échu
// verrouille, piloté ou non ; une intention ouverte chez le fournisseur ne
// s'abandonne plus.
//
// Tout tourne sous un point de sauvegarde annulé.

import { asUser, check, expectEqual, group } from './harness.mjs';
import { ids } from './fixtures.mjs';

const INVALID = '22023';

async function tenter(client, sql, params = []) {
  await client.query('savepoint essai_paddle_reglement');
  try {
    const result = await client.query(sql, params);
    await client.query('release savepoint essai_paddle_reglement');
    return { ok: true, value: result.rows[0]?.r };
  } catch (error) {
    await client.query('rollback to savepoint essai_paddle_reglement');
    await client.query('release savepoint essai_paddle_reglement');
    return { ok: false, code: error.code, message: error.message };
  }
}

const dans = (jours) => new Date(Date.now() + jours * 86_400_000);

const ouvrir = (client, periode = 'month') =>
  asUser(client, ids.bManager, () =>
    tenter(
      client,
      `select public.start_subscription_checkout('standard', 'paddle', null, $1) as r`,
      [periode],
    ),
  );

const regler = (client, evenement, reference, transaction, fin, abonnement, montant = 26.4) =>
  tenter(
    client,
    `select public.settle_subscription_payment(
              'paddle', $1, $2, $3, $4, 'EUR', '{}'::jsonb, $5, $6) as r`,
    [evenement, reference, transaction, montant, fin, abonnement],
  );

const synchroniser = (client, evenement, statut, reference = null, abonnement = 'sub_pdl_1') =>
  tenter(
    client,
    `select public.sync_provider_subscription(
              'paddle', $1, $2, $3, $4, 'ctm_1', false, null, null, '{}'::jsonb) as r`,
    [evenement, abonnement, statut, reference],
  );

const etat = async (client) =>
  (
    await client.query(
      `select status, current_period_start, current_period_end,
              provider_subscription_id
         from public.subscriptions where organization_id = $1`,
      [ids.orgB],
    )
  ).rows[0] ?? null;

const paiement = async (client, reference) =>
  (
    await client.query(
      `select status, provider_payment_id, failure_reason
         from public.subscription_payments where reference = $1`,
      [reference],
    )
  ).rows[0];

const verrouillee = async (client) =>
  (await client.query('select app.organization_write_locked($1) as v', [ids.orgB])).rows[0].v;

async function poserEssai(client, { jours, abonnement = null }) {
  await client.query('delete from public.subscription_payments where organization_id = $1', [ids.orgB]);
  await client.query('delete from public.subscriptions where organization_id = $1', [ids.orgB]);
  await client.query(
    `insert into public.subscriptions
       (organization_id, plan_id, status, current_period_start,
        current_period_end, trial_ends_at, provider, provider_subscription_id)
     select $1, p.id, 'trialing', now() - interval '14 days', $2, $2,
            case when $3::text is null then 'manual' else 'paddle' end, $3
       from public.plans p where p.code = 'standard'`,
    [ids.orgB, dans(jours), abonnement],
  );
}

export async function run(client) {
  await client.query('savepoint suite_paddle_reglement');

  await client.query(
    `update public.payment_providers set is_client_selectable = true where code = 'paddle'`,
  );
  await client.query('delete from public.subscription_payments where organization_id = $1', [ids.orgB]);
  await client.query('delete from public.subscriptions where organization_id = $1', [ids.orgB]);

  // ===================================================================
  group('Paddle : une intention abandonnée puis encaissée se règle quand même');
  // ===================================================================

  await poserEssai(client, { jours: -7 });
  const premiere = await ouvrir(client);
  const reference = premiere.value?.reference;
  check('l’intention s’ouvre', premiere.ok, premiere.message ?? '');

  // La transaction est ouverte chez Paddle : le client ne peut plus l'abandonner.
  await client.query(
    `update public.subscription_payments set provider_payment_id = 'txn_pdl_1' where reference = $1`,
    [reference],
  );
  const abandon = await asUser(client, ids.bManager, () =>
    tenter(client, 'select public.cancel_subscription_checkout($1) as r', [reference]),
  );
  check(
    'une intention ouverte chez le fournisseur ne s’abandonne pas',
    !abandon.ok && abandon.code === INVALID && /fournisseur/.test(abandon.message),
    abandon.message ?? 'acceptée',
  );
  expectEqual('elle reste ouverte', (await paiement(client, reference)).status, 'pending');

  // Mais une annulation déjà là (ancienne version, autre chemin) ne ferme pas la porte.
  await client.query(`update public.subscription_payments set status = 'cancelled' where reference = $1`, [reference]);

  const finPaddle = dans(30);
  const regle = await regler(client, 'evt_pdl_1', reference, 'txn_pdl_1', finPaddle, 'sub_pdl_1');
  check('l’encaissement règle l’intention annulée', regle.value?.applied === true, regle.value?.reason ?? regle.message ?? '');
  expectEqual('réglée', (await paiement(client, reference)).status, 'succeeded');

  const apres = await etat(client);
  expectEqual('abonnement actif', apres?.status, 'active');
  expectEqual('relié à Paddle', apres?.provider_subscription_id, 'sub_pdl_1');
  expectEqual(
    'fin de période = celle de Paddle, l’essai échu ne compte pas',
    apres?.current_period_end?.getTime(),
    finPaddle.getTime(),
  );
  check('plus de verrou', !(await verrouillee(client)));

  const { rows: evenements } = await client.query(
    `select event_type, payload ->> 'previous_status' as avant
       from public.subscription_events
      where provider = 'paddle' and provider_event_id = 'evt_pdl_1'`,
  );
  expectEqual('journalisé', evenements[0]?.event_type, 'payment_succeeded');
  expectEqual('avec l’état d’avant', evenements[0]?.avant, 'cancelled');

  // Idempotence : même événement, même transaction sous un autre événement.
  const rejoue = await regler(client, 'evt_pdl_1', reference, 'txn_pdl_1', finPaddle, 'sub_pdl_1');
  expectEqual('même événement : ignoré', rejoue.value?.reason, 'already_applied');
  const doublon = await regler(client, 'evt_pdl_1b', reference, 'txn_pdl_1', dans(60), 'sub_pdl_1');
  expectEqual('autre événement, même intention : ignoré', doublon.value?.reason, 'already_settled');
  expectEqual(
    'la période n’a pas doublé',
    (await etat(client))?.current_period_end?.getTime(),
    finPaddle.getTime(),
  );

  // ===================================================================
  group('Paddle : un abonnement en essai chez Paddle ne relie ni n’annule rien');
  // ===================================================================

  await poserEssai(client, { jours: 5 });
  await client.query('delete from public.subscription_payments where organization_id = $1', [ids.orgB]);
  const essaiRef = (await ouvrir(client)).value?.reference;
  const essaiPdl = await synchroniser(client, 'evt_pdl_2', 'trialing', essaiRef, 'sub_pdl_2');
  expectEqual('ignoré', essaiPdl.value?.reason, 'provider_trial_ignored');
  const essaiEtat = await etat(client);
  expectEqual('toujours l’essai de Wousson', essaiEtat?.status, 'trialing');
  expectEqual('rien de relié', essaiEtat?.provider_subscription_id, null);
  expectEqual('intention intacte', (await paiement(client, essaiRef)).status, 'pending');

  // ===================================================================
  group('Paddle : l’ordre des webhooks ne change rien');
  // ===================================================================

  // subscription.created (active) AVANT transaction.completed.
  const finA = dans(30);
  const creeeAvant = await synchroniser(client, 'evt_pdl_3', 'active', essaiRef, 'sub_pdl_2');
  check('l’abonnement se relie', creeeAvant.value?.applied === true, creeeAvant.value?.reason ?? creeeAvant.message ?? '');
  const entre = await etat(client);
  expectEqual('sans encaissement, il reste en essai', entre?.status, 'trialing');
  expectEqual('relié', entre?.provider_subscription_id, 'sub_pdl_2');

  const reglement = await regler(client, 'evt_pdl_4', essaiRef, 'txn_pdl_2', finA, 'sub_pdl_2');
  check('puis l’encaissement règle', reglement.value?.applied === true, reglement.value?.reason ?? reglement.message ?? '');
  const finalA = await etat(client);
  expectEqual('actif', finalA?.status, 'active');
  expectEqual(
    'période de Paddle, et non l’essai prolongé',
    finalA?.current_period_end?.getTime(),
    finA.getTime(),
  );

  // transaction.completed AVANT subscription.created.
  await poserEssai(client, { jours: 5 });
  await client.query('delete from public.subscription_payments where organization_id = $1', [ids.orgB]);
  const refB = (await ouvrir(client)).value?.reference;
  const finB = dans(31);
  const dabord = await regler(client, 'evt_pdl_5', refB, 'txn_pdl_3', finB, 'sub_pdl_3');
  check('l’encaissement seul règle et relie', dabord.value?.applied === true, dabord.value?.reason ?? dabord.message ?? '');
  const puis = await synchroniser(client, 'evt_pdl_6', 'active', refB, 'sub_pdl_3');
  check('l’état arrive ensuite sans rien défaire', puis.ok, puis.message ?? '');
  const finalB = await etat(client);
  expectEqual('actif', finalB?.status, 'active');
  expectEqual('même période', finalB?.current_period_end?.getTime(), finB.getTime());

  // ===================================================================
  group('Paddle : un essai échu verrouille, piloté ou non');
  // ===================================================================

  await poserEssai(client, { jours: -1 });
  check('essai Wousson échu : verrouillé', await verrouillee(client));
  await poserEssai(client, { jours: -1, abonnement: 'sub_pdl_9' });
  check('essai échu relié à Paddle : verrouillé aussi', await verrouillee(client));
  await poserEssai(client, { jours: -3, abonnement: 'sub_pdl_9' });
  check('même à J+3 : pas de grâce pour un essai', await verrouillee(client));
  await poserEssai(client, { jours: 3, abonnement: 'sub_pdl_9' });
  check('essai en cours : ouvert', !(await verrouillee(client)));

  // L'abonnement actif et l'impayé gardent leurs sept jours.
  await client.query(
    `update public.subscriptions set status = 'active', current_period_end = now() - interval '3 days'
      where organization_id = $1`,
    [ids.orgB],
  );
  check('actif piloté à J+3 : grâce', !(await verrouillee(client)));
  await client.query(
    `update public.subscriptions set current_period_end = now() - interval '8 days'
      where organization_id = $1`,
    [ids.orgB],
  );
  check('actif piloté à J+8 : verrouillé', await verrouillee(client));

  // ===================================================================
  group('Paddle : l’essai ne se relie plus, le paiement suivant reste possible');
  // ===================================================================

  // Un essai que l'ancienne version avait relié ne bloque plus un nouveau paiement.
  await poserEssai(client, { jours: -7, abonnement: 'sub_pdl_9' });
  const reprise = await ouvrir(client);
  check('un essai échu, même relié, peut payer', reprise.ok, reprise.message ?? '');

  await client.query('rollback to savepoint suite_paddle_reglement');
  await client.query('release savepoint suite_paddle_reglement');
}
