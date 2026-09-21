// Adaptateur Orange Money.
//
// LE RAIL DOMINANT DU MARCHE GUINEEN, et le seul des trois qui facture en
// GNF. C'est aussi celui qui pose le probleme que la carte ne pose pas :
// une notification arrive avec un montant, un numero d'appelant et un
// identifiant de transaction. RIEN LA-DEDANS NE NOMME L'ORGANISATION QUI
// VIENT DE PAYER -- le comptable paie depuis son numero, le responsable
// depuis un autre. D'ou la reference (ADR-018), que le client fait voyager
// avec son argent et qui, elle, designe l'organisation.
//
// IL MARCHE SANS API SORTANTE, PAS SANS CONTRAT MARCHAND. Sans
// `ORANGE_MERCHANT_KEY`, [createCheckout] rend `null` : l'ecran affiche la
// reference et le numero a composer. Mais seul un marchand recoit des
// notifications signees : sans contrat, le webhook ne recoit rien et le
// reglement s'inscrit a la main par `set_subscription`.

import {
  type CheckoutIntent,
  type HostedCheckout,
  type PaymentProvider,
  requireEnv,
  type Verification,
  type WebhookEvent,
} from './provider.ts';
import { equalsConstantTime, hmacSha256Base64, hmacSha256Hex } from '../signature.ts';

function apiBase(): string {
  return Deno.env.get('ORANGE_API_BASE') ?? 'https://api.orange.com';
}

/**
 * En-tete qui porte la signature.
 *
 * CONFIGURABLE PARCE QUE LE CONTRAT VARIE. Orange ne publie pas un schema
 * unique : le nom de l'en-tete et la forme du condensat sont fixes par le
 * contrat marchand, pays par pays. Le figer dans le code obligerait a
 * deployer une fonction pour un nom d'en-tete.
 */
function signatureHeader(): string {
  return Deno.env.get('ORANGE_WEBHOOK_SIGNATURE_HEADER') ?? 'x-orange-signature';
}

async function accessToken(): Promise<string> {
  const id = Deno.env.get('ORANGE_CLIENT_ID');
  const secret = Deno.env.get('ORANGE_CLIENT_SECRET');
  if (!id || !secret) throw new Error('Orange Money non configure');

  const response = await fetch(`${apiBase()}/oauth/v3/token`, {
    method: 'POST',
    headers: {
      Authorization: `Basic ${btoa(`${id}:${secret}`)}`,
      'Content-Type': 'application/x-www-form-urlencoded',
    },
    body: 'grant_type=client_credentials',
  });

  if (!response.ok) {
    throw new Error(`Orange a refuse le jeton (${response.status})`);
  }

  const { access_token } = await response.json() as { access_token: string };
  return access_token;
}

