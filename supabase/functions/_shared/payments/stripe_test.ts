// L'adaptateur Stripe, sans reseau : `fetch` est remplace par un faux qui
// rend des objets de la version d'API figee.
//
//   cd supabase/tests && npm run test:functions

import {
  lookupKey,
  planFromLookupKey,
  readInvoice,
  readSubscription,
  STRIPE_API_VERSION,
  stripeProvider,
} from './stripe.ts';
import type { CheckoutIntent, WebhookEvent } from './provider.ts';
import { hmacSha256Hex, verifyStripeSignature } from '../signature.ts';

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

const charge = (type: string, object: Record<string, unknown>) =>
  JSON.stringify({ id: 'evt_1', type, data: { object } });

type Appel = { url: string; init?: RequestInit };

/** Remplace `fetch` le temps d'un test ; rend les appels recus. */
async function avecStripe(
  reponses: Record<string, unknown>,
  test: (appels: Appel[]) => Promise<void>,
): Promise<void> {
  const original = globalThis.fetch;
  const appels: Appel[] = [];
  Deno.env.set('STRIPE_SECRET_KEY', 'sk_test_faux');
  globalThis.fetch = ((url: string, init?: RequestInit) => {
    appels.push({ url, init });
    const chemin = new URL(url).pathname.replace('/v1', '');
    const corps = reponses[chemin];
    if (corps === undefined) {
      return Promise.resolve(new Response('introuvable', { status: 404 }));
    }
    return Promise.resolve(new Response(JSON.stringify(corps), { status: 200 }));
  }) as typeof fetch;
  try {
    await test(appels);
  } finally {
    globalThis.fetch = original;
    Deno.env.delete('STRIPE_SECRET_KEY');
  }
}

// ---------------------------------------------------------------------
// Signature
// ---------------------------------------------------------------------

Deno.test('signature : une v1 valide passe, une fausse est refusee', async () => {
  const t = Math.floor(Date.now() / 1000);
  const v1 = await hmacSha256Hex('whsec_test', `${t}.corps`);
  vrai(await verifyStripeSignature('whsec_test', `t=${t},v1=${v1}`, 'corps'), 'valide');
  vrai(!(await verifyStripeSignature('whsec_test', `t=${t},v1=${'0'.repeat(64)}`, 'corps')), 'fausse');
  vrai(!(await verifyStripeSignature('whsec_test', `t=${t},v1=${v1}`, 'autre corps')), 'corps change');
});

Deno.test('signature : pendant une rotation, l une des deux v1 suffit', async () => {
  const t = Math.floor(Date.now() / 1000);
  const bonne = await hmacSha256Hex('whsec_nouveau', `${t}.corps`);
  const ancienne = await hmacSha256Hex('whsec_ancien', `${t}.corps`);
  vrai(
    await verifyStripeSignature('whsec_nouveau', `t=${t},v1=${ancienne},v1=${bonne}`, 'corps'),
    'la seconde v1 doit suffire',
  );
});

Deno.test('signature : une requete vieille de dix minutes est refusee', async () => {
  const t = Math.floor(Date.now() / 1000) - 600;
  const v1 = await hmacSha256Hex('whsec_test', `${t}.corps`);
  vrai(!(await verifyStripeSignature('whsec_test', `t=${t},v1=${v1}`, 'corps')), 'rejeu');
});

// ---------------------------------------------------------------------
// Lecture de la charge utile
// ---------------------------------------------------------------------

Deno.test('read : Checkout termine relie l abonnement', () => {
  const lu = stripeProvider.read(charge('checkout.session.completed', {
    mode: 'subscription',
    client_reference_id: 'WSN-ABCDEF',
    subscription: 'sub_1',
  }));
  egal(lu.outcome, 'subscription', 'outcome');
  egal(lu.reference, 'WSN-ABCDEF', 'reference');
  egal(lu.providerSubscriptionId, 'sub_1', 'abonnement');
});

Deno.test('read : un Checkout en mode paiement est ignore', () => {
  egal(
    stripeProvider.read(charge('checkout.session.completed', { mode: 'payment' })).outcome,
    'ignored',
    'mode paiement',
  );
});

Deno.test('read : chaque type utile garde son identifiant', () => {
  egal(stripeProvider.read(charge('invoice.paid', { id: 'in_1' })).providerPaymentId, 'in_1', 'facture');
  egal(
    stripeProvider.read(charge('invoice.payment_failed', { id: 'in_1', subscription: 'sub_1' }))
      .providerSubscriptionId,
    'sub_1',
    'echec',
  );
  egal(
    stripeProvider.read(
      charge('invoice.payment_failed', {
        id: 'in_1',
        parent: { subscription_details: { subscription: 'sub_1' } },
      }),
    ).providerSubscriptionId,
    'sub_1',
    'echec, version du compte posterieure a 2025-03-31',
  );
  egal(
    stripeProvider.read(charge('customer.subscription.deleted', { id: 'sub_1' })).providerSubscriptionId,
    'sub_1',
    'resiliation',
  );
  egal(stripeProvider.read(charge('charge.refunded', { id: 'ch_1' })).outcome, 'refunded', 'remboursement');
  egal(stripeProvider.read(charge('payment_intent.succeeded', { id: 'pi_1' })).outcome, 'ignored', 'autre type');
});

