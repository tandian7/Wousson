// Le corps commun des trois webhooks.
//
// Les sept etapes de l'ADR-018 sont ici, une fois : verifier
// l'authenticite, identifier l'evenement, verifier qu'il n'a pas deja ete
// traite, l'enregistrer, mettre a jour, et repondre vite. Ce qui reste
// dans `stripe-webhook/index.ts` et ses deux voisins tient en trois
// lignes, l'adaptateur, et rien d'autre.
//
// UN POINT D'ENTREE PAR FOURNISSEUR, ET NON UN SEUL PARTAGE. Un point
// unique aurait du deviner de qui vient la requete AVANT d'avoir verifie
// quoi que ce soit, donc en croyant un champ de la charge utile.
//
// L'IDEMPOTENCE N'EST PAS ICI. Elle est dans l'index unique
// `subscription_events (provider, provider_event_id)` : c'est PostgreSQL
// qui tranche entre deux livraisons simultanees, pas une lecture suivie
// d'une ecriture.

import type { PaymentProvider } from './provider.ts';
import { missingServer, serviceClient } from '../service.ts';

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { 'Content-Type': 'application/json' },
  });
}

export async function handleWebhook(
  provider: PaymentProvider,
  request: Request,
): Promise<Response> {
  if (request.method !== 'POST') {
    return json({ error: 'methode non supportee' }, 405);
  }

  const absentes = missingServer();
  if (absentes.length > 0) {
    console.error(`[${provider.code}] variables manquantes : ${absentes.join(', ')}`);
    return json({ error: 'service indisponible' }, 503);
  }

  const rawBody = await request.text();

  // --- 1. L'authenticite, avant toute lecture --------------------------
  //
  // 503 ET NON 200 QUAND LE SECRET MANQUE. Repondre 200 le jour d'une
  // erreur de deploiement ouvrirait l'abonnement a quiconque connait
  // l'adresse ; repondre 503 fait reessayer le fournisseur, et l'evenement
  // n'est pas perdu.
  let verification: Awaited<ReturnType<PaymentProvider['verify']>>;
  try {
    verification = await provider.verify(request, rawBody);
  } catch (error) {
    console.error(`[${provider.code}] verification impossible : ${error}`);
    return json({ error: 'verification impossible' }, 503);
  }

  if (verification === 'unconfigured') {
    console.error(`[${provider.code}] secret de webhook absent`);
    return json({ error: 'webhook non configure' }, 503);
  }

  if (verification === 'invalid') {
    // On ne dit pas ce qui cloche : la reponse renseignerait celui qui
    // cherche a forger une signature.
    console.error(`[${provider.code}] signature refusee`);
    return json({ error: 'signature invalide' }, 401);
  }

  // --- 2. Traduire -----------------------------------------------------
  let evenement;
  try {
    evenement = provider.read(rawBody);
  } catch (error) {
    console.error(`[${provider.code}] charge utile illisible : ${error}`);
    return json({ error: 'charge utile illisible' }, 400);
  }

  if (evenement.outcome === 'ignored') {
    console.log(`[${provider.code}] ignore : ${evenement.reason ?? 'sans type'}`);
    return json({ ok: true, ignored: true });
  }

  // --- 2 bis. Le geste que le fournisseur attend de nous --------------
  //
  // PAYPAL EST LE SEUL DES TROIS A EN DEMANDER UN : un ordre approuve
  // n'encaisse rien tant que le marchand ne le capture pas. Le faire ici
  // plutot qu'au retour du navigateur est delibere : l'acheteur qui ferme
  // son onglet apres avoir approuve doit etre encaisse quand meme.
  //
  // ELLE NE PROLONGE TOUJOURS RIEN. Elle rend l'evenement tel qu'il faut
  // le consigner, et le reglement reste le fait de l'evenement
  // d'encaissement, un seul chemin, un seul index unique.
  if (provider.finalize) {
    try {
      evenement = await provider.finalize(evenement);
    } catch (error) {
      // 503 : LE FOURNISSEUR DOIT REESSAYER. Un ordre approuve dont la
      // capture a echoue sur un incident reseau ne doit pas rester en
      // plan ; PayPal rejoue, et la capture est idempotente.
      console.error(`[${provider.code}] finalisation impossible : ${error}`);
      return json({ error: 'finalisation impossible' }, 503);
    }
  }

  // La relecture peut conclure qu'il n'y a rien a ecrire : un abonnement
  // encore incomplet, une facture hors abonnement.
  if (evenement.outcome === 'ignored') {
    console.log(`[${provider.code}] ignore : ${evenement.reason ?? 'apres relecture'}`);
    return json({ ok: true, ignored: true });
  }

  if (
    !evenement.reference && !evenement.providerSubscriptionId &&
    !evenement.providerPaymentId
  ) {
    // SIGNE MAIS SANS RIEN QUI DESIGNE L'ORGANISATION. On repond 200 pour
    // que le fournisseur cesse de reessayer, et la trace reste dans les
    // journaux.
    console.error(`[${provider.code}] evenement signe sans reference`);
    return json({ ok: true, ignored: true, reason: 'sans reference' });
  }

  // --- 3. Le verbe neutre ----------------------------------------------
  //
  // AUCUN NOM DE FOURNISSEUR NE PASSE CETTE LIGNE. Les fonctions SQL
  // recoivent des valeurs et ne savent pas d'ou elles viennent.
  const client = serviceClient();
  const evenementId = evenement.eventId;
  const payload = {
    source: provider.code,
    outcome: evenement.outcome,
    ...(evenement.invoiceUrl ? { invoice_url: evenement.invoiceUrl } : {}),
  };

  let resultat;
  switch (evenement.outcome) {
    case 'succeeded':
      if (evenement.reference) {
        resultat = await client.rpc('settle_subscription_payment', {
          p_provider: provider.code,
          p_provider_event_id: evenementId,
          p_reference: evenement.reference,
          p_provider_payment_id: evenement.providerPaymentId,
          p_amount: evenement.amount,
          p_currency: evenement.currency,
          p_payload: payload,
          p_period_end: evenement.periodEnd ?? null,
          p_provider_subscription_id: evenement.providerSubscriptionId ?? null,
        });
      } else if (evenement.providerSubscriptionId) {
        // Un renouvellement : la facture n'a pas de reference, l'abonnement
        // designe l'organisation.
        resultat = await client.rpc('record_provider_renewal', {
          p_provider: provider.code,
          p_provider_event_id: evenementId,
          p_provider_subscription_id: evenement.providerSubscriptionId,
          p_provider_payment_id: evenement.providerPaymentId,
          p_amount: evenement.amount,
          p_currency: evenement.currency,
          p_period_end: evenement.periodEnd ?? null,
          p_payload: payload,
        });
      } else {
        console.error(`[${provider.code}] paiement sans reference ni abonnement`);
        return json({ ok: true, ignored: true, reason: 'sans reference' });
      }
      break;

    case 'refunded':
      resultat = await client.rpc('refund_subscription_payment', {
        p_provider: provider.code,
        p_provider_event_id: evenementId,
        p_reference: evenement.reference,
        p_amount: evenement.amount,
        p_payload: payload,
        p_provider_payment_id: evenement.providerPaymentId,
      });
      break;

    case 'subscription':
      resultat = await client.rpc('sync_provider_subscription', {
        p_provider: provider.code,
        p_provider_event_id: evenementId,
        p_provider_subscription_id: evenement.providerSubscriptionId,
        p_status: evenement.subscriptionStatus,
        p_reference: evenement.reference,
        p_provider_customer_id: evenement.providerCustomerId ?? null,
        p_cancel_at_period_end: evenement.cancelAtPeriodEnd ?? false,
        p_cancelled_at: evenement.cancelledAt ?? null,
        p_plan_code: evenement.planCode ?? null,
        p_payload: payload,
      });
      break;

    default:
      if (!evenement.reference) {
        return json({ ok: true, ignored: true, reason: 'sans reference' });
      }
      resultat = await client.rpc('fail_subscription_payment', {
        p_provider: provider.code,
        p_provider_event_id: evenementId,
        p_reference: evenement.reference,
        p_status: evenement.outcome,
        p_reason: evenement.reason ?? null,
        p_payload: payload,
      });
  }

  if (resultat.error) {
    // 500 : LE FOURNISSEUR DOIT REESSAYER. Une base indisponible n'est pas
    // un evenement refuse, et repondre 200 perdrait le paiement.
    console.error(`[${provider.code}] echec SQL : ${resultat.error.message}`);
    return json({ error: 'traitement impossible' }, 500);
  }

  // --- 4. Repondre vite, et 200 meme sur un refus metier ---------------
  //
  // Un evenement compris puis refuse, montant insuffisant, reference
  // inconnue, deja applique, ne doit pas etre rejoue : le fournisseur
  // rejouerait indefiniment le meme refus.
  const applique = (resultat.data as { applied?: boolean } | null)?.applied ??
    false;
  console.log(
    `[${provider.code}] ${evenement.outcome} ` +
      `${evenement.reference ?? evenement.providerSubscriptionId ?? evenement.providerPaymentId} -> ` +
      `applique=${applique}`,
  );

  return json({ ok: true, ...(resultat.data as Record<string, unknown>) });
}
