// L'adaptateur Paddle, sans réseau : `fetch` est remplacé par un faux qui
// rend les objets que Paddle rendrait (ADR-054).
//
//   cd supabase/tests && npm run test:functions

import { paddleProvider, planFromPriceId, priceEnvName, readSubscription, readTransaction } from './paddle.ts';
import type { CheckoutIntent, WebhookEvent } from './provider.ts';
import { hmacSha256Hex, verifyPaddleSignature } from '../signature.ts';

function egal<T>(obtenu: T, attendu: T, message: string): void {
  if (JSON.stringify(obtenu) !== JSON.stringify(attendu)) {
    throw new Error(`${message} : attendu ${JSON.stringify(attendu)}, obtenu ${JSON.stringify(obtenu)}`);
  }
}

function vrai(condition: boolean, message: string): void {
  if (!condition) throw new Error(message);
}

const evenement = (outcome: WebhookEvent['outcome'], extra: Partial<WebhookEvent> = {}): WebhookEvent => ({
  eventId: 'evt_1',
  reference: null,
  providerPaymentId: null,
  amount: null,
  currency: null,
  outcome,
  ...extra,
});

const charge = (event_type: string, data: Record<string, unknown>) =>
  JSON.stringify({ event_id: 'evt_01', event_type, occurred_at: '2026-12-10T10:00:00Z', data });

type Appel = { url: string; init?: RequestInit };

/** Remplace `fetch` le temps d'un test ; rend les appels reçus. */
async function avecPaddle(
  reponses: Record<string, unknown>,
  test: (appels: Appel[]) => Promise<void>,
  env: Record<string, string> = {},
): Promise<void> {
  const original = globalThis.fetch;
  const appels: Appel[] = [];
  const variables = { PADDLE_API_KEY: 'pdl_sdbx_faux', ...env };
  for (const [k, v] of Object.entries(variables)) Deno.env.set(k, v);
  globalThis.fetch = ((url: string, init?: RequestInit) => {
    appels.push({ url, init });
    const corps = reponses[`${init?.method ?? 'GET'} ${new URL(url).pathname}`];
    if (corps === undefined) return Promise.resolve(new Response('introuvable', { status: 404 }));
    return Promise.resolve(new Response(JSON.stringify({ data: corps }), { status: 200 }));
  }) as typeof fetch;
  try {
    await test(appels);
  } finally {
    globalThis.fetch = original;
    for (const k of Object.keys(variables)) Deno.env.delete(k);
  }
}

async function signer(secret: string, corps: string, ts = Math.floor(Date.now() / 1000)): Promise<string> {
  return `ts=${ts};h1=${await hmacSha256Hex(secret, `${ts}:${corps}`)}`;
}

// --- Signature ------------------------------------------------------------

Deno.test('signature : un h1 valide passe, un faux est refusé', async () => {
  const corps = charge('transaction.completed', { id: 'txn_1' });
  vrai(await verifyPaddleSignature('pdl_ntfset_secret', await signer('pdl_ntfset_secret', corps), corps), 'bonne signature');
  vrai(!(await verifyPaddleSignature('pdl_ntfset_secret', await signer('autre', corps), corps)), 'mauvais secret');
  vrai(!(await verifyPaddleSignature('pdl_ntfset_secret', await signer('pdl_ntfset_secret', corps), corps + ' ')),
    'corps modifié');
  vrai(!(await verifyPaddleSignature('pdl_ntfset_secret', 'h1=abc', corps)), 'sans horodatage');
});

Deno.test('signature : pendant une rotation, l’un des deux h1 suffit', async () => {
  const corps = '{}';
  const ts = Math.floor(Date.now() / 1000);
  const bon = await hmacSha256Hex('nouveau', `${ts}:${corps}`);
  vrai(await verifyPaddleSignature('nouveau', `ts=${ts};h1=deadbeef;h1=${bon}`, corps), 'un des deux h1');
});

Deno.test('signature : une requête vieille de dix minutes est refusée', async () => {
  const corps = '{}';
  const vieux = Math.floor(Date.now() / 1000) - 600;
  vrai(!(await verifyPaddleSignature('s', await signer('s', corps, vieux), corps)), 'trop ancienne');
});