// ---------------------------------------------------------------------
// La facture relue
// ---------------------------------------------------------------------

const facture = (extra: Record<string, unknown> = {}) => ({
  id: 'in_1',
  subscription: 'sub_1',
  customer: 'cus_1',
  amount_paid: 2400,
  currency: 'eur',
  billing_reason: 'subscription_cycle',
  hosted_invoice_url: 'https://invoice.stripe.com/i/1',
  subscription_details: { metadata: { reference: 'WSN-ABCDEF' } },
  period_end: 1_700_000_000,
  lines: {
    data: [
      { type: 'subscription', period: { end: 1_800_000_000 } },
      { type: 'invoiceitem', period: { end: 1_900_000_000 } },
    ],
  },
  ...extra,
});

Deno.test('facture : un renouvellement ne porte jamais la reference', () => {
  const lu = readInvoice(evenement('succeeded'), facture())!;
  egal(lu.reference, null, 'reference');
  egal(lu.providerSubscriptionId, 'sub_1', 'abonnement');
  egal(lu.amount, 24, 'montant TTC en euros');
  egal(lu.currency, 'EUR', 'devise');
  egal(lu.periodEnd, new Date(1_800_000_000_000).toISOString(), 'fin de la ligne d abonnement');
  egal(lu.invoiceUrl, 'https://invoice.stripe.com/i/1', 'facture consultable');
});

Deno.test('facture : la creation porte la reference de l intention', () => {
  egal(
    readInvoice(evenement('succeeded'), facture({ billing_reason: 'subscription_create' }))!.reference,
    'WSN-ABCDEF',
    'reference',
  );
});

Deno.test('facture : a zero, elle renvoie vers l abonnement', () => {
  egal(readInvoice(evenement('succeeded'), facture({ amount_paid: 0 })), null, 'essai');
  egal(
    readInvoice(evenement('succeeded'), facture({ subscription: null }))!.outcome,
    'ignored',
    'hors abonnement',
  );
});

// ---------------------------------------------------------------------
// L'abonnement relu
// ---------------------------------------------------------------------

const abonnement = (extra: Record<string, unknown> = {}) => ({
  id: 'sub_1',
  customer: 'cus_1',
  status: 'active',
  cancel_at_period_end: false,
  canceled_at: null,
  metadata: { reference: 'WSN-ABCDEF' },
  items: { data: [{ price: { lookup_key: 'standard_month_eur' } }] },
  ...extra,
});

Deno.test('abonnement : les statuts Stripe deviennent neutres', () => {
  const statut = (status: string) => readSubscription(evenement('subscription'), abonnement({ status }));
  egal(statut('active').subscriptionStatus, 'active', 'actif');
  egal(statut('trialing').subscriptionStatus, 'trialing', 'essai');
  egal(statut('past_due').subscriptionStatus, 'past_due', 'impaye');
  egal(statut('unpaid').subscriptionStatus, 'past_due', 'impaye apres relances');
  egal(statut('canceled').subscriptionStatus, 'cancelled', 'resilie');
  egal(statut('incomplete').outcome, 'ignored', 'premier paiement pas abouti');
});

Deno.test('abonnement : resiliation, formule et reference', () => {
  const lu = readSubscription(
    evenement('subscription'),
    abonnement({ status: 'canceled', cancel_at_period_end: true, canceled_at: 1_800_000_000 }),
  );
  egal(lu.cancelAtPeriodEnd, true, 'fin de periode');
  egal(lu.cancelledAt, new Date(1_800_000_000_000).toISOString(), 'date');
  egal(lu.planCode, 'standard', 'formule');
  egal(lu.reference, 'WSN-ABCDEF', 'reference des metadonnees');
  egal(lu.providerCustomerId, 'cus_1', 'client');
});

Deno.test('cle de recherche : aller et retour', () => {
  egal(lookupKey('standard', 'month', 'EUR'), 'standard_month_eur', 'cle');
  egal(planFromLookupKey('pro_plus_year_eur'), 'pro_plus', 'plan compose');
  egal(planFromLookupKey(null), null, 'sans cle');
});

// ---------------------------------------------------------------------
// Relecture et creation, contre un faux Stripe
// ---------------------------------------------------------------------

