// Stripe pilote le cycle, la base decide de l'acces (ADR-038).
//
// Ce qui est verifie : seule une facture payee avance la periode, un
// renouvellement s'applique une fois, l'etat recopie ne touche jamais la
// periode, et un impaye garde la saisie ouverte sept jours, pas un de plus.
//
// Toute la suite tourne sous un point de sauvegarde, annule a la fin :
// l'organisation B ressort dans l'etat ou elle est entree.

import { asUser, check, expectEqual, group } from './harness.mjs';
import { ids } from './fixtures.mjs';

const DENIED = '42501';
const INVALID = '22023';

async function tenter(client, sql, params = []) {
  await client.query('savepoint essai_stripe');
  try {
    const result = await client.query(sql, params);
    await client.query('release savepoint essai_stripe');
    return { ok: true, value: result.rows[0]?.r };
  } catch (error) {
    await client.query('rollback to savepoint essai_stripe');
    await client.query('release savepoint essai_stripe');
    return { ok: false, code: error.code, message: error.message };
  }
}

const ouvrir = (client) =>
  asUser(client, ids.bManager, () =>
    tenter(
      client,
      `select public.start_subscription_checkout('standard', 'stripe') as r`,
    ),
  );

const regler = (client, evenement, reference, facture, fin, abonnement) =>
  tenter(
    client,
    `select public.settle_subscription_payment(
              'stripe', $1, $2, $3, 24, 'EUR',
              '{"invoice_url": "https://pay.stripe.test/facture"}'::jsonb,
              $4, $5) as r`,
    [evenement, reference, facture, fin, abonnement],
  );

const renouveler = (client, evenement, abonnement, facture, fin) =>
  tenter(
    client,
    `select public.record_provider_renewal(
              'stripe', $1, $2, $3, 24, 'EUR', $4, '{}'::jsonb) as r`,
    [evenement, abonnement, facture, fin],
  );

const synchroniser = (client, evenement, statut, options = {}) =>
  tenter(
    client,
    `select public.sync_provider_subscription(
              'stripe', $1, $2, $3, $4, $5, $6, $7, null, '{}'::jsonb) as r`,
    [
      evenement,
      options.abonnement ?? 'sub_test_1',
      statut,
      options.reference ?? null,
      options.client ?? null,
      options.finDePeriode ?? false,
      options.resilieLe ?? null,
    ],
  );

const etat = async (client) => {
  const { rows } = await client.query(
    `select status, current_period_end, cancel_at_period_end, cancelled_at,
            provider, provider_subscription_id, provider_customer_id
       from public.subscriptions where organization_id = $1`,
    [ids.orgB],
  );
  return rows[0] ?? null;
};

const verrouillee = async (client) => {
  const { rows } = await client.query(
    'select app.organization_write_locked($1) as v',
    [ids.orgB],
  );
  return rows[0].v;
};

const dans = (jours) => new Date(Date.now() + jours * 86_400_000);

