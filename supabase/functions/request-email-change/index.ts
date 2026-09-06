// Demande de changement d'adresse de connexion, sans etat PKCE.
//
// POURQUOI PASSER PAR LE SERVEUR POUR UNE SIMPLE DEMANDE. Le SDK Dart est
// en flux PKCE : `updateUser(UserAttributes(email:))` joint un
// `code_challenge`, et GoTrue range alors des jetons prefixes `pkce_`. Les
// verifier suppose le `code_verifier`, qui vit dans le navigateur AYANT
// FAIT LA DEMANDE -- pas dans la boite aux lettres ou le lien arrive, et
// pas sur un serveur. `confirm-email-change` ne pourrait rien en faire.
//
// Ici, l'appel a `/auth/v1/user` part sans defi : le jeton range est un
// condensat nu. Voir `docs/architecture/ADR-017-changement-d-adresse-sans-session.md`.
//
// LE MOT DE PASSE ACTUEL EST VERIFIE ICI, ET C'EST UN DEPLACEMENT. L'ecran
// le verifiait par `signInWithPassword`, ce qui OUVRAIT une session et
// remplacait les jetons de l'appareil a chaque tentative, reussie ou non.
// La preuve est la meme, elle ne derange plus la session en cours.
//
// AUCUN COURRIEL N'EST ENVOYE D'ICI. C'est GoTrue qui envoie, par le SMTP
// configure au niveau du projet.

import { createClient } from 'jsr:@supabase/supabase-js@2';

import { cors } from '../_shared/origins.ts';

/**
 * Codes rendus au client.
 *
 * L'APPELANT DOIT POUVOIR REAGIR. « Mot de passe refuse » se corrige en le
 * retapant, « adresse deja prise » en changeant d'adresse, « quota
 * atteint » en attendant. Un message unique obligerait a deviner lequel
 * des trois vient d'arriver.
 */
const Code = {
  invalidRequest: 'invalid_request',
  invalidEmail: 'invalid_email',
  sameEmail: 'same_email',
  unauthenticated: 'unauthenticated',
  invalidPassword: 'invalid_password',

  /** Trop de tentatives de mot de passe. Distinct du quota d'envoi. */
  rateLimited: 'rate_limited',
  emailTaken: 'email_taken',
  emailRateLimited: 'email_rate_limited',
  emailProviderRefused: 'email_provider_refused',
  emailLinkRefused: 'email_link_refused',
  misconfigured: 'misconfigured',
  serverError: 'server_error',
} as const;

const SUPABASE_URL = Deno.env.get('SUPABASE_URL');

/** Voir `invite-user` : les dictionnaires l'emportent sur les cles heritees. */
function keyFrom(dictName: string, legacyName: string): string | undefined {
  const raw = Deno.env.get(dictName);
  if (raw) {
    try {
      const parsed = JSON.parse(raw) as Record<string, string>;
      if (parsed.default) return parsed.default;
    } catch {
      console.error(`${dictName} illisible ; repli sur ${legacyName}.`);
    }
  }
  return Deno.env.get(legacyName);
}

const CLIENT_KEY = keyFrom('SUPABASE_PUBLISHABLE_KEYS', 'SUPABASE_ANON_KEY');
const SERVER_KEY = keyFrom('SUPABASE_SECRET_KEYS', 'SUPABASE_SERVICE_ROLE_KEY');

const EMAIL = /^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/;

/**
 * Adresse reduite a ce qui permet de la reconnaitre au journal.
 *
 * Un journal de fonction n'est pas public, mais il se copie dans un ticket.
 * `la***@gmail.com` suffit a suivre un parcours ; l'adresse entiere n'y
 * ajoute rien.
 */
function masque(email: string | null | undefined): string {
  if (!email) return '(aucune)';
  const [nom, domaine] = email.split('@');
  if (!domaine) return '***';
  return `${nom.slice(0, 2)}***@${domaine}`;
}

