// Invitation d'un utilisateur : creation puis envoi du courriel.
//
// DEUX GESTES, UNE SEULE FONCTION. `mode: 'invite'` invite dans une
// organisation existante ; `mode: 'provision'` ouvre une organisation
// cliente et invite son responsable. Les deux finissent par le meme envoi,
// et c'est voulu : un courriel qui part dans un cas doit partir dans
// l'autre. Les separer avait laisse l'ouverture d'un client sans aucun
// envoi, et obligeait a recopier un lien a la main.
//
// DEUX CLIENTS, DEUX ROLES, et c'est le point important :
//
//   1. Un client portant le JWT DE L'APPELANT cree l'invitation. Toute
//      l'autorisation reste donc celle de l'utilisateur : un gestionnaire
//      ou un agent est refuse par `create_invitation`, exactement comme
//      s'il appelait le RPC directement.
//
//   2. Un client `service_role` envoie le courriel. Cette cle n'est
//      utilisee que pour cela, et ne quitte jamais le serveur.
//
// Inverser cet ordre, en creant l'invitation avec la cle serveur, ferait
// de cette fonction un contournement de RLS. Elle n'en est pas un.
//
// LE SMTP N'EST PAS ICI. Aucune credential Brevo ne transite par ce
// fichier : l'envoi est fait par GoTrue, qui lit le SMTP configure au
// niveau du PROJET (Dashboard > Authentication > SMTP Settings, ou
// `[auth.email.smtp]` dans `config.toml` en local). Mettre un mot de passe
// SMTP ici le dupliquerait sans rien resoudre.

import { createClient } from 'jsr:@supabase/supabase-js@2';

const CORS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers':
    'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

/**
 * Codes rendus au client.
 *
 * L'APPELANT DOIT POUVOIR REAGIR, pas seulement afficher. « Adresse deja
 * membre » se corrige en changeant l'adresse ; « quota de courriels
 * atteint » se contourne en copiant le lien. Un message unique
 * obligerait l'utilisateur a deviner lequel des deux il vient de lire.
 */
const Code = {
  invalidRequest: 'invalid_request',
  invalidEmail: 'invalid_email',
  unauthenticated: 'unauthenticated',
  forbidden: 'forbidden',
  alreadyMember: 'already_member',
  emailRateLimited: 'email_rate_limited',
  emailNotSent: 'email_not_sent',
  misconfigured: 'misconfigured',
  serverError: 'server_error',
} as const;

/** Injectees par la plateforme. Voir `functions/.env.example`. */
const SUPABASE_URL = Deno.env.get('SUPABASE_URL');
const ANON_KEY = Deno.env.get('SUPABASE_ANON_KEY');
const SERVICE_ROLE_KEY = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');

/** Ou l'invite atterrit apres avoir clique. */
const APP_URL = Deno.env.get('APP_URL') ?? 'http://localhost:8080';

/**
 * Adresse plausible. On ne valide pas plus loin : la seule preuve qu'une
 * adresse existe est qu'un courriel y arrive.
 */
const EMAIL = /^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/;

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...CORS, 'Content-Type': 'application/json' },
  });
}

function fail(code: string, error: string, status: number): Response {
  return json({ code, error }, status);
}

