// L'API interne de paiement : un seul point d'entree pour les trois
// fournisseurs.
//
// CE QUE LE CLIENT ENVOIE, EN ENTIER :
//
//     { "provider": "orange_money", "plan_code": "standard" }
//
// Plus, pour une formule annuelle, `"billing_interval": "year"` (`month` par
// defaut) : une periodicite, jamais un montant.
//
// Ni montant, ni devise, ni statut. Il n'a aucun moyen d'en proposer : le
// tarif est lu dans `plan_prices`, la devise deduite de ce que le
// fournisseur accepte, et les deux sont arretes par la base.
//
// ELLE APPELLE LA FONCTION SQL AVEC LE JETON DE L'APPELANT, pas avec la
// cle serveur. C'est ce qui fait qu'elle ne peut pas ouvrir une intention
// chez le voisin : `start_subscription_checkout` lit `auth.uid()` et exige
// le role responsable, exactement comme si l'application l'avait appelee
// directement. La cle serveur ne sert qu'a une chose ici, enregistrer
// l'adresse rendue par le fournisseur.

import { APP_ORIGIN, cors } from '../_shared/origins.ts';
import { asCaller, missingCore, serviceClient, SUPABASE_URL } from '../_shared/service.ts';
import { providerFor } from '../_shared/payments/registry.ts';

const Code = {
  invalidRequest: 'invalid_request',
  unauthorized: 'unauthorized',
  forbidden: 'forbidden',
  providerUnavailable: 'provider_unavailable',
  misconfigured: 'misconfigured',
  serverError: 'server_error',
} as const;

interface Intention {
  payment_id: string;
  organization_id: string;
  reference: string;
  provider: string;
  amount: number;
  currency: string;
  billing_interval: string;
  plan_code: string;
  checkout_url: string | null;
  hosted_checkout: boolean;
  idempotency_key: string;
  expires_at: string;
  plan_name: string;
  provider_payment_id: string | null;
  provider_customer_id: string | null;
  trial_end: string | null;
  reused: boolean;
}

