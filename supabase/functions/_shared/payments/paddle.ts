// Adaptateur Paddle Billing (ADR-054).
//
// Paddle est marchand de référence : il encaisse, facture, applique la TVA,
// relance et rembourse. Cet adaptateur ne fait que trois choses : ouvrir une
// transaction au prix que la base a arrêté, vérifier la signature d'un
// webhook, et relire chez Paddle l'objet qu'un événement désigne. L'état
// écrit est celui de Paddle au moment de la relecture : deux événements
// arrivés à l'envers écrivent le même état.

import {
  type CheckoutIntent,
  type HostedCheckout,
  type PaymentProvider,
  type PublicCheckoutConfig,
  requireEnv,
  type SubscriptionStatus,
  type Verification,
  type WebhookEvent,
} from './provider.ts';
import { fromMinorUnits, toMinorUnits } from './money.ts';
import { verifyPaddleSignature } from '../signature.ts';

type Objet = Record<string, unknown>;

function api(): string {
  return Deno.env.get('PADDLE_ENVIRONMENT') === 'production'
    ? 'https://api.paddle.com'
    : 'https://sandbox-api.paddle.com';
}

/**
 * L'objet désigné n'existe pas chez Paddle : un événement de simulation, ou
 * venu d'un autre compte. Il ne deviendra jamais trouvable ; le rejouer ne
 * sert à rien.
 */
export class IntrouvableChezPaddle extends Error {}

async function paddle(path: string, body?: unknown): Promise<Objet> {
  const key = Deno.env.get('PADDLE_API_KEY');
  if (!key) throw new Error('PADDLE_API_KEY absente');

  const response = await fetch(`${api()}${path}`, {
    method: body === undefined ? 'GET' : 'POST',
    headers: {
      Authorization: `Bearer ${key}`,
      ...(body === undefined ? {} : { 'Content-Type': 'application/json' }),
    },
    body: body === undefined ? undefined : JSON.stringify(body),
  });

  if (response.status === 404) {
    await response.body?.cancel();
    throw new IntrouvableChezPaddle(`Paddle ${path} : introuvable`);
  }
  if (!response.ok) {
    // Le corps d'erreur de Paddle ne porte ni carte ni clé ; il nomme l'objet.
    throw new Error(`Paddle ${path} : ${response.status} ${await response.text()}`);
  }
  return ((await response.json()) as { data?: Objet }).data ?? {};
}

/** `PADDLE_PRICE_STANDARD_MONTH_EUR` : le prix Paddle d'un tarif. */
export function priceEnvName(planCode: string, interval: string, currency: string): string {
  return `PADDLE_PRICE_${planCode}_${interval}_${currency}`.toUpperCase();
}

/** Le code du plan d'un identifiant de prix, lu dans les variables `PADDLE_PRICE_*`. */
export function planFromPriceId(priceId: unknown, env: Record<string, string>): string | null {
  if (typeof priceId !== 'string') return null;
  for (const [name, value] of Object.entries(env)) {
    const match = name.match(/^PADDLE_PRICE_(.+)_(MONTH|YEAR)_[A-Z]{3}$/);
    if (match && value === priceId) return match[1].toLowerCase();
  }
  return null;
}

/**
 * Le jeton client et l'environnement que Paddle.js doit employer. Un jeton
 * `test_` ne sert qu'en bac a sable, un jeton `live_` qu'en production :
 * un jeton d'un autre environnement que celui de la cle serveur ouvrirait
 * une transaction que le navigateur ne retrouve pas, on ne le rend donc pas.
 */
export function publicConfig(env: {
  token?: string;
  environment?: string;
}): PublicCheckoutConfig | null {
  const token = env.token?.trim();
  if (!token) return null;
  const production = env.environment === 'production';
  if (!token.startsWith(production ? 'live_' : 'test_')) return null;
  return { clientToken: token, environment: production ? 'production' : 'sandbox' };
}

const texte = (valeur: unknown): string | null => (typeof valeur === 'string' ? valeur : null);

/**
 * Les statuts de Paddle, dans les quatre que la base accepte.
 *
 * `paused` devient `cancelled` : une pause est un choix du client, sans
 * relance, donc sans grâce ; la lecture seule vient tout de suite. La
 * reprise revient par webhook en `active`. L'ADR-054 disait `expired`, que
 * `sync_provider_subscription` ne reçoit pas : l'effet sur l'accès est le
 * même.
 */
const STATUTS: Record<string, SubscriptionStatus> = {
  trialing: 'trialing',
  active: 'active',
  past_due: 'past_due',
  paused: 'cancelled',
  canceled: 'cancelled',
};

