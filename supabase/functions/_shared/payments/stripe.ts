// Adaptateur Stripe.
//
// STRIPE NE SERT QU'UN CLIENT HORS ZONE : la Guinee n'est pas un pays
// vendeur Stripe, et le GNF n'est pas debitable depuis un compte de la
// region. C'est pourquoi `payment_providers` ne lui declare qu'EUR et USD,
// et pourquoi `start_subscription_checkout` le refuse tant qu'aucun tarif
// n'est publie dans l'une des deux.

import {
  type CheckoutIntent,
  type HostedCheckout,
  type PaymentProvider,
  requireEnv,
  type Verification,
  type WebhookEvent,
} from './provider.ts';
import { fromMinorUnits, toMinorUnits } from './money.ts';
import { verifyStripeSignature } from '../signature.ts';

const API = 'https://api.stripe.com/v1';

export const stripeProvider: PaymentProvider = {
  code: 'stripe',

  missingForCheckout: () => requireEnv(['STRIPE_SECRET_KEY']),

  async createCheckout(intent: CheckoutIntent): Promise<HostedCheckout | null> {
    const secret = Deno.env.get('STRIPE_SECRET_KEY');
    if (!secret) return null;

    // Formulaire, pas JSON : l'API Stripe n'accepte que
    // `application/x-www-form-urlencoded`.
    const form = new URLSearchParams({
      mode: 'payment',
      // CE CHAMP EST LE LIEN AVEC NOTRE BASE. Le webhook le relit tel quel
      // et n'a jamais a deviner de qui vient le paiement.
      client_reference_id: intent.reference,
      success_url: intent.returnUrl,
      cancel_url: intent.cancelUrl,
      'line_items[0][quantity]': '1',
      'line_items[0][price_data][currency]': intent.currency.toLowerCase(),
      'line_items[0][price_data][unit_amount]': String(
        toMinorUnits(intent.amount, intent.currency),
      ),
      'line_items[0][price_data][product_data][name]': intent.planLabel,
      'metadata[reference]': intent.reference,
      'metadata[organization_id]': intent.organizationId,
    });

    const response = await fetch(`${API}/checkout/sessions`, {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${secret}`,
        'Content-Type': 'application/x-www-form-urlencoded',
        // Deux clics sur le meme bouton ne creent qu'une session.
        'Idempotency-Key': intent.idempotencyKey,
      },
      body: form,
    });

    if (!response.ok) {
      const detail = await response.text();
      throw new Error(`Stripe a refuse la session (${response.status}): ${detail}`);
    }

    const session = await response.json() as {
      id: string;
      url: string;
      payment_intent?: string;
    };

    return { checkoutUrl: session.url, providerPaymentId: session.id };
  },

  async verify(request: Request, rawBody: string): Promise<Verification> {
    const secret = Deno.env.get('STRIPE_WEBHOOK_SECRET');
    if (!secret) return 'unconfigured';

    const header = request.headers.get('stripe-signature');
    if (!header) return 'invalid';

    return (await verifyStripeSignature(secret, header, rawBody))
      ? 'ok'
      : 'invalid';
  },

  read(rawBody: string): WebhookEvent {
    const event = JSON.parse(rawBody) as {
      id?: string;
      type?: string;
      data?: { object?: Record<string, unknown> };
    };

    const objet = event.data?.object ?? {};
    const eventId = event.id ?? null;

    // La reference voyage dans `client_reference_id` sur une session, dans
    // les metadonnees sur un remboursement -- Stripe ne recopie pas le
    // premier sur les objets `charge`.
    const metadata = (objet.metadata ?? {}) as Record<string, string>;
    const reference = (objet.client_reference_id as string | undefined) ??
      metadata.reference ?? null;

    const currency = (objet.currency as string | undefined)?.toUpperCase() ??
      null;

    const minor = (objet.amount_total ?? objet.amount_received ??
      objet.amount_refunded ?? objet.amount) as number | undefined;
    const amount = minor != null && currency
      ? fromMinorUnits(minor, currency)
      : null;

    const providerPaymentId =
      (objet.payment_intent as string | undefined) ??
        (objet.id as string | undefined) ?? null;

    const base = { eventId, reference, providerPaymentId, amount, currency };

    switch (event.type) {
      // `completed` NE VEUT PAS DIRE PAYE. Sur un moyen de paiement
      // asynchrone -- virement SEPA, Bancontact -- Stripe cloture la
      // session avec `payment_status: 'unpaid'` et n'encaisse que plus
      // tard. Prolonger ici donnerait un mois contre une promesse.
      case 'checkout.session.completed':
        return objet.payment_status === 'paid'
          ? { ...base, outcome: 'succeeded' }
          : { ...base, outcome: 'processing', reason: 'encaissement differe' };

      case 'checkout.session.async_payment_succeeded':
      case 'payment_intent.succeeded':
        return { ...base, outcome: 'succeeded' };

      case 'checkout.session.async_payment_failed':
      case 'payment_intent.payment_failed':
        return { ...base, outcome: 'failed', reason: 'refuse par Stripe' };

      case 'checkout.session.expired':
        return { ...base, outcome: 'cancelled', reason: 'session expiree' };

      case 'charge.refunded':
      case 'refund.created':
        return { ...base, outcome: 'refunded' };

      default:
        // Stripe emet des dizaines de types. En ignorer un n'est pas un
        // echec : on repond 200 et il n'y a rien a faire.
        return { ...base, outcome: 'ignored', reason: event.type };
    }
  },
};