Deno.test('verify : secret absent donne « non configuré », jamais un passage', async () => {
  Deno.env.delete('PADDLE_WEBHOOK_SECRET');
  const r = new Request('https://x', { method: 'POST', headers: { 'paddle-signature': 'ts=1;h1=a' } });
  egal(await paddleProvider.verify(r, '{}'), 'unconfigured', 'sans secret');

  Deno.env.set('PADDLE_WEBHOOK_SECRET', 's');
  try {
    egal(await paddleProvider.verify(new Request('https://x', { method: 'POST' }), '{}'), 'invalid', 'sans en-tête');
    const corps = '{"a":1}';
    const signe = new Request('https://x', { method: 'POST', headers: { 'Paddle-Signature': await signer('s', corps) } });
    egal(await paddleProvider.verify(signe, corps), 'ok', 'signé');
  } finally {
    Deno.env.delete('PADDLE_WEBHOOK_SECRET');
  }
});

// --- Lecture des événements -------------------------------------------------

Deno.test('read : chaque événement utile garde son identifiant et son event_id', () => {
  for (const type of ['subscription.created', 'subscription.updated', 'subscription.activated',
    'subscription.past_due', 'subscription.paused', 'subscription.canceled']) {
    const e = paddleProvider.read(charge(type, { id: 'sub_1', custom_data: { reference: 'WSN-1' } }));
    egal([e.outcome, e.providerSubscriptionId, e.eventId, e.reference], ['subscription', 'sub_1', 'evt_01', 'WSN-1'], type);
  }
  const t = paddleProvider.read(charge('transaction.completed', { id: 'txn_1' }));
  egal([t.outcome, t.providerPaymentId], ['succeeded', 'txn_1'], 'transaction terminée');
  egal(paddleProvider.read(charge('transaction.created', { id: 'txn_1' })).outcome, 'ignored', 'autre type ignoré');
});

// --- Statuts --------------------------------------------------------------

Deno.test('statuts : la correspondance de l’ADR-054', () => {
  const env = { PADDLE_PRICE_STANDARD_MONTH_EUR: 'pri_m', PADDLE_PRICE_STANDARD_YEAR_EUR: 'pri_y' };
  const lu = (status: string, extra: Record<string, unknown> = {}) =>
    readSubscription(evenement('subscription'), {
      id: 'sub_1', status, customer_id: 'ctm_1', items: [{ price: { id: 'pri_y' } }], ...extra,
    }, env);

  egal(lu('active').subscriptionStatus, 'active', 'actif');
  egal(lu('trialing').subscriptionStatus, 'trialing', 'essai');
  egal(lu('past_due').subscriptionStatus, 'past_due', 'impayé : la grâce s’applique');
  egal(lu('paused').subscriptionStatus, 'cancelled', 'pause : lecture seule tout de suite');
  egal(lu('canceled', { canceled_at: '2026-12-31T00:00:00Z' }).cancelledAt, '2026-12-31T00:00:00Z', 'fin datée');
  egal(lu('inconnu').outcome, 'ignored', 'statut inconnu ignoré');

  const programme = lu('active', { scheduled_change: { action: 'cancel', effective_at: '2027-01-10T00:00:00Z' } });
  egal([programme.subscriptionStatus, programme.cancelAtPeriodEnd], ['active', true],
    'résiliation programmée : actif jusqu’à l’échéance payée');

  egal(lu('active').planCode, 'standard', 'le plan vient de la variable du prix');
  egal(lu('active').providerCustomerId, 'ctm_1', 'le client Paddle est gardé pour le portail');
});

Deno.test('prix : nom de variable et lecture inverse', () => {
  egal(priceEnvName('standard', 'month', 'EUR'), 'PADDLE_PRICE_STANDARD_MONTH_EUR', 'nom');
  egal(planFromPriceId('pri_x', { PADDLE_PRICE_STANDARD_MONTH_EUR: 'pri_y' }), null, 'prix inconnu');
});

// --- Transactions ------------------------------------------------------------

const transaction = (extra: Record<string, unknown> = {}) => ({
  id: 'txn_1',
  status: 'completed',
  origin: 'web',
  subscription_id: 'sub_1',
  customer_id: 'ctm_1',
  currency_code: 'EUR',
  custom_data: { reference: 'WSN-1', organization_id: 'org' },
  billing_period: { starts_at: '2026-12-10T10:00:00Z', ends_at: '2027-01-10T10:00:00Z' },
  details: { totals: { subtotal: '2200', tax: '440', total: '2640', grand_total: '2640' } },
  ...extra,
});

