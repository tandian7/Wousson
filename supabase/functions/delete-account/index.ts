// Un membre ferme son propre compte (ADR-039).
//
// DEUX ETAPES, QUI NE PARTAGENT PAS DE TRANSACTION. `close_account` retire
// l'appartenance et vide le profil ; GoTrue detruit ensuite l'adresse, le
// mot de passe et les sessions. Si la seconde echoue, la fonction repond
// par une erreur et un second essai reprend la : `close_account` ne fait
// rien la seconde fois.
//
// SUPPRESSION DOUCE, ET C'EST VOULU. La ligne du compte reste pour que les
// saisies gardent leur auteur ; plus rien ne permet de s'y connecter.
//
// L'IDENTITE VIENT DU JETON, jamais du corps : rien dans la requete ne
// designe le compte a fermer.

import { cors } from '../_shared/origins.ts';
import { provePassword } from '../_shared/password.ts';
import { asCaller, missingCore, serviceClient } from '../_shared/service.ts';

const AVATARS = 'avatars';

Deno.serve(async (request) => {
  const enTetes = cors(request);

  function json(body: unknown, status = 200): Response {
    return new Response(JSON.stringify(body), {
      status,
      headers: { ...enTetes, 'Content-Type': 'application/json' },
    });
  }

  function fail(code: string, error: string, status: number): Response {
    console.error(`fermeture de compte refusée : ${code}`);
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

  const serveur = serviceClient();

  const { data, error } = await serveur.rpc('close_account', {
    p_user_id: utilisateur.id,
  });

  if (error) {
    console.error(`close_account : ${error.code} ${error.message}`);
    if (error.code === '42501') return fail('forbidden', error.message, 403);
    if (error.code === '22023') return fail('last_manager', error.message, 409);
    return fail(
      'server_error',
      'Le compte n’a pas pu être fermé. Réessayez.',
      500,
    );
  }

  // Une photo restee dans le bucket n'est pas une fuite, la policy la
  // protege toujours : son echec ne doit pas empecher la fermeture.
  const photo = (data as { avatar_path?: string | null })?.avatar_path;
  if (photo) {
    const { error: erreurPhoto } = await serveur.storage
      .from(AVATARS)
      .remove([photo]);
    if (erreurPhoto) {
      console.error(`Photo non effacée : ${erreurPhoto.message}`);
    }
  }

  const { error: erreurCompte } = await serveur.auth.admin.deleteUser(
    utilisateur.id,
    true,
  );

  if (erreurCompte) {
    console.error(`GoTrue n’a pas fermé le compte : ${erreurCompte.message}`);
    return fail(
      'server_error',
      'Le compte n’a pas pu être fermé. Réessayez.',
      502,
    );
  }

  console.log(`compte fermé : ${utilisateur.id}`);
  return json({ ok: true });
});
