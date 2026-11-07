// Le portail ou le responsable gere son abonnement (ADR-038) : carte,
// factures, resiliation en fin de periode, changement de formule.
//
// ELLE APPELLE LA BASE AVEC LE JETON DE L'APPELANT. `billing_portal_target`
// exige le role responsable et ne rend que le client de son organisation :
// personne n'ouvre le portail d'un voisin.

import { APP_ORIGIN, cors } from '../_shared/origins.ts';
import { asCaller, missingCore } from '../_shared/service.ts';
import { providerFor } from '../_shared/payments/registry.ts';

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
    return fail('invalid_request', 'Méthode non prise en charge.', 405);
  }

  const absentes = missingCore();
  if (absentes.length > 0) {
    console.error(`Variables manquantes : ${absentes.join(', ')}`);
    return fail('misconfigured', 'Le service n’est pas configuré.', 503);
  }

  const authorization = request.headers.get('Authorization');
  if (!authorization) {
    return fail('unauthorized', 'Session requise.', 401);
  }

  const { data, error } = await asCaller(authorization).rpc(
    'billing_portal_target',
    {},
  );

  if (error) {
    console.error(`billing_portal_target : ${error.code} ${error.message}`);
    if (error.code === '42501') return fail('forbidden', error.message, 403);
    if (error.code === '22023') return fail('no_customer', error.message, 400);
    return fail('server_error', 'Le portail n’a pas pu être ouvert.', 500);
  }

  const cible = data as { provider: string; customer_id: string };
  const adaptateur = providerFor(cible.provider);
  if (!adaptateur?.createPortal) {
    return fail(
      'provider_unavailable',
      'Ce moyen de paiement n’a pas de portail.',
      400,
    );
  }

  try {
    const url = await adaptateur.createPortal(
      cible.customer_id,
      `${APP_ORIGIN}/subscription`,
    );
    return json({ url });
  } catch (erreur) {
    console.error(`[${cible.provider}] portail injoignable : ${erreur}`);
    return fail(
      'provider_unavailable',
      'Le portail n’a pas pu être ouvert. Réessayez dans un instant.',
      502,
    );
  }
});