export const orangeMoneyProvider: PaymentProvider = {
  code: 'orange_money',

  missingForCheckout: () =>
    requireEnv(['ORANGE_CLIENT_ID', 'ORANGE_CLIENT_SECRET', 'ORANGE_MERCHANT_KEY']),

  async createCheckout(intent: CheckoutIntent): Promise<HostedCheckout | null> {
    // PAS D'ERREUR ICI, un `null`. Le fournisseur reste utilisable par
    // reference tant que le contrat marchand n'existe pas.
    if (orangeMoneyProvider.missingForCheckout().length > 0) return null;

    const token = await accessToken();

    // TODO(PRODUCTION): `/dev/` est le chemin du bac a sable, et
    // ORANGE_API_BASE ne le remplace pas. Le rendre configurable (segment
    // pays du contrat marchand) avant de rouvrir Orange Money.
    const response = await fetch(`${apiBase()}/orange-money-webpay/dev/v1/webpayment`, {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${token}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        merchant_key: Deno.env.get('ORANGE_MERCHANT_KEY'),
        currency: intent.currency,
        // LA REFERENCE SERT D'ORDRE. Elle revient dans la notification,
        // et c'est elle qui designe l'organisation.
        order_id: intent.reference,
        // Orange attend un entier : le GNF n'a pas de centime, donc la
        // conversion est l'identite. `Math.round` garde la propriete si
        // une devise a deux decimales entrait dans le contrat.
        amount: Math.round(intent.amount),
        return_url: intent.returnUrl,
        cancel_url: intent.cancelUrl,
        notif_url: intent.notifyUrl,
        lang: 'fr',
        reference: intent.planLabel,
      }),
    });

    if (!response.ok) {
      const detail = await response.text();
      throw new Error(`Orange a refuse le paiement (${response.status}): ${detail}`);
    }

    const paiement = await response.json() as {
      payment_url?: string;
      pay_token?: string;
      notif_token?: string;
    };

    if (!paiement.payment_url) {
      throw new Error('Orange n a pas rendu de page de paiement');
    }

    return {
      checkoutUrl: paiement.payment_url,
      providerPaymentId: paiement.pay_token ?? intent.reference,
    };
  },

  async verify(request: Request, rawBody: string): Promise<Verification> {
    const secret = Deno.env.get('ORANGE_WEBHOOK_SECRET');
    // SECRET ABSENT : 503, JAMAIS UN PASSAGE. Une fonction ouverte ici se
    // prolonge un abonnement gratuitement.
    if (!secret) return 'unconfigured';

    const recue = request.headers.get(signatureHeader());
    if (!recue) return 'invalid';

    // Deux formes selon le contrat marchand. On accepte les deux plutot
    // que d'imposer un redeploiement pour un encodage.
    const nettoyee = recue.replace(/^sha256=/i, '').trim();
    const hex = await hmacSha256Hex(secret, rawBody);
    const b64 = await hmacSha256Base64(secret, rawBody);

    return equalsConstantTime(hex, nettoyee.toLowerCase()) ||
        equalsConstantTime(b64, nettoyee)
      ? 'ok'
      : 'invalid';
  },

  read(rawBody: string): WebhookEvent {
    const notification = JSON.parse(rawBody) as Record<string, unknown>;

    const lire = (...cles: string[]): string | null => {
      for (const cle of cles) {
        const valeur = notification[cle];
        if (typeof valeur === 'string' && valeur.length > 0) return valeur;
        if (typeof valeur === 'number') return String(valeur);
      }
      return null;
    };

    const reference = lire('order_id', 'reference', 'orderId');
    const providerPaymentId = lire('txnid', 'transaction_id', 'pay_token');

    const brut = lire('amount', 'montant');
    const devise = lire('currency', 'devise');

    const base = {
      // L'IDENTIFIANT DE TRANSACTION FAIT LA CLE D'IDEMPOTENCE. Sans lui,
      // une notification rejouee prolongerait une seconde fois.
      eventId: providerPaymentId,
      reference,
      providerPaymentId,
      amount: brut != null ? Number(brut) : null,
      currency: devise?.toUpperCase() ?? null,
    };

    const statut = (lire('status', 'statut') ?? '').toUpperCase();

    switch (statut) {
      case 'SUCCESS':
      case 'SUCCESSFUL':
      case 'SUCCESSFULL':
      case 'COMPLETED':
      case 'PAID':
        return { ...base, outcome: 'succeeded' };

      case 'PENDING':
      case 'INITIATED':
      case 'PROCESSING':
        return { ...base, outcome: 'processing', reason: statut };

      case 'CANCELLED':
      case 'CANCELED':
        return { ...base, outcome: 'cancelled', reason: statut };

      case 'FAILED':
      case 'FAILURE':
      case 'EXPIRED':
      case 'REJECTED':
        return { ...base, outcome: 'failed', reason: statut };

      default:
        // UN STATUT INCONNU N'EST PAS UNE REUSSITE. Le supposer
        // prolongerait un abonnement sur un mot qu'on n'a pas compris.
        return { ...base, outcome: 'ignored', reason: statut || 'sans statut' };
    }
  },
};