Deno.serve(async (request) => {
  if (request.method === 'OPTIONS') {
    return new Response('ok', { headers: CORS });
  }

  // --- 0. La configuration, AVANT tout le reste ---------------------------
  //
  // C'ETAIT LA PANNE. Ces variables etaient lues avec `!`, une assertion
  // TypeScript qui ne verifie rien a l'execution. Une cle absente donnait
  // `createClient(url, undefined)` : le client n'envoyait alors AUCUN
  // en-tete `apikey`, et l'appel a `/auth/v1/invite` echouait sur
  // « No apikey request header or url param was found » -- un message qui
  // ne dit pas qu'un secret manque.
  //
  // On le dit maintenant, et sans jamais nommer de valeur.
  const missing = [
    ['SUPABASE_URL', SUPABASE_URL],
    ['SUPABASE_ANON_KEY', ANON_KEY],
    ['SUPABASE_SERVICE_ROLE_KEY', SERVICE_ROLE_KEY],
  ]
    .filter(([, value]) => !value)
    .map(([name]) => name);

  if (missing.length > 0) {
    console.error(`Variables manquantes : ${missing.join(', ')}`);
    return fail(
      Code.misconfigured,
      "Le service d'invitation n'est pas configure. " +
        `Variables absentes : ${missing.join(', ')}.`,
      503,
    );
  }

  const authorization = request.headers.get('Authorization');
  if (!authorization) {
    return fail(
      Code.unauthenticated,
      'Authentification requise.',
      401,
    );
  }

  let payload: {
    mode?: string;
    email?: string;
    role?: string;
    farm_id?: string;
    name?: string;
    manager_email?: string;
    farm_name?: string;
  };
  try {
    payload = await request.json();
  } catch {
    return fail(Code.invalidRequest, 'Requete invalide.', 400);
  }

  const provisioning = payload.mode === 'provision';

  const email = (provisioning ? payload.manager_email : payload.email)
    ?.trim()
    .toLowerCase();

  if (!email) {
    return fail(
      Code.invalidRequest,
      provisioning
        ? "L'adresse du responsable est obligatoire."
        : 'Adresse et role sont obligatoires.',
      400,
    );
  }

  if (!EMAIL.test(email)) {
    return fail(
      Code.invalidEmail,
      "Cette adresse n'est pas une adresse de courriel valide.",
      400,
    );
  }

  const organizationName = payload.name?.trim();
  if (provisioning && !organizationName) {
    return fail(
      Code.invalidRequest,
      "Le nom de l'organisation est obligatoire.",
      400,
    );
  }

  if (!provisioning && !payload.role) {
    return fail(
      Code.invalidRequest,
      'Adresse et role sont obligatoires.',
      400,
    );
  }

  // --- 1. Creation, avec les droits de l'appelant -------------------------
  //
  // L'AUTORISATION RESTE CELLE DE L'APPELANT dans les deux modes.
  // `provision_organization` exige l'equipe plateforme, `create_invitation`
  // exige le droit d'inviter : la cle serveur n'intervient qu'a l'envoi.

  const asCaller = createClient(SUPABASE_URL!, ANON_KEY!, {
    global: { headers: { Authorization: authorization } },
    auth: { persistSession: false },
  });

  const { data: created, error: createError } = provisioning
    ? await asCaller.rpc('provision_organization', {
      p_name: organizationName,
      p_manager_email: email,
      p_farm_name: payload.farm_name?.trim() || null,
    })
    : await asCaller.rpc('create_invitation', {
      p_email: email,
      p_role: payload.role,
      p_farm_id: payload.farm_id ?? null,
    });

  if (createError) {
    // Les codes viennent de `create_invitation` et disent quelque chose
    // d'utile a l'utilisateur. On ne renvoie jamais la trace brute.
    switch (createError.code) {
      case '42501':
        return fail(
          Code.forbidden,
          "Vous n'avez pas le droit d'inviter dans cette organisation.",
          403,
        );
      case '23505':
        return fail(
          Code.alreadyMember,
          'Cette adresse est deja membre de votre organisation.',
          409,
        );
      case '23514':
        // `invitations_scope_guard` : un agent et un gestionnaire doivent
        // etre rattaches a une ferme, un responsable ne doit pas l'etre.
        return fail(
          Code.invalidRequest,
          createError.message,
          400,
        );
      default:
        console.error(`create_invitation : ${createError.code}`);
        return fail(Code.serverError, createError.message, 400);
    }
  }

  // `provision_organization` enveloppe l'invitation ; `create_invitation`
  // la retourne a plat. On ramene les deux a la meme forme.
  const invitation = (provisioning
    ? (created as Record<string, unknown>).invitation
    : created) as Record<string, unknown>;

  const token = invitation.token as string;
  const acceptUrl = `${APP_URL}/accept-invitation?token=${token}`;

  // --- 2. Envoi, avec la cle serveur -------------------------------------

  const asAdmin = createClient(SUPABASE_URL!, SERVICE_ROLE_KEY!, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  let delivered = false;
  let deliveryCode: string | null = null;
  let deliveryNote: string | null = null;

  const { error: inviteError } = await asAdmin.auth.admin.inviteUserByEmail(
    email,
    { redirectTo: acceptUrl },
  );

  if (!inviteError) {
    delivered = true;
  } else {
    const raw = inviteError.message ?? '';
    const lowered = raw.toLowerCase();

    // `email rate limit exceeded` vient de GoTrue, pas de Brevo. Le quota
    // par defaut est bas ; il se releve en configurant un SMTP de projet.
    // Le distinguer compte : l'invitation EXISTE, seul l'envoi a manque,
    // et le lien reste transmissible a la main.
    if (lowered.includes('rate limit')) {
      deliveryCode = Code.emailRateLimited;
    } else {
      deliveryCode = Code.emailNotSent;
    }

    // ON NE PRETEND PAS AVOIR ENVOYE. Le repli precedent appelait
    // `generateLink`, qui FABRIQUE un lien sans envoyer le moindre
    // courriel, et marquait pourtant l'invitation comme delivree. Le
    // responsable attendait un message qui ne partait jamais.
    deliveryNote = raw;
    console.error(`Envoi impossible (${deliveryCode})`);
  }

  // L'invitation EXISTE meme si l'envoi a echoue. Le lien est renvoye,
  // mais l'application ne le montre qu'en cas d'echec : perdre l'invitation
  // parce que le courriel n'est pas parti serait le pire resultat.
  const organization = provisioning
    ? (created as Record<string, unknown>)
    : null;

  return json({
    invitation_id: invitation.invitation_id,
    email: invitation.email,
    role: invitation.role,
    expires_at: invitation.expires_at,
    token,
    accept_url: acceptUrl,
    delivered_by_email: delivered,
    delivery_code: deliveryCode,
    delivery_note: deliveryNote,
    organization_id: organization?.organization_id ?? null,
    organization_name: organization?.organization_name ?? null,
    farm_id: organization?.farm_id ?? null,
  });
});
