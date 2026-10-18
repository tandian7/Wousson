// Adaptateur Stripe : abonnement recurrent, Stripe pilote le cycle (ADR-038).
//
// LE WEBHOOK NE CROIT PAS LA CHARGE UTILE. Il n'en garde que le type et
// l'identifiant, puis relit l'objet chez Stripe dans une version d'API
// figee : la forme lue ne depend ni de la version du point de webhook, ni
// de l'ordre d'arrivee des evenements.

import {
  type CheckoutIntent,
  type HostedCheckout,
  type PaymentProvider,
  requireEnv,
  type SubscriptionStatus,
  type Verification,
  type WebhookEvent,
} from './provider.ts';
import { fromMinorUnits, toMinorUnits } from './money.ts';
import { verifyStripeSignature } from '../signature.ts';

const API = 'https://api.stripe.com/v1';

// Changer de version change la forme des objets relus : `invoice.subscription`
// et `charge.invoice` disparaissent apres celle-ci.
export const STRIPE_API_VERSION = '2024-06-20';

// Stripe refuse un essai qui finit dans moins de 48 heures. Cinq minutes de
// marge couvrent le temps entre ce calcul et la creation de la session.
const ESSAI_MINIMUM_MS = (48 * 60 + 5) * 60 * 1000;

type Objet = Record<string, unknown>;

async function stripe(
  path: string,
  init: { method?: string; form?: URLSearchParams; idempotencyKey?: string } = {},
): Promise<Objet> {
  const secret = Deno.env.get('STRIPE_SECRET_KEY');
  if (!secret) throw new Error('STRIPE_SECRET_KEY absente');

  const headers: Record<string, string> = {
    Authorization: `Bearer ${secret}`,
    'Stripe-Version': STRIPE_API_VERSION,
  };
  if (init.form) headers['Content-Type'] = 'application/x-www-form-urlencoded';
  if (init.idempotencyKey) headers['Idempotency-Key'] = init.idempotencyKey;

  const response = await fetch(`${API}${path}`, {
    method: init.method ?? (init.form ? 'POST' : 'GET'),
    headers,
    body: init.form,
  });

  if (!response.ok) {
    throw new Error(`Stripe ${path} : ${response.status} ${await response.text()}`);
  }
  return await response.json() as Objet;
}

/** `standard_month_eur` : la cle de recherche du prix Stripe d'un tarif. */
export function lookupKey(planCode: string, interval: string, currency: string): string {
  return `${planCode}_${interval}_${currency.toLowerCase()}`;
}

/** Le code du plan porte par une cle de recherche, ou `null`. */
export function planFromLookupKey(key: unknown): string | null {
  if (typeof key !== 'string') return null;
  return key.match(/^(.+)_(month|year)_[a-z]{3}$/)?.[1] ?? null;
}

const STATUTS: Record<string, SubscriptionStatus> = {
  trialing: 'trialing',
  active: 'active',
  past_due: 'past_due',
  // Impaye apres toutes les relances, si le tableau de bord le garde
  // ouvert au lieu de le resilier.
  unpaid: 'past_due',
  canceled: 'cancelled',
};

const iso = (secondes: unknown): string | null =>
  typeof secondes === 'number' ? new Date(secondes * 1000).toISOString() : null;

const texte = (valeur: unknown): string | null =>
  typeof valeur === 'string' ? valeur : null;

/** L'abonnement relu chez Stripe, traduit en etat neutre. */
export function readSubscription(event: WebhookEvent, abonnement: Objet): WebhookEvent {
  const statut = STATUTS[String(abonnement.status)];

  // `incomplete` : le premier paiement n'a pas abouti, Checkout le dit au
  // client. Rien a ecrire tant qu'il n'a pas paye.
  if (!statut) {
    return { ...event, outcome: 'ignored', reason: `statut ${abonnement.status}` };
  }

  const metadata = (abonnement.metadata ?? {}) as Record<string, string>;
  const items = (abonnement.items as { data?: Array<{ price?: Objet }> } | undefined)?.data;

  return {
    ...event,
    outcome: 'subscription',
    reference: event.reference ?? metadata.reference ?? null,
    providerSubscriptionId: texte(abonnement.id),
    providerCustomerId: texte(abonnement.customer),
    subscriptionStatus: statut,
    cancelAtPeriodEnd: abonnement.cancel_at_period_end === true,
    cancelledAt: iso(abonnement.canceled_at),
    planCode: planFromLookupKey(items?.[0]?.price?.lookup_key),
  };
}