Deno.serve(async (request) => {
  const enTetes = cors(request);

  function json(body: unknown, status = 200): Response {
    return new Response(JSON.stringify(body), {
      status,
      headers: { ...enTetes, 'Content-Type': 'application/json' },
    });
  }

  const fail = (code: string, error: string, status: number) =>
    json({ code, error }, status);

  if (request.method === 'OPTIONS') {
    return new Response('ok', { headers: enTetes });
  }

  if (request.method !== 'POST') {
    return fail(Code.invalidRequest, 'Methode non supportee.', 405);
  }

  const absentes = missingCore();
  if (absentes.length > 0) {
    console.error(`Variables manquantes : ${absentes.join(', ')}`);
    return fail(
      Code.misconfigured,
      `Le service de paiement n est pas configure. Variables absentes : ${absentes.join(', ')}.`,
      503,
    );
  }

  const authorization = request.headers.get('Authorization');
  if (!authorization) {
    return fail(Code.unauthorized, 'Session requise.', 401);
  }

  let charge: { provider?: string; plan_code?: string; billing_interval?: string };
  try {
    charge = await request.json();
  } catch {
    return fail(Code.invalidRequest, 'Requete invalide.', 400);
  }

  const codeFournisseur = charge.provider?.trim();
  const codePlan = charge.plan_code?.trim();

  const periodicite = charge.billing_interval?.trim() || null;
  if (periodicite !== null && periodicite !== 'month' && periodicite !== 'year') {
    return fail(Code.invalidRequest, 'Périodicité inconnue.', 400);
  }

  if (!codeFournisseur || !codePlan) {
    return fail(
      Code.invalidRequest,
      'Indiquez un moyen de paiement et une offre.',
      400,
    );
  }

  // --- 1. L'intention, sous le role de l'appelant ------------------------
  const appelant = asCaller(authorization);
  const { data, error } = await appelant.rpc('start_subscription_checkout', {
    p_plan_code: codePlan,
    p_provider: codeFournisseur,
    p_billing_interval: periodicite,
  });

  if (error) {
    console.error(`start_subscription_checkout : ${error.code} ${error.message}`);
    // `42501` vient du controle de role, `22023` d'une offre ou d'un
    // fournisseur qui ne convient pas, et son message est ecrit pour
    // etre lu : « PayPal ne regle pas en GNF. »
    if (error.code === '42501') {
      return fail(Code.forbidden, error.message, 403);
    }
    if (error.code === '22023') {
      return fail(Code.providerUnavailable, error.message, 400);
    }
    return fail(Code.serverError, 'Le paiement n a pas pu etre prepare.', 500);
  }

  const intention = data as Intention;
  console.log(
    `[1/2] intention ${intention.reference} ${intention.provider} ` +
      `${intention.amount} ${intention.currency} (reprise=${intention.reused})`,
  );

  // --- 2. La page de paiement, si le fournisseur en a une ----------------
  //
  // DEJA CONNUE : ON NE LA RECREE PAS. Une reprise d'intention porte son
  // adresse ; en redemander une seconde a Stripe laisserait deux sessions
  // ouvertes sur un seul du.
  const adaptateur = providerFor(intention.provider);

  // POUR OUVRIR LA PAGE EN SUPERPOSITION, le navigateur a besoin du jeton
  // public du fournisseur et de l'identifiant de la transaction deja creee.
  // Rien d'autre : ni cle, ni montant.
  const superposition = (transactionId: string | null) => {
    const config = adaptateur?.publicCheckoutConfig?.();
    if (!config || !transactionId) return null;
    return {
      client_token: config.clientToken,
      environment: config.environment,
      transaction_id: transactionId,
    };
  };

  if (intention.checkout_url) {
    return json({
      ...intention,
      hosted: true,
      overlay: superposition(intention.provider_payment_id),
    });
  }

  // UNE CARTE NE SE PAIE PAS AU GUICHET. Sans page de paiement, une
  // reference ne servirait a rien : on le dit au lieu de la rendre.
  if (adaptateur?.requiresHostedCheckout && adaptateur.missingForCheckout().length > 0) {
    console.error(
      `[2/2] ${intention.provider} non configure : ${adaptateur.missingForCheckout().join(', ')}`,
    );
    return fail(
      Code.misconfigured,
      'Le paiement par carte est momentanément indisponible. Réessayez plus tard.',
      503,
    );
  }

  // SANS ADAPTATEUR OU SANS CONTRAT MARCHAND, LA REFERENCE SUFFIT. C'est
  // le cas Orange Money tant que le contrat n'existe pas : le client part
  // avec `WSN-4F7K2P`, la compose, et le webhook fait le reste.
  if (
    !adaptateur || !intention.hosted_checkout ||
    adaptateur.missingForCheckout().length > 0
  ) {
    if (adaptateur && intention.hosted_checkout) {
      console.log(
        `[2/2] ${intention.provider} sans contrat marchand ` +
          `(${adaptateur.missingForCheckout().join(', ')}) : reference seule`,
      );
    }
    return json({ ...intention, hosted: false });
  }

  let page;
  try {
    page = await adaptateur.createCheckout({
      reference: intention.reference,
      amount: intention.amount,
      currency: intention.currency,
      idempotencyKey: intention.idempotency_key,
      planLabel: intention.plan_name,
      planCode: intention.plan_code,
      billingInterval: intention.billing_interval,
      organizationId: intention.organization_id,
      customerId: intention.provider_customer_id,
      trialEnd: intention.trial_end,
      returnUrl: `${APP_ORIGIN}/subscription?reference=${intention.reference}`,
      cancelUrl: `${APP_ORIGIN}/subscription?reference=${intention.reference}&cancelled=1`,
      notifyUrl: `${SUPABASE_URL}/functions/v1/${intention.provider.replaceAll('_', '-')}-webhook`,
    });
  } catch (erreur) {
    // L'INTENTION RESTE VALIDE. Le fournisseur n'a pas repondu, mais la
    // reference existe et reste payable autrement. Echouer sec ferait
    // perdre au client une reference deja tiree.
    console.error(`[2/2] ${intention.provider} injoignable : ${erreur}`);
    if (adaptateur.requiresHostedCheckout) {
      return fail(
        Code.providerUnavailable,
        'La page de paiement n’a pas pu être ouverte. Réessayez dans un instant.',
        502,
      );
    }
    return json({ ...intention, hosted: false, provider_unreachable: true });
  }

  if (!page) {
    return json({ ...intention, hosted: false });
  }

  // --- 3. Rattacher la session a l'intention -----------------------------
  //
  // FONCTION ETROITE, cle serveur : elle ne peut ecrire que l'adresse et
  // l'identifiant du fournisseur. Ni le montant, ni le statut.
  const { error: erreurRattachement } = await serviceClient().rpc(
    'attach_provider_checkout',
    {
      p_reference: intention.reference,
      p_provider_payment_id: page.providerPaymentId,
      p_checkout_url: page.checkoutUrl,
    },
  );

  if (erreurRattachement) {
    // La page existe chez le fournisseur : on la rend quand meme. Le
    // webhook retrouvera la reference, qui est portee par la session.
    console.error(`rattachement incomplet : ${erreurRattachement.message}`);
  }

  console.log(`[2/2] page de paiement creee pour ${intention.reference}`);

  return json({
    ...intention,
    checkout_url: page.checkoutUrl,
    hosted: true,
    overlay: superposition(page.providerPaymentId),
  });
});