Deno.test('finalize : une facture d essai relit l abonnement', async () => {
  await avecStripe(
    {
      '/invoices/in_0': facture({ id: 'in_0', amount_paid: 0, billing_reason: 'subscription_create' }),
      '/subscriptions/sub_1': abonnement({ status: 'trialing' }),
    },
    async (appels) => {
      const lu = await stripeProvider.finalize!(evenement('succeeded', { providerPaymentId: 'in_0' }));
      egal(lu.outcome, 'subscription', 'outcome');
      egal(lu.subscriptionStatus, 'trialing', 'statut');
      egal(lu.reference, 'WSN-ABCDEF', 'reference');
      egal(lu.providerPaymentId, null, 'aucun paiement');
      vrai(
        appels.every((a) => (a.init?.headers as Record<string, string>)['Stripe-Version'] === STRIPE_API_VERSION),
        'version figee sur chaque appel',
      );
    },
  );
});

Deno.test('finalize : un remboursement remonte a sa facture', async () => {
  await avecStripe(
    { '/charges/ch_1': { id: 'ch_1', invoice: 'in_1', amount_refunded: 2400, currency: 'eur' } },
    async () => {
      const lu = await stripeProvider.finalize!(evenement('refunded', { providerPaymentId: 'ch_1' }));
      egal(lu.providerPaymentId, 'in_1', 'facture');
      egal(lu.amount, 24, 'montant');
    },
  );
});

const intention = (extra: Partial<CheckoutIntent> = {}): CheckoutIntent => ({
  reference: 'WSN-ABCDEF',
  amount: 22,
  currency: 'EUR',
  idempotencyKey: 'cle-1',
  planLabel: 'Wousson',
  planCode: 'standard',
  billingInterval: 'month',
  organizationId: 'org-1',
  customerId: null,
  trialEnd: null,
  returnUrl: 'https://app.test/subscription',
  cancelUrl: 'https://app.test/subscription?cancelled=1',
  notifyUrl: 'https://api.test/stripe-webhook',
  ...extra,
});

const prixStripe = (unit_amount: number) => ({
  data: [{ id: 'price_1', unit_amount, currency: 'eur', recurring: { interval: 'month' } }],
});

Deno.test('checkout : un prix Stripe different de la base est refuse', async () => {
  await avecStripe({ '/prices': prixStripe(1700) }, async () => {
    let refuse = false;
    try {
      await stripeProvider.createCheckout(intention());
    } catch {
      refuse = true;
    }
    vrai(refuse, 'un prix de 17 EUR ne doit pas facturer un tarif de 22 EUR');
  });
});

Deno.test('checkout : abonnement, client repris, essai reporte', async () => {
  await avecStripe(
    {
      '/prices': prixStripe(2200),
      '/checkout/sessions': { id: 'cs_1', url: 'https://checkout.stripe.com/c/1' },
    },
    async (appels) => {
      const finEssai = new Date(Date.now() + 10 * 86_400_000).toISOString();
      const page = await stripeProvider.createCheckout(
        intention({ customerId: 'cus_1', trialEnd: finEssai }),
      );
      egal(page?.checkoutUrl, 'https://checkout.stripe.com/c/1', 'adresse');

      const session = appels.find((a) => a.url.endsWith('/checkout/sessions'))!;
      const form = new URLSearchParams(String(session.init?.body));
      egal(form.get('mode'), 'subscription', 'mode');
      egal(form.get('line_items[0][price]'), 'price_1', 'prix');
      egal(form.get('client_reference_id'), 'WSN-ABCDEF', 'reference');
      egal(form.get('subscription_data[metadata][reference]'), 'WSN-ABCDEF', 'reference sur l abonnement');
      egal(form.get('customer'), 'cus_1', 'client');
      egal(form.get('automatic_tax[enabled]'), 'true', 'TVA');
      egal(
        form.get('subscription_data[trial_end]'),
        String(Math.floor(Date.parse(finEssai) / 1000)),
        'essai',
      );
      egal(
        (session.init?.headers as Record<string, string>)['Idempotency-Key'],
        'cle-1',
        'idempotence',
      );
    },
  );
});

Deno.test('checkout : un essai de moins de 48 heures n est pas reporte', async () => {
  await avecStripe(
    {
      '/prices': prixStripe(2200),
      '/checkout/sessions': { id: 'cs_1', url: 'https://checkout.stripe.com/c/1' },
    },
    async (appels) => {
      await stripeProvider.createCheckout(
        intention({ trialEnd: new Date(Date.now() + 24 * 3_600_000).toISOString() }),
      );
      const session = appels.find((a) => a.url.endsWith('/checkout/sessions'))!;
      egal(new URLSearchParams(String(session.init?.body)).get('subscription_data[trial_end]'), null, 'essai');
    },
  );
});