/** L'abonnement relu chez Paddle, traduit en état neutre. */
export function readSubscription(
  event: WebhookEvent,
  abonnement: Objet,
  env: Record<string, string> = {},
): WebhookEvent {
  const statut = STATUTS[String(abonnement.status)];
  if (!statut) return { ...event, outcome: 'ignored', reason: `statut ${abonnement.status}` };

  const donnees = (abonnement.custom_data ?? {}) as Record<string, unknown>;
  const changement = (abonnement.scheduled_change ?? null) as Objet | null;
  const items = (abonnement.items ?? []) as Array<{ price?: Objet }>;

  return {
    ...event,
    outcome: 'subscription',
    reference: event.reference ?? texte(donnees.reference),
    providerSubscriptionId: texte(abonnement.id),
    providerCustomerId: texte(abonnement.customer_id),
    subscriptionStatus: statut,
    // Une résiliation programmée garde l'abonnement actif jusqu'à l'échéance
    // payée : l'accès court jusque-là.
    cancelAtPeriodEnd: changement?.action === 'cancel',
    cancelledAt: texte(abonnement.canceled_at),
    planCode: planFromPriceId(items[0]?.price?.id, env),
  };
}

/**
 * Une transaction relue chez Paddle : un premier paiement ou un
 * renouvellement. Seule une transaction terminée et rattachée à un
 * abonnement avance la période.
 */
export function readTransaction(event: WebhookEvent, transaction: Objet): WebhookEvent {
  if (transaction.status !== 'completed') {
    return { ...event, outcome: 'ignored', reason: `transaction ${transaction.status}` };
  }
  const abonnement = texte(transaction.subscription_id);
  if (!abonnement) return { ...event, outcome: 'ignored', reason: 'transaction hors abonnement' };

  const totaux = ((transaction.details as Objet | undefined)?.totals ?? {}) as Objet;
  const devise = String(transaction.currency_code ?? totaux.currency_code ?? '').toUpperCase();
  const periode = (transaction.billing_period ?? {}) as Objet;
  const donnees = (transaction.custom_data ?? {}) as Record<string, unknown>;

  // UNE TRANSACTION A ZERO N'EST PAS UN ENCAISSEMENT : un essai de Paddle
  // (les prix n'en portent plus, l'essai est celui de Wousson), ou un
  // coupon de 100 %. Elle ne prolonge rien et n'annule rien.
  const total = Number(totaux.grand_total ?? totaux.total);
  if (Number.isFinite(total) && total <= 0) {
    return { ...event, outcome: 'ignored', reason: 'transaction à zéro' };
  }

  // Une transaction que Wousson a ouverte (`api`, puis payée en
  // superposition : `web`) est un premier paiement et porte la référence ;
  // celles que Paddle crée lui-même (`subscription_recurring`,
  // `subscription_charge`...) héritent du custom_data mais sont des
  // renouvellements : l'abonnement désigne l'organisation.
  const origine = String(transaction.origin ?? '');
  const premier = origine === 'web' || origine === 'api';

  return {
    ...event,
    outcome: 'succeeded',
    reference: premier ? texte(donnees.reference) : null,
    providerPaymentId: texte(transaction.id),
    providerSubscriptionId: abonnement,
    providerCustomerId: texte(transaction.customer_id),
    amount: fromMinorUnits(Number(totaux.grand_total ?? totaux.total), devise),
    currency: devise,
    periodEnd: texte(periode.ends_at),
    reason: undefined,
  };
}

/** Relit chez Paddle l'objet qu'un événement désigne. */
async function relire(event: WebhookEvent): Promise<WebhookEvent> {
  if (event.outcome === 'subscription') {
    if (!event.providerSubscriptionId) return { ...event, outcome: 'ignored', reason: 'sans abonnement' };
    const abonnement = await paddle(`/subscriptions/${encodeURIComponent(event.providerSubscriptionId)}`);
    return readSubscription(event, abonnement, Deno.env.toObject());
  }

  if (event.outcome === 'succeeded' && event.providerPaymentId) {
    const transaction = await paddle(`/transactions/${encodeURIComponent(event.providerPaymentId)}`);
    return readTransaction(event, transaction);
  }

  return event;
}