Deno.test('transaction : le premier paiement porte la référence, le montant TTC et la fin de période', () => {
  const t = readTransaction(evenement('succeeded'), transaction());
  egal([t.outcome, t.reference, t.amount, t.currency, t.periodEnd, t.providerSubscriptionId],
    ['succeeded', 'WSN-1', 26.4, 'EUR', '2027-01-10T10:00:00Z', 'sub_1'], 'premier paiement');
});

Deno.test('transaction : un renouvellement ne porte jamais la référence', () => {
  const t = readTransaction(evenement('succeeded'), transaction({ origin: 'subscription_recurring' }));
  egal([t.outcome, t.reference], ['succeeded', null], 'renouvellement');
});

Deno.test('transaction : créée par l’API puis payée en superposition, c’est un premier paiement', () => {
  const t = readTransaction(evenement('succeeded'), transaction({ origin: 'api' }));
  egal([t.outcome, t.reference], ['succeeded', 'WSN-1'], 'origine api');
});

Deno.test('transaction : à zéro (essai ou coupon), journalisée et ignorée', () => {
  const t = readTransaction(evenement('succeeded'), transaction({
    details: { totals: { subtotal: '0', tax: '0', total: '0', grand_total: '0' } },
  }));
  egal([t.outcome, t.reason], ['ignored', 'transaction à zéro'], 'transaction à zéro');
});

Deno.test('transaction : inachevée ou hors abonnement, rien n’avance', () => {
  egal(readTransaction(evenement('succeeded'), transaction({ status: 'paid' })).outcome, 'ignored', 'pas terminée');
  egal(readTransaction(evenement('succeeded'), transaction({ subscription_id: null })).outcome, 'ignored', 'hors abonnement');
});

// --- Appels sortants -----------------------------------------------------------

const intention: CheckoutIntent = {
  reference: 'WSN-1',
  amount: 22,
  currency: 'EUR',
  idempotencyKey: 'k',
  planLabel: 'Standard',
  planCode: 'standard',
  billingInterval: 'month',
  organizationId: 'org-1',
  customerId: null,
  trialEnd: null,
  returnUrl: 'https://app/ok',
  cancelUrl: 'https://app/ko',
  notifyUrl: 'https://fn/paddle-webhook',
};

const prixPaddle = (amount: string, interval = 'month') => ({
  id: 'pri_m', status: 'active', unit_price: { amount, currency_code: 'EUR' }, billing_cycle: { interval, frequency: 1 },
});

Deno.test('checkout : au prix de la base, une transaction porte la référence et l’organisation', async () => {
  await avecPaddle({
    'GET /prices/pri_m': prixPaddle('2200'),
    'POST /transactions': { id: 'txn_9', checkout: { url: 'https://pay.wousson.test/?_ptxn=txn_9' } },
  }, async (appels) => {
    const page = await paddleProvider.createCheckout(intention);
    egal(page, { checkoutUrl: 'https://pay.wousson.test/?_ptxn=txn_9', providerPaymentId: 'txn_9' }, 'page');
    const corps = JSON.parse(String(appels[1].init?.body));
    egal(corps.custom_data, { reference: 'WSN-1', organization_id: 'org-1' }, 'customData');
    egal(corps.items, [{ price_id: 'pri_m', quantity: 1 }], 'un seul article');
    vrai(appels.every((a) => a.url.startsWith('https://sandbox-api.paddle.com/')), 'bac à sable par défaut');
  }, { PADDLE_PRICE_STANDARD_MONTH_EUR: 'pri_m' });
});

Deno.test('checkout : un prix Paddle différent de la base ne s’ouvre pas', async () => {
  await avecPaddle({ 'GET /prices/pri_m': prixPaddle('1900') }, async (appels) => {
    let refus = '';
    try {
      await paddleProvider.createCheckout(intention);
    } catch (e) {
      refus = String(e);
    }
    vrai(refus.includes('la base attend 2200'), 'écart refusé');
    egal(appels.length, 1, 'aucune transaction créée');
  }, { PADDLE_PRICE_STANDARD_MONTH_EUR: 'pri_m' });
});

Deno.test('checkout : sans variable de prix, rien ne part', async () => {
  await avecPaddle({}, async (appels) => {
    let refus = '';
    try {
      await paddleProvider.createCheckout(intention);
    } catch (e) {
      refus = String(e);
    }
    vrai(refus.includes('PADDLE_PRICE_STANDARD_MONTH_EUR absente'), 'variable nommée');
    egal(appels.length, 0, 'aucun appel');
  });
});

