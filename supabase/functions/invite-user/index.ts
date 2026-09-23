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
//      est refuse par `create_invitation`, exactement comme s'il appelait
//      le RPC directement.
//
//   2. Un client a cle serveur envoie le courriel. Cette cle n'est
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

import { APP_ORIGIN, cors } from '../_shared/origins.ts';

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

  // --- Pourquoi l'envoi a manque -----------------------------------------
  //
  // `email_not_sent` couvrait TOUT ce qui n'etait pas un quota, et c'est
  // ce qui a coute une matinee de diagnostic : un relais SMTP absent, une
  // cle serveur refusee et un modele de courriel casse produisaient le
  // meme mot. Aucun des trois ne se corrige au meme endroit.
  //
  // Ces codes disent OU regarder, jamais ce que le service a repondu :
  // le message brut reste au journal.

  /** GoTrue a refuse la cle serveur : 401 ou 403 sur l'API d'administration. */
  emailKeyRejected: 'email_key_rejected',

  /** Le relais a refuse le message : SMTP absent, ou modele illisible. */
  emailProviderRefused: 'email_provider_refused',

  /** L'adresse d'atterrissage n'est pas dans la liste du projet. */
  emailLinkRefused: 'email_link_refused',
} as const;

/**
 * Ce que GoTrue vient de refuser, et ou le regler.
 *
 * ON NE RENVOIE JAMAIS SON TEXTE. Il nomme des adresses (« User already
 * registered »), parfois des reglages ; l'audit API-1 l'a retire de la
 * reponse. Ce qui sort ici est une CATEGORIE, choisie sur le statut HTTP
 * et sur le code de GoTrue, assez pour savoir quoi corriger, jamais
 * assez pour apprendre qui a un compte.
 */
function classerEchecEnvoi(
  status: number | undefined,
  code: string | undefined,
  message: string,
): { code: string; note: string } {
  const texte = message.toLowerCase();

  if (status === 429 || code === 'over_email_send_rate_limit' ||
      texte.includes('rate limit')) {
    return {
      code: Code.emailRateLimited,
      note: "Le quota d'envoi est atteint. Reessayez plus tard.",
    };
  }

  if (status === 401 || status === 403) {
    return {
      code: Code.emailKeyRejected,
      note: "La cle serveur a ete refusee par le service d'authentification.",
    };
  }

  // GoTrue repond 400/422 `validation_failed` quand l'adresse d'arrivee
  // n'est pas dans sa liste de redirections.
  if (texte.includes('redirect')) {
    return {
      code: Code.emailLinkRefused,
      note: "L'adresse d'arrivee du lien n'est pas autorisee par le projet.",
    };
  }

  // « Error sending invite email » : GoTrue a bien cree la demande, c'est
  // l'expedition qui a echoue. SMTP absent ou mal regle, ou modele de
  // courriel que le moteur ne sait pas rendre.
  if ((status !== undefined && status >= 500) ||
      texte.includes('error sending') || texte.includes('smtp') ||
      texte.includes('mailer')) {
    return {
      code: Code.emailProviderRefused,
      note: "Le service d'envoi a refuse le message : verifiez le SMTP du " +
        'projet et le modele « Invite user ».',
    };
  }

  return {
    code: Code.emailNotSent,
    note: "Le courriel n'a pas pu etre envoye.",
  };
}

/** L'adresse a deja un compte : ce n'est pas une panne, c'est un autre envoi. */
function dejaInscrit(status: number | undefined, code: string | undefined,
  message: string): boolean {
  return code === 'email_exists' || code === 'user_already_exists' ||
    (status === 422 && message.toLowerCase().includes('already registered'));
}

/** Injectees par la plateforme. Voir `functions/.env.example`. */
const SUPABASE_URL = Deno.env.get('SUPABASE_URL');

/**
 * Cle issue des dictionnaires injectes par la plateforme.
 *
 * `SUPABASE_SECRET_KEYS` et `SUPABASE_PUBLISHABLE_KEYS` sont du JSON, pas
 * des chaines : les lire brut donnerait une cle invalide sans rien dire.
 * Un contenu illisible retombe sur l'ancienne cle plutot que de jeter,
 * la panne se verrait alors a l'invitation, pas au demarrage.
 */
