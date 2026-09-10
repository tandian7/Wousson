// Adaptateur PayPal.
//
// PAYPAL NE CONNAIT PAS LE FRANC GUINEEN. Ce n'est pas une restriction de
// compte, c'est l'absence de la devise dans sa liste : aucun ordre ne peut
// etre libelle en GNF. `payment_providers` ne lui declare donc qu'EUR et
// USD, et tant qu'aucun tarif n'est publie dans l'une des deux,
// `start_subscription_checkout` refuse avant que le client ne parte.
//
// UN ORDRE APPROUVE N'EST PAS UN ORDRE ENCAISSE. PayPal cree l'ordre,
// l'acheteur l'approuve, et l'argent ne bouge que si LE MARCHAND capture.
// Personne d'autre ne peut le faire, et un ordre approuve mais jamais
// capture expire en silence -- le client aurait paye pour rien. C'est ce
// que fait [finalize], depuis le webhook et non depuis le retour du
// navigateur : un acheteur qui ferme son onglet apres avoir approuve doit
// etre encaisse quand meme.
//
// LA SIGNATURE SE VERIFIE PAR APPEL SORTANT. PayPal ne pose pas de HMAC :
// il faut lui repasser les en-tetes et le corps recus. C'est plus lent
// qu'un HMAC local, et c'est le seul moyen offert.

import {
  type CheckoutIntent,
  type HostedCheckout,
  type PaymentProvider,
  requireEnv,
  type Verification,
  type WebhookEvent,
} from './provider.ts';
import { toDecimalString } from './money.ts';

/** Bac a sable ou production, jamais melanges. */
function apiBase(): string {
  return Deno.env.get('PAYPAL_API_BASE') ?? 'https://api-m.sandbox.paypal.com';
}

async function accessToken(): Promise<string> {
  const id = Deno.env.get('PAYPAL_CLIENT_ID');
  const secret = Deno.env.get('PAYPAL_CLIENT_SECRET');
  if (!id || !secret) throw new Error('PayPal non configure');

  const response = await fetch(`${apiBase()}/v1/oauth2/token`, {
    method: 'POST',
    headers: {
      Authorization: `Basic ${btoa(`${id}:${secret}`)}`,
      'Content-Type': 'application/x-www-form-urlencoded',
    },
    body: 'grant_type=client_credentials',
  });

  if (!response.ok) {
    throw new Error(`PayPal a refuse le jeton (${response.status})`);
  }

  const { access_token } = await response.json() as { access_token: string };
  return access_token;
}

/**
 * Le motif que [read] pose sur un ordre approuve, et que [finalize] relit
 * pour savoir qu'il lui reste un geste a faire.
 */
const ORDRE_APPROUVE = 'ordre approuve';

