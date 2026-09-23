// Confirmation d'une inscription, sans ouvrir de session (ADR-023).
//
// Le lien du courriel porte `{{ .TokenHash }}` vers `/confirm-signup` de
// l'application, qui transmet le jeton ici. La fonction le verifie, ferme
// la session que GoTrue ouvre en retour, et ne rend que `{ ok: true }`.
// L'utilisateur se connecte ensuite avec son mot de passe : c'est la
// preuve qu'il le connait, et qu'il ne suffit pas de lire une boite aux
// lettres pour entrer (ADR-014).

import { createClient } from 'jsr:@supabase/supabase-js@2';

import { cors } from '../_shared/origins.ts';
import { CLIENT_KEY, SERVER_KEY, SUPABASE_URL, serviceClient } from '../_shared/service.ts';

const Code = {
  invalidRequest: 'invalid_request',
  invalidToken: 'invalid_token',
  misconfigured: 'misconfigured',
} as const;

Deno.serve(async (request) => {
  const enTetes = cors(request);

  function json(body: unknown, status = 200): Response {
    return new Response(JSON.stringify(body), {
      status,
      headers: { ...enTetes, 'Content-Type': 'application/json' },
    });
  }

  if (request.method === 'OPTIONS') {
    return new Response('ok', { headers: enTetes });
  }

  if (!SUPABASE_URL || !CLIENT_KEY || !SERVER_KEY) {
    console.error('Cle ou adresse du projet absente.');
    return json(
      { code: Code.misconfigured, error: 'Le service d’inscription n’est pas configuré.' },
      503,
    );
  }

  let payload: { token_hash?: string };
  try {
    payload = await request.json();
  } catch {
    return json({ code: Code.invalidRequest, error: 'Requête invalide.' }, 400);
  }

  const tokenHash = payload.token_hash?.trim();
  if (!tokenHash) {
    return json({ code: Code.invalidRequest, error: 'Jeton absent.' }, 400);
  }

  const verificateur = createClient(SUPABASE_URL, CLIENT_KEY, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  const { data, error } = await verificateur.auth.verifyOtp({
    token_hash: tokenHash,
    type: 'signup',
  });

  if (error || !data?.session) {
    // L'expire et l'inexistant se confondent : l'appelant n'a pas a savoir
    // lequel.
    console.error(`Jeton refuse : ${error?.message ?? 'sans session'}`);
    return json(
      {
        code: Code.invalidToken,
        error: 'Ce lien a expiré ou a déjà servi. Connectez-vous : si votre adresse est déjà confirmée, vous entrerez. Sinon, inscrivez-vous de nouveau avec la même adresse, un nouveau lien partira.',
      },
      400,
    );
  }

  // La session obtenue ne sort pas d'ici.
  const { error: erreurRevocation } = await serviceClient().auth.admin.signOut(
    data.session.access_token,
    'global',
  );
  if (erreurRevocation) {
    // L'adresse EST confirmee : echouer ici ferait recommencer un geste
    // deja fait, avec un jeton desormais mort.
    console.error(`Revocation incomplete : ${erreurRevocation.message}`);
  }

  return json({ ok: true });
});
