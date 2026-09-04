// Changement de mot de passe par jeton de courriel, sans session cliente.
//
// POURQUOI CETTE FONCTION EXISTE. Le flux livre par Supabase fait verifier
// le lien par le navigateur, ce qui OUVRE UNE SESSION au porteur du
// courriel : il entre dans le produit avec tous les droits de son role
// sans avoir prouve qu'il connait un mot de passe. Voir
// `docs/architecture/ADR-014-reinitialisation-sans-session.md`.
//
// Ici, le navigateur ne verifie rien. Il transmet le jeton, la fonction
// fait le reste, et ne rend aucune session.
//
// SEULE FONCTION DU PROJET OUVERTE SANS JWT. C'est son objet meme :
// quelqu'un qui a oublie son mot de passe n'a, par definition, pas de
// session. `verify_jwt = false` est declare dans `supabase/config.toml`,
// pour que ce ne soit pas un drapeau oublie sur une ligne de commande.
// Ce que cette ouverture coute est examine dans l'ADR : le jeton est la
// seule autorisation, il est a usage unique, aucune adresse n'entre, et
// rien ne sort.

import { createClient } from 'jsr:@supabase/supabase-js@2';

/**
 * Origines autorisees a invoquer cette fonction.
 *
 * Meme regle que `invite-user` : une origine inconnue ne recoit aucun
 * en-tete d'autorisation, et le navigateur bloque la reponse de lui-meme.
 */
const ORIGINES = new Set(
  [
    Deno.env.get('APP_URL'),
    Deno.env.get('APP_URL_STAGING'),
    'http://localhost:8080',
    'http://localhost:3000',
  ]
    .filter((v): v is string => !!v)
    .map((v) => {
      try {
        return new URL(v).origin;
      } catch {
        return null;
      }
    })
    .filter((v): v is string => !!v),
);

function cors(request: Request): Record<string, string> {
  const origine = request.headers.get('Origin');
  const base: Record<string, string> = {
    'Access-Control-Allow-Headers':
      'authorization, x-client-info, apikey, content-type',
    'Access-Control-Allow-Methods': 'POST, OPTIONS',
    Vary: 'Origin',
  };

  if (origine && ORIGINES.has(origine)) {
    base['Access-Control-Allow-Origin'] = origine;
  }

  return base;
}

/**
 * Codes rendus au client.
 *
 * `invalid_token` couvre le jeton expire, deja consomme et inexistant. Les
 * distinguer renseignerait un appelant qui essaie des jetons ; et pour
 * l'utilisateur, les trois se reparent de la meme facon : en redemandant
 * un courriel.
 */
const Code = {
  invalidRequest: 'invalid_request',
  weakPassword: 'weak_password',
  invalidToken: 'invalid_token',
  misconfigured: 'misconfigured',
  serverError: 'server_error',
} as const;

/** Injectees par la plateforme. */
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

/**
 * Longueur minimale du mot de passe.
 *
 * Huit caracteres, comme le reglage du projet et comme l'ecran Flutter. Les
 * trois doivent s'accorder : une regle serveur plus stricte que l'ecran
 * produit un refus sur une condition jamais annoncee.
 */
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
      'Le service de reinitialisation n est pas configure. ' +
        `Variables absentes : ${missing.join(', ')}.`,
      503,
    );
  }

  let payload: { token_hash?: string; password?: string };
  try {
    payload = await request.json();
  } catch {
    return fail(Code.invalidRequest, 'Requete invalide.', 400);
  }

  const tokenHash = payload.token_hash?.trim();
  const password = payload.password;

  if (!tokenHash) {
    return fail(Code.invalidRequest, 'Jeton absent.', 400);
  }

  if (!password || password.length < LONGUEUR_MINIMALE) {
    return fail(
      Code.weakPassword,
      `Le mot de passe doit compter au moins ${LONGUEUR_MINIMALE} caracteres.`,
      400,
    );
  }

  // --- 1. Verifier le jeton, sans rendre ce qu'il ouvre --------------------
  //
  // `verifyOtp` cree une session. Elle reste ici : c'est la difference
  // entre cette fonction et le flux par defaut.
  //
  // `persistSession: false` evite d'ecrire quoi que ce soit dans le
  // stockage de l'instance -- une fonction sert plusieurs appels.
  const verificateur = createClient(SUPABASE_URL!, CLIENT_KEY!, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  const { data: verifie, error: erreurJeton } = await verificateur.auth
    .verifyOtp({ token_hash: tokenHash, type: 'recovery' });

  const session = verifie?.session;
  const userId = verifie?.user?.id;

  if (erreurJeton || !session || !userId) {
    // On ne recopie pas le message de GoTrue : il distingue l'expire de
    // l'inexistant, ce que l'appelant n'a pas a savoir.
    console.error(`Jeton refuse : ${erreurJeton?.message ?? 'sans session'}`);
    return fail(
      Code.invalidToken,
      'Ce lien a expire ou a deja servi. Demandez-en un nouveau.',
      400,
    );
  }

  // --- 2. Ecrire le mot de passe, avec la cle serveur ---------------------
  const administrateur = createClient(SUPABASE_URL!, SERVER_KEY!, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  const { error: erreurEcriture } = await administrateur.auth.admin
    .updateUserById(userId, { password });

  if (erreurEcriture) {
    console.error(`Ecriture refusee : ${erreurEcriture.message}`);
    // Un mot de passe refuse par la politique du projet est le seul cas
    // que l'utilisateur peut corriger lui-meme.
    const faible = erreurEcriture.status === 422;
    return fail(
      faible ? Code.weakPassword : Code.serverError,
      faible
        ? 'Ce mot de passe est refuse. Choisissez-en un autre.'
        : 'Le mot de passe n a pas pu etre change. Reessayez.',
      faible ? 400 : 500,
    );
  }

  // --- 3. Fermer toutes les sessions, y compris la notre -------------------
  //
  // CE N'EST PAS DU MENAGE. Quelqu'un qui reinitialise son mot de passe
  // croit expulser celui qui aurait pris son compte. Sans cette
  // revocation, l'intrus garde sa session : le geste ne tient pas sa
  // promesse. La session ouverte a l'etape 1 disparait avec les autres.
  const { error: erreurRevocation } = await administrateur.auth.admin.signOut(
    session.access_token,
    'global',
  );

  if (erreurRevocation) {
    // Le mot de passe EST change : echouer ici renverrait l'utilisateur
    // recommencer une operation deja faite, avec un jeton desormais mort.
    console.error(`Revocation incomplete : ${erreurRevocation.message}`);
  }

  return json({ ok: true });
});