export async function run(client) {
  await client.query('savepoint suite_stripe');

  await client.query(
    `update public.payment_providers
     set is_client_selectable = true, is_active = true
     where code = 'stripe'`,
  );
  await client.query(
    'delete from public.subscription_payments where organization_id = $1',
    [ids.orgB],
  );
  await client.query(
    'delete from public.subscriptions where organization_id = $1',
    [ids.orgB],
  );
  await client.query(
    `update public.organizations set default_currency = 'EUR' where id = $1`,
    [ids.orgB],
  );

  // ===================================================================
  group('Stripe : le prix suit la devise de l organisation');
  // ===================================================================

  const enEuros = await ouvrir(client);
  check('le responsable ouvre une intention', enEuros.ok, enEuros.message ?? '');
  expectEqual('en euros', enEuros.value?.currency?.trim(), 'EUR');
  expectEqual('a 22 EUR hors taxe', Number(enEuros.value?.amount), 22);
  check(
    'l intention meurt avant la session Checkout',
    new Date(enEuros.value?.expires_at) <= dans(1 / 24 * 23.05),
    `${enEuros.value?.expires_at}`,
  );

  await client.query(
    `update public.organizations set default_currency = 'GNF' where id = $1`,
    [ids.orgB],
  );
  const enFrancs = await ouvrir(client);
  expectEqual('une ferme en francs guineens paie en euros', enFrancs.value?.currency?.trim(), 'EUR');
  expectEqual('toujours 22 EUR', Number(enFrancs.value?.amount), 22);
  check(
    'la meme intention est reprise',
    enFrancs.value?.reference === enEuros.value?.reference,
  );

  await client.query(
    `update public.organizations set default_currency = 'EUR' where id = $1`,
    [ids.orgB],
  );
  const reprise = await ouvrir(client);
  expectEqual(
    'revenir a l euro reprend la premiere intention',
    reprise.value?.reference,
    enEuros.value?.reference,
  );

  const reference = enEuros.value?.reference;

  // ===================================================================
  group('Stripe : la synchronisation ne cree jamais d abonnement');
  // ===================================================================

  const sansLigne = await synchroniser(client, 'evt_t_0', 'active', { reference });
  expectEqual(
    'sans abonnement en base, rien n est cree',
    sansLigne.value?.reason,
    'no_subscription',
  );
  check('et la base reste vide', (await etat(client)) === null);

  // ===================================================================
  group('Stripe : l essai reste a Wousson, le premier paiement le remplace');
  // ===================================================================

  const finEssai = dans(10);
  await client.query(
    `insert into public.subscriptions
       (organization_id, plan_id, status, current_period_start,
        current_period_end, trial_ends_at, provider)
     select $1, p.id, 'trialing', now() - interval '4 days', $2, $2, 'manual'
       from public.plans p where p.code = 'standard'`,
    [ids.orgB, finEssai],
  );

  const pendantEssai = await ouvrir(client);
  expectEqual(
    'l intention porte la fin de l essai',
    new Date(pendantEssai.value?.trial_end).getTime(),
    finEssai.getTime(),
  );

  // L'essai est celui de Wousson (ADR-023, ADR-054) : un essai que le
  // fournisseur dirait avoir ouvert ne relie rien et n'annule rien.
  const lien = await synchroniser(client, 'evt_t_1', 'trialing', {
    reference,
    client: 'cus_test_1',
  });
  expectEqual('un essai du fournisseur est ignore', lien.value?.reason, 'provider_trial_ignored');

  const apresLien = await etat(client);
  expectEqual('toujours en essai', apresLien?.status, 'trialing');
  expectEqual('rien n est relie', apresLien?.provider_subscription_id, null);
  expectEqual(
    'la fin d essai n a pas bouge',
    apresLien?.current_period_end?.getTime(),
    finEssai.getTime(),
  );

  const { rows: intention } = await client.query(
    'select status, failure_reason from public.subscription_payments where reference = $1',
    [reference],
  );
  expectEqual('l intention reste ouverte', intention[0]?.status, 'pending');

  // Le premier paiement : l'abonnement commence ce jour-la, les jours
  // d'essai restants ne se reportent pas (option A).
  const finPremier = dans(30);
  const premierPaiement = await regler(
    client, 'evt_t_2', reference, 'in_test_t', finPremier, 'sub_test_1',
  );
  check('le premier paiement est regle', premierPaiement.value?.applied === true, premierPaiement.value?.reason ?? premierPaiement.message ?? '');
  const apresPaiementInitial = await etat(client);
  expectEqual('actif', apresPaiementInitial?.status, 'active');
  expectEqual('relie au fournisseur', apresPaiementInitial?.provider_subscription_id, 'sub_test_1');
  expectEqual(
    'la periode est celle du fournisseur, pas l essai prolonge',
    apresPaiementInitial?.current_period_end?.getTime(),
    finPremier.getTime(),
  );
  await synchroniser(client, 'evt_t_3', 'active', { client: 'cus_test_1' });
  expectEqual('client enregistre', (await etat(client))?.provider_customer_id, 'cus_test_1');

  // ===================================================================
  group('Stripe : un seul abonnement a la fois');
  // ===================================================================

  const second = await ouvrir(client);
  check(
    'un second Checkout est refuse',
    !second.ok && second.code === INVALID && /déjà en cours/.test(second.message),
    second.message ?? 'accepte',
  );

  // ===================================================================
  group('Stripe : un renouvellement s applique une fois');
  // ===================================================================

  const finPayee = dans(40);
  const premier = await renouveler(client, 'evt_r_1', 'sub_test_1', 'in_test_1', finPayee);
  check('la facture payee est encaissee', premier.value?.applied === true, premier.value?.reason ?? premier.message ?? '');

  const apresPaiement = await etat(client);
  expectEqual('l abonnement est actif', apresPaiement?.status, 'active');
  expectEqual(
    'la fin de periode est celle de la facture',
    apresPaiement?.current_period_end?.getTime(),
    finPayee.getTime(),
  );

  const { rows: facture } = await client.query(
    `select payment_type, status, metadata ->> 'invoice_url' as url
       from public.subscription_payments
      where provider = 'stripe' and provider_payment_id = 'in_test_1'`,
  );
  expectEqual('une ligne de renouvellement', facture[0]?.payment_type, 'subscription_renewal');
  expectEqual('reglee', facture[0]?.status, 'succeeded');

  const rejoue = await renouveler(client, 'evt_r_1', 'sub_test_1', 'in_test_1', finPayee);
  expectEqual('le meme evenement rejoue est ignore', rejoue.value?.reason, 'already_applied');

  const doublon = await renouveler(client, 'evt_r_1b', 'sub_test_1', 'in_test_1', dans(70));
  expectEqual('la meme facture, autre evenement : ignoree', doublon.value?.reason, 'already_settled');

  const { rows: compte } = await client.query(
    `select count(*)::int as n from public.subscription_payments
      where provider = 'stripe' and provider_payment_id = 'in_test_1'`,
  );
  expectEqual('une seule ligne pour la facture', compte[0].n, 1);
  expectEqual(
    'et la periode n a pas double',
    (await etat(client))?.current_period_end?.getTime(),
    finPayee.getTime(),
  );

  const ancienne = await renouveler(client, 'evt_r_0', 'sub_test_1', 'in_test_0', dans(5));
  check('une facture ancienne arrivee tard s encaisse', ancienne.value?.applied === true);
  expectEqual(
    'sans raccourcir la periode',
    (await etat(client))?.current_period_end?.getTime(),
    finPayee.getTime(),
  );

  const inconnu = await renouveler(client, 'evt_r_x', 'sub_inconnu', 'in_test_x', dans(30));
  expectEqual('un abonnement inconnu ne cree rien', inconnu.value?.reason, 'unknown_subscription');

  // ===================================================================
  group('Stripe : sept jours de grace apres un impaye');
  // ===================================================================

  const impaye = await synchroniser(client, 'evt_p_1', 'past_due');
  expectEqual('l impaye est recopie', (await etat(client))?.status, 'past_due');
  check(
    'et journalise',
    JSON.stringify(impaye.value?.changes) === JSON.stringify(['past_due']),
    JSON.stringify(impaye.value),
  );
  expectEqual(
    'la synchronisation ne touche pas la periode',
    (await etat(client))?.current_period_end?.getTime(),
    finPayee.getTime(),
  );

  const impayeRejoue = await synchroniser(client, 'evt_p_1', 'past_due');
  expectEqual('rejoue : ignore', impayeRejoue.value?.reason, 'already_applied');

  const memeEtat = await synchroniser(client, 'evt_p_2', 'past_due');
  check(
    'le meme etat recu deux fois ne journalise rien',
    JSON.stringify(memeEtat.value?.changes) === '[]',
    JSON.stringify(memeEtat.value),
  );

  check('un impaye en cours de periode ne suspend pas', !(await verrouillee(client)));

  await client.query(
    `update public.subscriptions
        set current_period_start = now() - interval '40 days',
            current_period_end = now() - interval '3 days'
     where organization_id = $1`,
    [ids.orgB],
  );
  check('trois jours apres l echeance, la saisie reste ouverte', !(await verrouillee(client)));

  await client.query(
    `update public.subscriptions
        set current_period_start = now() - interval '40 days',
            current_period_end = now() - interval '8 days'
     where organization_id = $1`,
    [ids.orgB],
  );
  check('huit jours apres, elle est suspendue', await verrouillee(client));

  await client.query(
    `update public.subscriptions set current_period_end = $2 where organization_id = $1`,
    [ids.orgB, finPayee],
  );

  // ===================================================================
  group('Stripe : resilier passe par le portail');
  // ===================================================================

  const enBase = await asUser(client, ids.bManager, () =>
    tenter(client, 'select public.request_subscription_cancellation(true) as r'),
  );
  check(
    'la base seule refuse de resilier un abonnement pilote',
    !enBase.ok && enBase.code === INVALID && /Gérer mon abonnement/.test(enBase.message),
    enBase.message ?? 'accepte',
  );

  const portail = await asUser(client, ids.bManager, () =>
    tenter(client, 'select public.billing_portal_target() as r'),
  );
  expectEqual('le portail vise le client Stripe', portail.value?.customer_id, 'cus_test_1');

  const voisin = await asUser(client, ids.aManager, () =>
    tenter(client, 'select public.billing_portal_target($1) as r', [ids.orgB]),
  );
  expectEqual('le responsable d une autre organisation est refuse', voisin.code, DENIED);

  const programmee = await synchroniser(client, 'evt_c_1', 'active', { finDePeriode: true });
  check('la resiliation programmee est recopiee', programmee.value?.applied === true);
  expectEqual('fin de periode demandee', (await etat(client))?.cancel_at_period_end, true);
  check('la periode payee reste ouverte', !(await verrouillee(client)));

  await synchroniser(client, 'evt_c_2', 'cancelled', { resilieLe: new Date() });
  const resilie = await etat(client);
  expectEqual('resilie', resilie?.status, 'cancelled');
  check('avec sa date', resilie?.cancelled_at !== null);
  check('la saisie est suspendue', await verrouillee(client));

  // ===================================================================
  group('Stripe : se reabonner apres une resiliation');
  // ===================================================================

  const nouvelle = await ouvrir(client);
  check('un nouveau Checkout est permis', nouvelle.ok, nouvelle.message ?? '');

  const reabonne = await regler(
    client, 'evt_n_1', nouvelle.value?.reference, 'in_test_9', dans(30), 'sub_test_2',
  );
  check('le premier paiement rouvre', reabonne.value?.applied === true, reabonne.value?.reason ?? reabonne.message ?? '');

  const rouvert = await etat(client);
  expectEqual('actif', rouvert?.status, 'active');
  expectEqual('sur le nouvel abonnement', rouvert?.provider_subscription_id, 'sub_test_2');
  check('la saisie reprend', !(await verrouillee(client)));

  const { rows: lienFacture } = await client.query(
    `select metadata ->> 'invoice_url' as url from public.subscription_payments
      where reference = $1`,
    [nouvelle.value?.reference],
  );
  expectEqual('la facture est consultable', lienFacture[0]?.url, 'https://pay.stripe.test/facture');

  const perime = await synchroniser(client, 'evt_v_1', 'cancelled', {
    reference,
    abonnement: 'sub_test_1',
  });
  expectEqual(
    'un evenement de l ancien abonnement ne touche pas le nouveau',
    perime.value?.reason,
    'other_subscription_active',
  );
  expectEqual('toujours actif', (await etat(client))?.status, 'active');

  // ===================================================================
  group('Stripe : un remboursement retrouve sa facture');
  // ===================================================================

  const rembourse = await tenter(
    client,
    `select public.refund_subscription_payment(
              'stripe', 'evt_rf_1', null, 24, '{}'::jsonb, 'in_test_9') as r`,
  );
  check('rembourse sans reference', rembourse.value?.applied === true, rembourse.value?.reason ?? rembourse.message ?? '');

  // ===================================================================
  group('Stripe : un paiement en cours n est pas un echec');
  // ===================================================================

  await client.query(
    `insert into public.subscription_payments
       (organization_id, plan_id, provider, reference, amount, currency,
        billing_interval, expires_at)
     select $1, p.id, 'stripe', 'WSN-PPPPPP', 22, 'EUR', 'month',
            now() + interval '1 hour'
       from public.plans p where p.code = 'standard'`,
    [ids.orgB],
  );
  await client.query(
    `select public.fail_subscription_payment(
              'stripe', 'evt_pr_1', 'WSN-PPPPPP', 'processing', 'differe', '{}'::jsonb)`,
  );
  const { rows: enCours } = await client.query(
    `select event_type from public.subscription_events
      where provider = 'stripe' and provider_event_id = 'evt_pr_1'`,
  );
  expectEqual('journalise comme en cours', enCours[0]?.event_type, 'payment_processing');

  // ===================================================================
  group('Stripe : les fonctions du webhook restent au serveur');
  // ===================================================================

  for (const [nom, sql] of [
    ['record_provider_renewal',
     `select public.record_provider_renewal('stripe', 'evt_z', 'sub_test_2',
        'in_z', 1, 'EUR', now() + interval '1 year', '{}'::jsonb) as r`],
    ['sync_provider_subscription',
     `select public.sync_provider_subscription('stripe', 'evt_z', 'sub_test_2',
        'active') as r`],
    ['settle_subscription_payment',
     `select public.settle_subscription_payment('stripe', 'evt_z', 'WSN-PPPPPP',
        null, 22, 'EUR', '{}'::jsonb, now() + interval '1 year', null) as r`],
  ]) {
    const appel = await asUser(client, ids.bManager, () => tenter(client, sql));
    expectEqual(`${nom} est refusee a un client`, appel.code, DENIED);
  }

  await client.query('rollback to savepoint suite_stripe');
  await client.query('release savepoint suite_stripe');
}