function keyFrom(dictName: string, legacyName: string): string | undefined {
  const raw = Deno.env.get(dictName);
  if (raw) {
    try {
      const parsed = JSON.parse(raw) as Record<string, unknown>;
      const candidate = parsed?.default;

      // UNE CLE EST UNE CHAINE, ET RIEN D'AUTRE. `if (parsed.default)` a
      // laissait passer un objet : le client posait alors
      // `apikey: [object Object]`, et GoTrue repondait « Invalid API key »
      // une panne qui ne se voit qu'a l'envoi, et qui ressemble a tout
      // sauf a un probleme de configuration. Le dictionnaire peut aussi
      // envelopper la valeur : on lit les deux formes, et on retombe sur
      // l'ancienne cle pour le reste.
      if (typeof candidate === 'string' && candidate.trim() !== '') {
        return candidate;
      }
      if (candidate && typeof candidate === 'object') {
        const enveloppee = (candidate as { api_key?: unknown }).api_key;
        if (typeof enveloppee === 'string' && enveloppee.trim() !== '') {
          return enveloppee;
        }
      }
      console.error(
        `${dictName} ne porte pas de cle 'default' exploitable ; ` +
          `repli sur ${legacyName}.`,
      );
    } catch {
      console.error(`${dictName} illisible ; repli sur ${legacyName}.`);
    }
  }
  return Deno.env.get(legacyName);
}

// Supabase retire `anon` et `service_role` fin 2026. Les dictionnaires
// l'emportent des qu'ils existent, sans rien a poser a la main.
const CLIENT_KEY = keyFrom('SUPABASE_PUBLISHABLE_KEYS', 'SUPABASE_ANON_KEY');
const SERVER_KEY = keyFrom('SUPABASE_SECRET_KEYS', 'SUPABASE_SERVICE_ROLE_KEY');

/**
 * Adresse plausible. On ne valide pas plus loin : la seule preuve qu'une
 * adresse existe est qu'un courriel y arrive.
 */
