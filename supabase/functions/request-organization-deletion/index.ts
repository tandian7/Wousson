// Le responsable demande la suppression de son organisation (ADR-026).
//
// LE MOT DE PASSE EST LA RAISON D'ETRE DE CETTE FONCTION. Sans lui, un
// poste laisse deverrouille suffirait a condamner une comptabilite.
//
// `request_organization_deletion` N'EST OUVERTE QU'A `service_role` : un
// appel direct du client contournerait la preuve. L'identite passee vient
// du jeton verifie, jamais du corps de la requete.
//
// RIEN N'EST EFFACE ICI. La demande pose une date ; le responsable a trente
// jours pour l'annuler, et c'est l'equipe qui execute ensuite.

import { cors } from '../_shared/origins.ts';
import { provePassword } from '../_shared/password.ts';
import { asCaller, missingCore, serviceClient } from '../_shared/service.ts';

Deno.serve(async (request) => {
  const enTetes = cors(request);

  function json(body: unknown, status = 200): Response {
    return new Response(JSON.stringify(body), {
      status,
      headers: { ...enTetes, 'Content-Type': 'application/json' },
    });
  }

  function fail(code: string, error: string, status: number): Response {
    console.error(`demande de suppression refusée : ${code}`);
    return json({ code, error }, status);
  }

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
    return fail('unauthenticated', 'Session requise.', 401);
  }

  let payload: { password?: string };
  try {
    payload = await request.json();
  } catch {
    return fail('invalid_request', 'Requête invalide.', 400);
  }

  if (!payload.password) {
    return fail('invalid_request', 'Le mot de passe est obligatoire.', 400);
  }

  const { data: identite, error: erreurIdentite } = await asCaller(
    authorization,
  ).auth.getUser();
  const utilisateur = identite?.user;

  if (erreurIdentite || !utilisateur?.email) {
    console.error(`Jeton refusé : ${erreurIdentite?.message ?? 'sans user'}`);
    return fail('unauthenticated', 'Session expirée. Reconnectez-vous.', 401);
  }

  const preuve = await provePassword(utilisateur.email, payload.password);
  if (preuve === 'rate_limited') {
    return fail(
      'rate_limited',
      'Trop de tentatives en peu de temps. Réessayez dans un moment.',
      429,
    );
  }
  if (preuve === 'invalid') {
    return fail('invalid_password', 'Le mot de passe ne correspond pas.', 403);
  }

  const { data, error } = await serviceClient().rpc(
    'request_organization_deletion',
    { p_user_id: utilisateur.id },
  );

  if (error) {
    console.error(
      `request_organization_deletion : ${error.code} ${error.message}`,
    );
    if (error.code === '42501') return fail('forbidden', error.message, 403);
    return fail(
      'server_error',
      'La demande n’a pas pu être enregistrée. Réessayez.',
      500,
    );
  }

  console.log(`suppression demandée, compte ${utilisateur.id}`);
  return json(data);
});