export const paddleProvider: PaymentProvider = {
  code: 'paddle',

  requiresHostedCheckout: true,

  missingForCheckout: () => requireEnv(['PADDLE_API_KEY']),

  publicCheckoutConfig: () =>
    publicConfig({
      token: Deno.env.get('PADDLE_CLIENT_TOKEN'),
      environment: Deno.env.get('PADDLE_ENVIRONMENT'),
    }),

  async createCheckout(intent: CheckoutIntent): Promise<HostedCheckout | null> {
    const nom = priceEnvName(intent.planCode, intent.billingInterval, intent.currency);
    const priceId = Deno.env.get(nom);
    if (!priceId) throw new Error(`${nom} absente`);

    // Le prix de Paddle doit être celui de la base : le client n'envoie ni
    // montant ni devise, et un écart ne s'ouvre pas.
    const prix = await paddle(`/prices/${encodeURIComponent(priceId)}`);
    const unitaire = (prix.unit_price ?? {}) as Objet;
    const cycle = (prix.billing_cycle ?? {}) as Objet;
    const attendu = toMinorUnits(intent.amount, intent.currency);
    if (
      Number(unitaire.amount) !== attendu ||
      String(unitaire.currency_code).toUpperCase() !== intent.currency.toUpperCase() ||
      cycle.interval !== intent.billingInterval ||
      prix.status !== 'active'
    ) {
      throw new Error(
        `le prix Paddle ${nom} vaut ${unitaire.amount} ${unitaire.currency_code} par ${cycle.interval}, ` +
          `la base attend ${attendu} ${intent.currency} par ${intent.billingInterval}`,
      );
    }

    const transaction = await paddle('/transactions', {
      items: [{ price_id: priceId, quantity: 1 }],
      collection_mode: 'automatic',
      custom_data: { reference: intent.reference, organization_id: intent.organizationId },
      ...(intent.customerId ? { customer_id: intent.customerId } : {}),
    });

    const url = texte((transaction.checkout as Objet | undefined)?.url);
    if (!url) throw new Error('Paddle n’a pas rendu de lien de paiement (lien par défaut non configuré ?)');
    return { checkoutUrl: url, providerPaymentId: String(transaction.id) };
  },

  async verify(request: Request, rawBody: string): Promise<Verification> {
    const secret = Deno.env.get('PADDLE_WEBHOOK_SECRET');
    if (!secret) return 'unconfigured';

    const header = request.headers.get('paddle-signature');
    if (!header) return 'invalid';

    return (await verifyPaddleSignature(secret, header, rawBody)) ? 'ok' : 'invalid';
  },

  read(rawBody: string): WebhookEvent {
    const event = JSON.parse(rawBody) as { event_id?: string; event_type?: string; data?: Objet };
    const objet = event.data ?? {};
    const base: WebhookEvent = {
      eventId: event.event_id ?? null,
      reference: null,
      providerPaymentId: null,
      amount: null,
      currency: null,
      outcome: 'ignored',
      reason: event.event_type,
    };

    switch (event.event_type) {
      case 'subscription.created':
      case 'subscription.updated':
      case 'subscription.activated':
      case 'subscription.trialing':
      case 'subscription.past_due':
      case 'subscription.paused':
      case 'subscription.resumed':
      case 'subscription.canceled':
        return {
          ...base,
          outcome: 'subscription',
          providerSubscriptionId: texte(objet.id),
          reference: texte(((objet.custom_data ?? {}) as Objet).reference),
          reason: undefined,
        };

      case 'transaction.completed':
        return { ...base, outcome: 'succeeded', providerPaymentId: texte(objet.id), reason: undefined };

      default:
        return base;
    }
  },

  async finalize(event: WebhookEvent): Promise<WebhookEvent> {
    try {
      return await relire(event);
    } catch (error) {
      // 200 et non 503 : Paddle rejouerait sans fin un objet qui n'existe
      // pas, puis désactiverait la destination. Une panne, une clé refusée,
      // Paddle indisponible lèvent toujours : 503, Paddle réessaie, aucun
      // paiement ne se perd.
      if (error instanceof IntrouvableChezPaddle) {
        return { ...event, outcome: 'ignored', reason: 'introuvable chez Paddle' };
      }
      throw error;
    }
  },

  async createPortal(customerId: string, _returnUrl: string): Promise<string> {
    // Paddle ne renvoie pas vers une adresse de retour : le portail porte son
    // propre lien vers le site.
    const session = await paddle(`/customers/${encodeURIComponent(customerId)}/portal-sessions`, {});
    const url = texte(((session.urls as Objet | undefined)?.general as Objet | undefined)?.overview);
    if (!url) throw new Error('Paddle n’a pas rendu de lien de portail');
    return url;
  },
};