const EMAIL = /^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/;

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

  // --- 0. La configuration, AVANT tout le reste ---------------------------
  //
  // C'ETAIT LA PANNE. Ces variables etaient lues avec `!`, une assertion
  // TypeScript qui ne verifie rien a l'execution. Une cle absente donnait
  // `createClient(url, undefined)` : le client n'envoyait alors AUCUN
  // en-tete `apikey`, et l'appel a `/auth/v1/invite` echouait sur
  // « No apikey request header or url param was found », un message qui
  // ne dit pas qu'un secret manque.
  //
  // On le dit maintenant, et sans jamais nommer de valeur.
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
    /** Blocs de gestes (ADR-027). Absents : ceux du role par defaut. */
    duties?: string[];
    name?: string;
    manager_email?: string;
    farm_name?: string;
    /**
     * Organisation visee, pour l'equipe plateforme seule.
     *
     * ELLE NE DONNE AUCUN DROIT. `create_invitation` n'honore ce parametre
     * que si l'appelant est `platform_admin` ; pour tout le monde d'autre,
     * la valeur est ignoree au profit de sa propre organisation. Sans lui,
     * la plateforme ne pouvait REINVITER personne : elle n'a pas
     * d'organisation, et la fonction refusait donc « aucune organisation
     * active ». Le seul geste possible etait d'ouvrir un nouveau client.
     */
    organization_id?: string;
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

  const asCaller = createClient(SUPABASE_URL!, CLIENT_KEY!, {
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
      p_organization_id: payload.organization_id ?? null,
      p_duties: payload.duties ?? null,
      // MEME DUREE QU'A L'OUVERTURE DU CLIENT quand c'est la plateforme
      // qui pose l'invitation : reinviter un responsable est le meme
      // geste que l'inviter la premiere fois, et lui laisser deux
      // semaines de moins n'aurait aucune raison d'etre.
      p_valid_for: payload.organization_id ? '14 days' : '7 days',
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
        // `invitations_scope_guard` : un gestionnaire doit etre rattache a
        // une ferme, un responsable ne doit pas l'etre.
        // Ce message-la est ECRIT POUR L'UTILISATEUR dans la contrainte
        // elle-meme, et lui dire « rattachez une ferme » est exactement
        // ce dont il a besoin.
        return fail(
          Code.invalidRequest,
          createError.message,
          400,
        );
      default:
        // AUCUN MESSAGE BRUT VERS LE CLIENT. Il portait le texte
        // PostgreSQL : noms de contraintes, de colonnes, parfois la
        // valeur qui a echoue. Le detail part au journal du serveur, ou
        // il sert au diagnostic sans etre lisible par l'appelant.
        console.error(`create_invitation : ${createError.code}`);
        return fail(
          Code.serverError,
          "L'invitation n'a pas pu etre creee.",
          400,
        );
    }
  }

  // `provision_organization` enveloppe l'invitation ; `create_invitation`
  // la retourne a plat. On ramene les deux a la meme forme.
  const invitation = (provisioning
    ? (created as Record<string, unknown>).invitation
    : created) as Record<string, unknown>;

  const token = invitation.token as string;
  // OU L'INVITE ATTERRIT. `APP_ORIGIN` refuse une adresse locale sur un
  // backend heberge : GoTrue n'aurait pas honore la redirection, et
  // l'invite serait tombe sur l'accueil sans jamais voir son formulaire.
  const acceptUrl = `${APP_ORIGIN}/accept-invitation?token=${token}`;

  // --- 2. Envoi, avec la cle serveur -------------------------------------

  const asAdmin = createClient(SUPABASE_URL!, SERVER_KEY!, {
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
    const status = inviteError.status;
    const gotrueCode = (inviteError as { code?: string }).code;

    // --- L'ADRESSE A DEJA UN COMPTE ---------------------------------------
    //
    // `inviteUserByEmail` CREE le compte : elle refuse donc de servir deux
    // fois. C'etait un cul-de-sac, toute reinvitation d'une adresse deja
    // invitee echouait, et la seule issue etait de recopier un lien que le
    // destinataire ne pouvait de toute facon pas ouvrir : sans mot de
    // passe et sans inscription libre, il n'avait aucun moyen d'ouvrir la
    // session que `accept_invitation` exige.
    //
    // Un lien de connexion regle exactement cela. C'est le meme GoTrue, le
    // meme atterrissage, et l'invitation en base est deja la : le
    // destinataire arrive connecte sur son formulaire d'acceptation.
    //
    // LE RESULTAT NE DIT PAS LEQUEL DES DEUX ENVOIS A EU LIEU. Repondre
    // « cette adresse avait deja un compte » rendrait a l'appelant
    // l'enumeration que l'audit API-1 lui a retiree.
    if (dejaInscrit(status, gotrueCode, raw)) {
      const { error: linkError } = await asAdmin.auth.signInWithOtp({
        email,
        options: { emailRedirectTo: acceptUrl, shouldCreateUser: false },
      });

      if (!linkError) {
        delivered = true;
        console.info('Adresse deja inscrite : lien de connexion envoye.');
      } else {
        const classe = classerEchecEnvoi(
          linkError.status,
          (linkError as { code?: string }).code,
          linkError.message ?? '',
        );
        deliveryCode = classe.code;
        deliveryNote = classe.note;
        console.error(
          `Lien de connexion impossible (${classe.code}) : ${linkError.message}`,
        );
      }
    } else {
      // ON NE PRETEND PAS AVOIR ENVOYE. Le repli precedent appelait
      // `generateLink`, qui FABRIQUE un lien sans envoyer le moindre
      // courriel, et marquait pourtant l'invitation comme delivree. Le
      // responsable attendait un message qui ne partait jamais.
      //
      // MAIS LE MESSAGE DE GOTRUE NE SORT PLUS : voir `classerEchecEnvoi`.
      // Ce qui sort est la categorie ; le texte reste au journal.
      const classe = classerEchecEnvoi(status, gotrueCode, raw);
      deliveryCode = classe.code;
      deliveryNote = classe.note;
      console.error(
        `Envoi impossible (${classe.code}, statut ${status ?? '?'}) : ${raw}`,
      );
    }
  }

  // L'invitation EXISTE meme si l'envoi a echoue. Le lien est renvoye,
  // mais l'application ne le montre qu'en cas d'echec : perdre l'invitation
  // parce que le courriel n'est pas parti serait le pire resultat.
  const organization = provisioning
    ? (created as Record<string, unknown>)
    : null;

  // LE JETON NE SORT QUE SI LE COURRIEL N'EST PAS PARTI.
  //
  // Il figurait dans TOUTES les reponses, succes compris. L'application
  // ne l'affichait qu'en cas d'echec, mais il transitait quand meme,
  // dans une reponse HTTP, donc potentiellement dans un journal
  // d'intermediaire, un cache ou un outil de diagnostic. Un audit l'a
  // releve (API-2).
  //
  // En cas d'echec d'envoi il reste necessaire : sans lui, l'invitation
  // existerait sans qu'aucun moyen ne permette de la transmettre, et le
  // responsable devrait la recreer.
  const recuperation = delivered
    ? {}
    : { token, accept_url: acceptUrl };

  return json({
    invitation_id: invitation.invitation_id,
    email: invitation.email,
    role: invitation.role,
    // Le client verifie que les blocs demandes sont ceux enregistres.
    duties: invitation.duties ?? null,
    expires_at: invitation.expires_at,
    delivered_by_email: delivered,
    delivery_code: deliveryCode,
    delivery_note: deliveryNote,
    organization_id: organization?.organization_id ?? null,
    organization_name: organization?.organization_name ?? null,
    farm_id: organization?.farm_id ?? null,
    ...recuperation,
  });
});