export const paypalProvider: PaymentProvider = {
  code: 'paypal',

  missingForCheckout: () =>
    requireEnv(['PAYPAL_CLIENT_ID', 'PAYPAL_CLIENT_SECRET']),

  async createCheckout(intent: CheckoutIntent): Promise<HostedCheckout | null> {
    if (paypalProvider.missingForCheckout().length > 0) return null;

    const token = await accessToken();

    const response = await fetch(`${apiBase()}/v2/checkout/orders`, {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${token}`,
        'Content-Type': 'application/json',
        'PayPal-Request-Id': intent.idempotencyKey,
      },
      body: JSON.stringify({
        intent: 'CAPTURE',
        purchase_units: [{
          // `custom_id` EST LE LIEN AVEC NOTRE BASE, et PayPal le recopie
          // sur la capture. `invoice_id` aurait paru plus naturel, mais il
          // est unique chez PayPal a vie : un second essai contre la meme
          // reference serait rejete.
          custom_id: intent.reference,
          reference_id: intent.reference,
          description: intent.planLabel,
          amount: {
            currency_code: intent.currency,
            value: toDecimalString(intent.amount, intent.currency),
          },
        }],
        application_context: {
          return_url: intent.returnUrl,
          cancel_url: intent.cancelUrl,
          user_action: 'PAY_NOW',
        },
      }),
    });

    if (!response.ok) {
      const detail = await response.text();
      throw new Error(`PayPal a refuse l ordre (${response.status}): ${detail}`);
    }

    const order = await response.json() as {
      id: string;
      links: { rel: string; href: string }[];
    };

    const approve = order.links?.find((l) => l.rel === 'approve')?.href;
    if (!approve) throw new Error('PayPal n a pas rendu de lien de paiement');

    return { checkoutUrl: approve, providerPaymentId: order.id };
  },

  async verify(request: Request, rawBody: string): Promise<Verification> {
    const webhookId = Deno.env.get('PAYPAL_WEBHOOK_ID');
    if (
      !webhookId || requireEnv(['PAYPAL_CLIENT_ID', 'PAYPAL_CLIENT_SECRET'])
          .length > 0
    ) {
      return 'unconfigured';
    }

    const entetes = {
      transmission_id: request.headers.get('paypal-transmission-id'),
      transmission_time: request.headers.get('paypal-transmission-time'),
      cert_url: request.headers.get('paypal-cert-url'),
      auth_algo: request.headers.get('paypal-auth-algo'),
      transmission_sig: request.headers.get('paypal-transmission-sig'),
    };

    if (Object.values(entetes).some((v) => !v)) return 'invalid';

    const token = await accessToken();
    const response = await fetch(
      `${apiBase()}/v1/notifications/verify-webhook-signature`,
      {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${token}`,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({
          ...entetes,
          webhook_id: webhookId,
          // LE CORPS DOIT ETRE REINJECTE TEL QUEL, comme objet. PayPal
          // resigne ce qu'on lui donne : une reserialisation qui reordonne
          // les cles invaliderait une signature pourtant bonne.
          webhook_event: JSON.parse(rawBody),
        }),
      },
    );

    if (!response.ok) return 'invalid';

    const { verification_status } = await response.json() as {
      verification_status: string;
    };
    return verification_status === 'SUCCESS' ? 'ok' : 'invalid';
  },

  read(rawBody: string): WebhookEvent {
    const event = JSON.parse(rawBody) as {
      id?: string;
      event_type?: string;
      resource?: Record<string, unknown>;
    };

    const resource = event.resource ?? {};
    const montant = (resource.amount ?? resource.seller_receivable_breakdown ??
      {}) as { currency_code?: string; value?: string };

    const purchase = (resource.purchase_units as
      | { custom_id?: string; reference_id?: string }[]
      | undefined)?.[0];

    const reference = (resource.custom_id as string | undefined) ??
      purchase?.custom_id ?? purchase?.reference_id ?? null;

    const base = {
      eventId: event.id ?? null,
      reference,
      providerPaymentId: (resource.id as string | undefined) ?? null,
      amount: montant.value != null ? Number(montant.value) : null,
      currency: montant.currency_code ?? null,
    };

    switch (event.event_type) {
      case 'PAYMENT.CAPTURE.COMPLETED':
        return { ...base, outcome: 'succeeded' };

      case 'CHECKOUT.ORDER.APPROVED':
        // APPROUVE N'EST PAS ENCAISSE. L'acheteur a valide, la capture
        // reste a faire ; prolonger ici donnerait un mois sans argent.
        return { ...base, outcome: 'processing', reason: ORDRE_APPROUVE };

      case 'PAYMENT.CAPTURE.DENIED':
      case 'PAYMENT.CAPTURE.DECLINED':
        return { ...base, outcome: 'failed', reason: 'refuse par PayPal' };

      case 'CHECKOUT.ORDER.VOIDED':
        return { ...base, outcome: 'cancelled', reason: 'ordre abandonne' };

      case 'PAYMENT.CAPTURE.REFUNDED':
      case 'PAYMENT.CAPTURE.REVERSED':
        return { ...base, outcome: 'refunded' };

      default:
        return { ...base, outcome: 'ignored', reason: event.event_type };
    }
  },

  async finalize(event: WebhookEvent): Promise<WebhookEvent> {
    // Seul l'ordre approuve demande un geste. Une capture deja aboutie, un
    // refus, un remboursement : il n'y a rien de plus a faire.
    if (event.reason !== ORDRE_APPROUVE || !event.providerPaymentId) {
      return event;
    }

    const response = await fetch(
      `${apiBase()}/v2/checkout/orders/${event.providerPaymentId}/capture`,
      {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${await accessToken()}`,
          'Content-Type': 'application/json',
          // Un webhook rejoue ne capture pas deux fois. L'identifiant de
          // l'ordre est stable : c'est ce qui rend le rejeu inoffensif.
          'PayPal-Request-Id': `capture-${event.providerPaymentId}`,
        },
        // L'API exige un corps, meme vide.
        body: '{}',
      },
    );

    if (response.ok) {
      // ENCAISSE, MAIS PAS ENCORE PROLONGE. C'est
      // `PAYMENT.CAPTURE.COMPLETED` qui etend la periode, comme pour
      // n'importe quel autre fournisseur : un seul chemin de reglement, et
      // un seul index unique pour le garder.
      return { ...event, reason: 'capture demandee' };
    }

    // 5xx OU JETON REFUSE : ON LEVE. Le webhook repond 503 et PayPal
    // rejoue. Consigner un echec ici laisserait un ordre approuve sans
    // capture, donc un client debite de rien qui se croit abonne.
    if (response.status >= 500 || response.status === 401) {
      throw new Error(`PayPal n a pas capture (${response.status})`);
    }

    const detail = await response.text();

    // DEJA CAPTURE N'EST PAS UN ECHEC : c'est le rejeu du meme evenement,
    // ou notre propre reprise apres une reponse perdue.
    if (detail.includes('ORDER_ALREADY_CAPTURED')) {
      return { ...event, reason: 'deja capture' };
    }

    // Tout autre refus est definitif -- moyen decline, ordre expire. Le
    // consigner arrete les rejeux et le dit a l'ecran, au lieu de laisser
    // « en attente » devant un paiement qui n'arrivera jamais.
    console.error(`[paypal] capture refusee (${response.status}) : ${detail}`);
    return {
      ...event,
      outcome: 'failed',
      reason: detail.includes('INSTRUMENT_DECLINED')
        ? 'moyen de paiement refuse'
        : 'capture refusee par PayPal',
    };
  },
};