Deno.test('finalize : l’état écrit est celui relu chez Paddle, pas celui du message', async () => {
  await avecPaddle({
    'GET /subscriptions/sub_1': { id: 'sub_1', status: 'past_due', customer_id: 'ctm_1', items: [] },
  }, async () => {
    // Le message dit « activé », Paddle dit « impayé » : l'impayé gagne.
    const e = await paddleProvider.finalize!(paddleProvider.read(charge('subscription.activated', { id: 'sub_1', status: 'active' })));
    egal(e.subscriptionStatus, 'past_due', 'relu');
  });
});

Deno.test('portail : lien généré côté serveur pour le client Paddle', async () => {
  await avecPaddle({
    'POST /customers/ctm_1/portal-sessions': { urls: { general: { overview: 'https://customer-portal.paddle.com/x' } } },
  }, async () => {
    egal(await paddleProvider.createPortal!('ctm_1', 'https://app'), 'https://customer-portal.paddle.com/x', 'lien');
  });
});

Deno.test('production : l’API de production seulement si on le dit', async () => {
  await avecPaddle({ 'GET /subscriptions/sub_1': { id: 'sub_1', status: 'active', items: [] } }, async (appels) => {
    await paddleProvider.finalize!(evenement('subscription', { providerSubscriptionId: 'sub_1' }));
    vrai(appels[0].url.startsWith('https://api.paddle.com/'), 'production');
  }, { PADDLE_ENVIRONMENT: 'production' });
});

// --- Un objet inconnu de Paddle ------------------------------------------------

Deno.test('finalize : un objet introuvable chez Paddle est ignoré, pas rejoué', async () => {
  await avecPaddle({}, async () => {
    const e = await paddleProvider.finalize!(evenement('subscription', { providerSubscriptionId: 'sub_inconnu' }));
    egal([e.outcome, e.reason], ['ignored', 'introuvable chez Paddle'], 'abonnement inconnu');
    const t = await paddleProvider.finalize!(evenement('succeeded', { providerPaymentId: 'txn_inconnu' }));
    egal(t.outcome, 'ignored', 'transaction inconnue');
  });
});

Deno.test('finalize : une panne de Paddle lève toujours, pour que Paddle réessaie', async () => {
  const original = globalThis.fetch;
  Deno.env.set('PADDLE_API_KEY', 'pdl_sdbx_faux');
  globalThis.fetch = (() => Promise.resolve(new Response('indisponible', { status: 500 }))) as typeof fetch;
  try {
    let leve = false;
    try {
      await paddleProvider.finalize!(evenement('subscription', { providerSubscriptionId: 'sub_1' }));
    } catch {
      leve = true;
    }
    vrai(leve, 'une erreur 500 n’est pas un objet introuvable');
  } finally {
    globalThis.fetch = original;
    Deno.env.delete('PADDLE_API_KEY');
  }
});

Deno.test('webhook : la simulation « AeroEdit » de Paddle reçoit 200, sans rien écrire', async () => {
  // Les variables du serveur se lisent au chargement : on les pose avant.
  Deno.env.set('SUPABASE_URL', 'https://wousson.invalid');
  Deno.env.set('SUPABASE_SERVICE_ROLE_KEY', 'cle-de-test');
  Deno.env.set('PADDLE_WEBHOOK_SECRET', 'pdl_ntfset_test');
  const { handleWebhook } = await import('./webhook.ts');

  const corps = charge('subscription.created', {
    id: 'sub_01hv8y5ehszzq0yv20ttx3166y',
    status: 'active',
    customer_id: 'ctm_01hv8wt8nffez4p2t6typn4a5j',
    items: [{ price: { id: 'pri_01gsz8x8sawmvhz1pv30nge1ke', unit_price: { currency_code: 'USD' } } }],
    custom_data: null,
  });
  await avecPaddle({}, async (appels) => {
    const reponse = await handleWebhook(paddleProvider, new Request('https://fn/paddle-webhook', {
      method: 'POST',
      headers: { 'Paddle-Signature': await signer('pdl_ntfset_test', corps) },
      body: corps,
    }));
    egal(reponse.status, 200, 'Paddle ne rejoue pas');
    egal((await reponse.json()).ignored, true, 'ignoré');
    vrai(appels.every((a) => a.url.includes('paddle.com')), 'aucun appel à la base');
  });
  for (const k of ['SUPABASE_URL', 'SUPABASE_SERVICE_ROLE_KEY', 'PADDLE_WEBHOOK_SECRET']) Deno.env.delete(k);
});
