// Inscription en libre-service : cree le compte, fait envoyer la
// confirmation (ADR-023).
//
// POURQUOI PAS `/auth/v1/signup`. L'inscription publique de GoTrue reste
// fermee (`enable_signup = false`) : seule cette fonction cree des comptes,
// et elle seule enregistre l'acceptation des conditions au moment ou le
// compte nait.
//
// LE LIEN N'OUVRE AUCUNE SESSION, comme pour l'ADR-014 et l'ADR-017.
// `resend` en flux implicite range un jeton nu, que `confirm-signup`
// verifie cote serveur ; l'utilisateur se connecte ensuite avec son mot de
// passe. Verifie contre le projet heberge le 2026-09-22.
//
// UNE ADRESSE CONNUE ET UNE INCONNUE REPONDENT PAREIL. Sans quoi cette
// fonction deviendrait un annuaire de comptes. Seul le quota se dit.

import { createClient } from 'jsr:@supabase/supabase-js@2';

import { cors } from '../_shared/origins.ts';
import { CLIENT_KEY, SERVER_KEY, SUPABASE_URL, serviceClient } from '../_shared/service.ts';

const Code = {
  invalidRequest: 'invalid_request',
  weakPassword: 'weak_password',
  termsOutdated: 'terms_outdated',
  rateLimited: 'rate_limited',
  misconfigured: 'misconfigured',
  serverError: 'server_error',
} as const;

const EMAIL = /^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/;

/** La regle du serveur (`minimum_password_length`), redite pour refuser tot. */
const LONGUEUR_MINIMALE = 8;

Deno.serve(async (request) => {
  const enTetes = cors(request);

  function json(body: unknown, status = 200): Response {
    return new Response(JSON.stringify(body), {
      status,
      headers: { ...enTetes, 'Content-Type': 'application/json' },
    });
  }

  function fail(code: string, error: string, status: number): Response {
    return json({ code, error }, status);
  }

  if (request.method === 'OPTIONS') {
    return new Response('ok', { headers: enTetes });
  }

  if (!SUPABASE_URL || !CLIENT_KEY || !SERVER_KEY) {
    console.error('Cle ou adresse du projet absente.');
    return fail(Code.misconfigured, 'Le service d’inscription n’est pas configuré.', 503);
  }

  let payload: { email?: string; password?: string; terms_version?: string };
  try {
    payload = await request.json();
  } catch {
    return fail(Code.invalidRequest, 'Requête invalide.', 400);
  }

  const email = payload.email?.trim().toLowerCase();
  const password = payload.password ?? '';
  const version = payload.terms_version?.trim();

  if (!email || !EMAIL.test(email)) {
    return fail(Code.invalidRequest, 'Adresse invalide.', 400);
  }
  if (password.length < LONGUEUR_MINIMALE) {
    return fail(
      Code.weakPassword,
      `Le mot de passe doit compter au moins ${LONGUEUR_MINIMALE} caractères.`,
      400,
    );
  }

  const admin = serviceClient();

  // LES CONDITIONS ACCEPTEES SONT CELLES EN VIGUEUR. Un ecran ouvert
  // depuis la veille d'une nouvelle version ne fait pas accepter l'ancienne.
  const { data: versions, error: erreurVersions } = await admin.rpc(
    'legal_versions_in_force',
  );
  if (erreurVersions || !Array.isArray(versions) || versions.length === 0) {
    console.error(`Versions illisibles : ${erreurVersions?.message}`);
    return fail(Code.serverError, 'L’inscription n’a pas pu aboutir. Réessayez.', 500);
  }
  const enVigueur = versions as { code: string; version: string }[];
  if (!version || enVigueur.some((v) => v.version !== version)) {
    return fail(
      Code.termsOutdated,
      'Les conditions d’utilisation ont changé. Rechargez la page pour lire la nouvelle version.',
      409,
    );
  }

  // --- 1. Le compte, non confirme ------------------------------------------
  const { data: cree, error: erreurCreation } = await admin.auth.admin.createUser({
    email,
    password,
    email_confirm: false,
  });

  // Une adresse deja prise ne se dit pas. Le courriel de confirmation
  // repart quand meme, plus bas : c'est ce qu'attend celui dont le premier
  // n'est jamais arrive. Un compte deja confirme n'en recoit aucun.
  if (erreurCreation) {
    const dejaPrise = erreurCreation.status === 422 ||
      /already|registered|exists/i.test(erreurCreation.message);
    if (!dejaPrise) {
      console.error(`Creation refusee : ${erreurCreation.message}`);
      const faible = /password/i.test(erreurCreation.message);
      return faible
        ? fail(Code.weakPassword, 'Ce mot de passe est refusé. Choisissez-en un autre.', 400)
        : fail(Code.serverError, 'L’inscription n’a pas pu aboutir. Réessayez.', 500);
    }
  }

  // --- 2. L'acceptation, au moment ou le compte nait ------------------------
  if (!erreurCreation) {
    const { error: erreurAcceptation } = await admin
      .from('legal_acceptances')
      .insert(enVigueur.map((v) => ({ user_id: cree.user.id, code: v.code, version: v.version })));

    if (erreurAcceptation) {
      // Sans trace de consentement, le compte ne doit pas exister.
      console.error(`Acceptation non enregistree : ${erreurAcceptation.message}`);
      await admin.auth.admin.deleteUser(cree.user.id);
      return fail(Code.serverError, 'L’inscription n’a pas pu aboutir. Réessayez.', 500);
    }
  }

  // --- 3. La confirmation, en flux implicite --------------------------------
  //
  // `flowType: 'implicit'` est explicite pour la meme raison que dans
  // `request-password-reset` : un defaut qui basculerait en `pkce` rangerait
  // un jeton que `confirm-signup` ne saurait plus verifier.
  const client = createClient(SUPABASE_URL, CLIENT_KEY, {
    auth: { persistSession: false, autoRefreshToken: false, flowType: 'implicit' },
  });
  const { error: erreurEnvoi } = await client.auth.resend({ type: 'signup', email });

  if (erreurEnvoi) {
    if (erreurEnvoi.status === 429) {
      return fail(
        Code.rateLimited,
        'Trop de demandes en peu de temps. Réessayez dans une heure.',
        429,
      );
    }
    // Le compte existe : un nouvel essai d'inscription avec la meme
    // adresse reussira en silence, et le courriel se redemande depuis la
    // connexion. On ne defait rien.
    console.error(`Envoi refuse : ${erreurEnvoi.message}`);
  }

  return json({ ok: true });
});