/** Une facture relue chez Stripe : un premier paiement ou un renouvellement. */
export function readInvoice(event: WebhookEvent, facture: Objet): WebhookEvent | null {
  const abonnement = texte(facture.subscription);
  if (!abonnement) {
    return { ...event, outcome: 'ignored', reason: 'facture hors abonnement' };
  }

  // Une facture a zero : l'essai reporte. Rien n'est encaisse, c'est
  // l'abonnement qu'il faut relire. `null` le demande a l'appelant.
  if (facture.amount_paid === 0) return null;

  const lignes = (facture.lines as { data?: Array<Objet> } | undefined)?.data ?? [];
  const fins = lignes
    .filter((l) => l.type === 'subscription')
    .map((l) => (l.period as Objet | undefined)?.end)
    .filter((fin): fin is number => typeof fin === 'number');
  const fin = fins.length > 0 ? Math.max(...fins) : facture.period_end;

  const devise = String(facture.currency ?? '').toUpperCase();
  const details = (facture.subscription_details ?? {}) as { metadata?: Record<string, string> };

  return {
    ...event,
    outcome: 'succeeded',
    // SEULE LA FACTURE DE CREATION PORTE LA REFERENCE. Les renouvellements
    // gardent les metadonnees de l'abonnement : les lire reglerait encore
    // la premiere intention, et le mois paye serait perdu.
    reference: facture.billing_reason === 'subscription_create'
      ? details.metadata?.reference ?? null
      : null,
    providerPaymentId: texte(facture.id),
    providerSubscriptionId: abonnement,
    providerCustomerId: texte(facture.customer),
    amount: fromMinorUnits(Number(facture.amount_paid), devise),
    currency: devise,
    periodEnd: iso(fin),
    invoiceUrl: texte(facture.hosted_invoice_url),
  };
}