Deno.serve(async (request) => {
  const enTetes = cors(request);

  function json(body: unknown, status = 200): Response {
    return new Response(JSON.stringify(body), {
      status,
      headers: { ...enTetes, 'Content-Type': 'application/json' },
    });
  }

  function fail(code: string, error: string, status: number): Response {
    console.error(`changement d adresse refuse : ${code}`);
    return json({ code, error }, status);
  }

  if (request.method === 'OPTIONS') {
    return new Response('ok', { headers: enTetes });
  }

  const missing = [
    ['SUPABASE_URL', SUPABASE_URL],
    ['SUPABASE_PUBLISHABLE_KEYS ou SUPABASE_ANON_KEY', CLIENT_KEY],
    ['SUPABASE_SECRET_KEYS ou SUPABASE_SERVICE_ROLE_KEY', SERVER_KEY],
  ]
    .filter(([, value]) => !value)
    .map(([name]) => name);

  if (missing.length > 0) {
    console.error(`Variables manquantes : ${missing.join(', ')}`);
    return fail(
      Code.misconfigured,
      "Le service de changement d'adresse n'est pas configure. " +
        `Variables absentes : ${missing.join(', ')}.`,
      503,
    );
  }

  const authorization = request.headers.get('Authorization');
  if (!authorization) {
    return fail(Code.unauthenticated, 'Authentification requise.', 401);
  }

  let payload: { email?: string; password?: string };
  try {
    payload = await request.json();
  } catch {
    return fail(Code.invalidRequest, 'Requete invalide.', 400);
  }

  const nouvelle = payload.email?.trim().toLowerCase();
  const motDePasse = payload.password;

  if (!nouvelle || !motDePasse) {
    return fail(
      Code.invalidRequest,
      'Adresse et mot de passe actuel sont obligatoires.',
      400,
    );
  }

  if (!EMAIL.test(nouvelle)) {
    return fail(
      Code.invalidEmail,
      "Cette adresse n'est pas une adresse de courriel valide.",
      400,
    );
  }

  // --- 1. Qui demande -----------------------------------------------------
  //
  // L'IDENTITE VIENT DU JETON, JAMAIS DU CORPS. Rien dans la requete ne
  // designe le compte a modifier : une adresse recue ne servirait qu'a
  // permettre d'en viser un autre.
  const asCaller = createClient(SUPABASE_URL!, CLIENT_KEY!, {
    global: { headers: { Authorization: authorization } },
    auth: { persistSession: false, autoRefreshToken: false },
  });

  const { data: identite, error: erreurIdentite } = await asCaller.auth
    .getUser();
  const utilisateur = identite?.user;

  if (erreurIdentite || !utilisateur?.email) {
    console.error(`Jeton refuse : ${erreurIdentite?.message ?? 'sans user'}`);
    return fail(Code.unauthenticated, 'Session expiree. Reconnectez-vous.', 401);
  }

  const actuelle = utilisateur.email.toLowerCase();
  console.log(
    `[1/4] demande recue -- compte ${utilisateur.id}, ` +
      `${masque(actuelle)} -> ${masque(nouvelle)}`,
  );

  if (nouvelle === actuelle) {
    return fail(
      Code.sameEmail,
      "C'est deja votre adresse de connexion.",
      400,
    );
  }

  const administrateur = createClient(SUPABASE_URL!, SERVER_KEY!, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  // --- 2. Le mot de passe actuel, cote serveur ----------------------------
  //
  // SANS LUI, UN POSTE LAISSE DEVERROUILLE SUFFIT A PRENDRE LE COMPTE :
  // on deplace l'adresse de connexion, on demande une reinitialisation, et
  // le proprietaire est dehors. La session ouverte par ce controle ne sert
  // qu'a lui, et disparait juste apres.
  const controle = await fetch(
    `${SUPABASE_URL}/auth/v1/token?grant_type=password`,
    {
      method: 'POST',
      headers: { apikey: CLIENT_KEY!, 'Content-Type': 'application/json' },
      body: JSON.stringify({ email: actuelle, password: motDePasse }),
    },
  );
  const preuve = await controle.json().catch(() => null);

  // UN QUOTA N'EST PAS UN REFUS. GoTrue plafonne les tentatives sur ce
  // point d'appel : sans cette distinction, quelqu'un qui a bien tape son
  // mot de passe lirait « il ne correspond pas » et le changerait pour
  // rien.
  if (controle.status === 429) {
    return fail(
      Code.rateLimited,
      'Trop de tentatives en peu de temps. Reessayez dans un moment.',
      429,
    );
  }

  if (!controle.ok || !preuve?.access_token) {
    return fail(
      Code.invalidPassword,
      'Le mot de passe actuel ne correspond pas.',
      403,
    );
  }

  console.log('[2/4] mot de passe actuel verifie');

  // `local` et non `global` : l'utilisateur reste connecte la ou il vient
  // d'agir. Seule la session de controle est fermee.
  const { error: erreurMenage } = await administrateur.auth.admin.signOut(
    preuve.access_token,
    'local',
  );
  if (erreurMenage) {
    console.error(`Session de controle non fermee : ${erreurMenage.message}`);
  }

  // --- 3. Demander le changement a GoTrue, sans defi PKCE -----------------
  //
  // APPEL DIRECT PLUTOT QUE PAR LE SDK. `auth.updateUser` du client JS
  // n'ecrit que dans sa propre session, qu'on n'a pas ; et le jour ou son
  // flux par defaut basculerait en `pkce`, il rangerait un jeton que
  // `confirm-email-change` ne pourrait plus verifier. Ce `fetch` ne peut
  // pas deriver : il n'envoie que ce qui est ecrit ici.
  //
  // AUCUN `redirect_to`. Le modele de courriel construit l'adresse
  // lui-meme, a partir de `{{ .SiteURL }}` et de `{{ .TokenHash }}`.
  const demande = await fetch(`${SUPABASE_URL}/auth/v1/user`, {
    method: 'PUT',
    headers: {
      apikey: CLIENT_KEY!,
      Authorization: authorization,
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({ email: nouvelle }),
  });
  const reponse = await demande.json().catch(() => null);

  if (!demande.ok) {
    const texte = String(reponse?.msg ?? reponse?.error_description ?? '')
      .toLowerCase();
    const codeGoTrue = String(reponse?.error_code ?? reponse?.code ?? '');
    console.error(
      `GoTrue a refuse la demande : ${demande.status} ${codeGoTrue}`,
    );

    if (demande.status === 429 || codeGoTrue === 'over_email_send_rate_limit') {
      return fail(
        Code.emailRateLimited,
        "Trop d'envois en peu de temps. Reessayez dans une heure.",
        429,
      );
    }
    if (codeGoTrue === 'email_exists' || texte.includes('already')) {
      return fail(
        Code.emailTaken,
        'Cette adresse est deja utilisee par un autre compte.',
        409,
      );
    }
    if (texte.includes('redirect')) {
      return fail(
        Code.emailLinkRefused,
        "L'adresse d'arrivee du lien n'est pas autorisee par le projet.",
        500,
      );
    }
    if (texte.includes('error sending') || texte.includes('smtp') ||
        texte.includes('mailer') || demande.status >= 500) {
      return fail(
        Code.emailProviderRefused,
        "Le message n'a pas pu etre envoye. Reessayez dans un moment.",
        502,
      );
    }
    return fail(
      Code.serverError,
      "La demande n'a pas pu etre transmise. Reessayez.",
      500,
    );
  }

  // --- 4. En attente de confirmation --------------------------------------
  //
  // `new_email` porte l'adresse demandee tant que la bascule n'a pas eu
  // lieu. C'est ce que l'ecran affiche pour dire ou chercher le lien.
  const enAttente: string = reponse?.new_email ?? nouvelle;
  console.log(
    `[3/4] GoTrue a accepte, courriel demande vers ${masque(enAttente)}`,
  );
  console.log(`[4/4] en attente de confirmation -- compte ${utilisateur.id}`);

  return json({ ok: true, pending_email: enAttente });
});
