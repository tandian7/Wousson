// Confirmation d'un changement d'adresse par jeton de courriel, sans
// session cliente.
//
// POURQUOI CETTE FONCTION EXISTE. Le flux livre par Supabase fait verifier
// le lien par le navigateur : GoTrue le valide, puis OUVRE UNE SESSION au
// porteur du courriel. L'utilisateur cliquait sur une confirmation et
// obtenait une connexion. Voir
// `docs/architecture/ADR-017-changement-d-adresse-sans-session.md`.
//
// Ici, le navigateur ne verifie rien. Il transmet le jeton, la fonction
// fait le reste, et ne rend aucune session.
//
// ELLE REPOND SANS JWT, et c'est necessaire : le lien s'ouvre dans la boite
// de la NOUVELLE adresse, souvent sur un autre appareil que celui de la
// demande. Exiger une session interdirait le seul geste attendu. Le jeton
// est la seule autorisation -- a usage unique, emis par GoTrue, et deja
// rattache au compte : rien dans cette requete ne designe qui modifier.
//
// CE N'EST PAS UN CONTOURNEMENT. La cle serveur n'ecrit aucune adresse :
// c'est GoTrue qui bascule, et seulement contre un jeton valide. La cle ne
// sert qu'a refermer la session que la verification produit.

import { createClient } from 'jsr:@supabase/supabase-js@2';

import { cors } from '../_shared/origins.ts';

/**
 * Codes rendus au client.
 *
 * `invalid_token` couvre le jeton expire, deja consomme et inexistant. Les
 * distinguer renseignerait un appelant qui essaie des jetons ; et pour
 * l'utilisateur, les trois se reparent de la meme facon : en refaisant la
 * demande.
 */
const Code = {
  invalidRequest: 'invalid_request',
  invalidToken: 'invalid_token',

  /**
   * Une moitie sur deux.
   *
   * « Secure email change » exige une confirmation par boite. GoTrue repond
   * alors 200 SANS session et SANS erreur : c'est la seule facon de
   * distinguer ce cas d'une reussite. Sans ce code, l'ecran annoncerait un
   * changement fait alors qu'il est a moitie fait -- exactement le silence
   * qui a coute ce bogue.
   */
  pendingOther: 'pending_other_confirmation',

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

/** Voir `request-email-change` : de quoi suivre un parcours, rien de plus. */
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

  let payload: { token_hash?: string };
  try {
    payload = await request.json();
  } catch {
    return fail(Code.invalidRequest, 'Requete invalide.', 400);
  }

  const tokenHash = payload.token_hash?.trim();
  if (!tokenHash) {
    return fail(Code.invalidRequest, 'Jeton absent.', 400);
  }

  console.log('[1/3] confirmation recue');

  // --- 1. Verifier le jeton, sans rendre ce qu'il ouvre --------------------
  //
  // `flowType: 'implicit'` EST UNE CONDITION DE FONCTIONNEMENT, pas une
  // preference. C'est deja le defaut du client JS, mais un defaut se
  // retourne a une montee de version : en `pkce`, `verifyOtp` reclamerait
  // un `code_verifier` que cette fonction n'a pas.
  const verificateur = createClient(SUPABASE_URL!, CLIENT_KEY!, {
    auth: {
      persistSession: false,
      autoRefreshToken: false,
      flowType: 'implicit',
    },
  });

  const { data: verifie, error: erreurJeton } = await verificateur.auth
    .verifyOtp({ token_hash: tokenHash, type: 'email_change' });

  if (erreurJeton) {
    // On ne recopie pas le message de GoTrue : il distingue l'expire de
    // l'inexistant, ce que l'appelant n'a pas a savoir.
    console.error(`Jeton refuse : ${erreurJeton.message}`);
    return fail(
      Code.invalidToken,
      'Ce lien a expire ou a deja servi. Refaites la demande.',
      400,
    );
  }

  const session = verifie?.session;
  const utilisateur = verifie?.user;

  // --- 2. La moitie manquante se dit ---------------------------------------
  //
  // 200, aucune erreur, aucune session : GoTrue vient d'enregistrer UNE des
  // deux confirmations. C'est la seule trace qu'il en donne.
  if (!session || !utilisateur) {
    console.log(
      '[2/3] une confirmation sur deux -- « Secure email change » est actif',
    );
    return fail(
      Code.pendingOther,
      "Cette moitie est confirmee. Un second lien attend dans l'autre boite " +
        'aux lettres : ouvrez-le pour terminer.',
      409,
    );
  }

  console.log(
    `[2/3] jeton valide -- compte ${utilisateur.id}, ` +
      `adresse desormais ${masque(utilisateur.email)}`,
  );

  // --- 3. Refermer la session que la verification a produite ---------------
  //
  // `local` et non `global` : le compte reste ouvert la ou il l'etait. Ce
  // n'est pas une reprise en main, c'est un changement d'adresse -- fermer
  // les appareils de quelqu'un qui corrige une faute de frappe serait une
  // punition.
  const administrateur = createClient(SUPABASE_URL!, SERVER_KEY!, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  const { error: erreurRevocation } = await administrateur.auth.admin.signOut(
    session.access_token,
    'local',
  );

  if (erreurRevocation) {
    // L'adresse EST changee : echouer ici renverrait l'utilisateur
    // recommencer une operation deja faite, avec un jeton desormais mort.
    console.error(`Revocation incomplete : ${erreurRevocation.message}`);
  }

  console.log(`[3/3] changement confirme -- compte ${utilisateur.id}`);

  return json({ ok: true, email: utilisateur.email });
});