export const stripeProvider: PaymentProvider = {
  code: 'stripe',

  requiresHostedCheckout: true,

  missingForCheckout: () => requireEnv(['STRIPE_SECRET_KEY']),

  async createCheckout(intent: CheckoutIntent): Promise<HostedCheckout | null> {
    const cle = lookupKey(intent.planCode, intent.billingInterval, intent.currency);
    const prix = await stripe(
      `/prices?active=true&limit=1&lookup_keys[]=${encodeURIComponent(cle)}`,
    );
    const price = (prix.data as Objet[] | undefined)?.[0];
    if (!price) throw new Error(`aucun prix Stripe actif pour ${cle}`);

    // Un prix change d'un seul cote ne se facture pas en silence.
    const attendu = toMinorUnits(intent.amount, intent.currency);
    if (
      price.unit_amount !== attendu ||
      price.currency !== intent.currency.toLowerCase() ||
      !price.recurring
    ) {
      throw new Error(
        `le prix Stripe ${cle} vaut ${price.unit_amount} ${price.currency}, ` +
          `la base attend ${attendu} ${intent.currency.toLowerCase()}`,
      );
    }

    const form = new URLSearchParams({
      mode: 'subscription',
      // CE CHAMP EST LE LIEN AVEC NOTRE BASE.
      client_reference_id: intent.reference,
      success_url: intent.returnUrl,
      cancel_url: intent.cancelUrl,
      'line_items[0][price]': String(price.id),
      'line_items[0][quantity]': '1',
      'subscription_data[metadata][reference]': intent.reference,
      'subscription_data[metadata][organization_id]': intent.organizationId,
      'metadata[reference]': intent.reference,
      billing_address_collection: 'required',
      'tax_id_collection[enabled]': 'true',
    });

    if (Deno.env.get('STRIPE_AUTOMATIC_TAX') !== 'false') {
      form.set('automatic_tax[enabled]', 'true');
    }

    if (intent.customerId) {
      form.set('customer', intent.customerId);
      form.set('customer_update[address]', 'auto');
      form.set('customer_update[name]', 'auto');
    }

    const finEssai = intent.trialEnd ? Date.parse(intent.trialEnd) : NaN;
    if (finEssai - Date.now() > ESSAI_MINIMUM_MS) {
      form.set('subscription_data[trial_end]', String(Math.floor(finEssai / 1000)));
    }

    const session = await stripe('/checkout/sessions', {
      form,
      // Deux clics sur le meme bouton ne creent qu'une session.
      idempotencyKey: intent.idempotencyKey,
    });

    return { checkoutUrl: String(session.url), providerPaymentId: String(session.id) };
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
      data?: { object?: Objet };
    };

    const objet = event.data?.object ?? {};
    const base: WebhookEvent = {
      eventId: event.id ?? null,
      reference: null,
      providerPaymentId: null,
      amount: null,
      currency: null,
      outcome: 'ignored',
      reason: event.type,
    };

    switch (event.type) {
      case 'checkout.session.completed':
        if (objet.mode !== 'subscription') return base;
        return {
          ...base,
          outcome: 'subscription',
          reference: texte(objet.client_reference_id),
          providerSubscriptionId: texte(objet.subscription),
          reason: undefined,
        };

      case 'checkout.session.expired':
        return {
          ...base,
          outcome: 'cancelled',
          reference: texte(objet.client_reference_id),
          reason: 'session expirée',
        };

      case 'invoice.paid':
        return {
          ...base,
          outcome: 'succeeded',
          providerPaymentId: texte(objet.id),
          reason: undefined,
        };

      // La charge suit la version du compte, pas `STRIPE_API_VERSION` :
      // depuis 2025-03-31, l'abonnement d'une facture vit sous `parent`.
      case 'invoice.payment_failed':
        return {
          ...base,
          outcome: 'subscription',
          providerSubscriptionId: texte(objet.subscription) ??
            texte(
              ((objet.parent as Objet | undefined)?.subscription_details as Objet | undefined)
                ?.subscription,
            ),
          reason: undefined,
        };

      case 'customer.subscription.created':
      case 'customer.subscription.updated':
      case 'customer.subscription.deleted':
        return {
          ...base,
          outcome: 'subscription',
          providerSubscriptionId: texte(objet.id),
          reason: undefined,
        };

      case 'charge.refunded':
        return {
          ...base,
          outcome: 'refunded',
          providerPaymentId: texte(objet.id),
          reason: undefined,
        };

      default:
        return base;
    }
  },

  async finalize(event: WebhookEvent): Promise<WebhookEvent> {
    if (event.outcome === 'subscription') {
      if (!event.providerSubscriptionId) {
        return { ...event, outcome: 'ignored', reason: 'sans abonnement' };
      }
      const abonnement = await stripe(
        `/subscriptions/${encodeURIComponent(event.providerSubscriptionId)}`,
      );
      return readSubscription(event, abonnement);
    }

    if (event.outcome === 'succeeded' && event.providerPaymentId) {
      const facture = await stripe(
        `/invoices/${encodeURIComponent(event.providerPaymentId)}`,
      );
      const lue = readInvoice(event, facture);
      if (lue) return lue;

      const details = (facture.subscription_details ?? {}) as { metadata?: Record<string, string> };
      const abonnement = await stripe(
        `/subscriptions/${encodeURIComponent(String(facture.subscription))}`,
      );
      return readSubscription(
        { ...event, providerPaymentId: null, reference: details.metadata?.reference ?? null },
        abonnement,
      );
    }

    if (event.outcome === 'refunded' && event.providerPaymentId) {
      const charge = await stripe(
        `/charges/${encodeURIComponent(event.providerPaymentId)}`,
      );
      const facture = texte(charge.invoice);
      if (!facture) {
        return { ...event, outcome: 'ignored', reason: 'remboursement hors abonnement' };
      }
      const devise = String(charge.currency ?? '').toUpperCase();
      return {
        ...event,
        providerPaymentId: facture,
        amount: fromMinorUnits(Number(charge.amount_refunded), devise),
        currency: devise,
      };
    }

    return event;
  },

  async createPortal(customerId: string, returnUrl: string): Promise<string> {
    const session = await stripe('/billing_portal/sessions', {
      form: new URLSearchParams({ customer: customerId, return_url: returnUrl }),
    });
    return String(session.url);
  },
};
