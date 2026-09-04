// Demande d'un lien de reinitialisation, sans etat PKCE.
//
// POURQUOI PASSER PAR LE SERVEUR POUR UNE SIMPLE DEMANDE. Le SDK Dart
// utilise le flux PKCE : `resetPasswordForEmail` cree un etat de flux et
// GoTrue range alors le jeton prefixe `pkce_`. Le verifier suppose le
// `code_verifier`, qui vit dans le navigateur AYANT FAIT LA DEMANDE. Un
// serveur ne peut donc pas verifier un tel jeton -- et c'est justement ce
// que `reset-password` doit faire pour n'ouvrir aucune session.
//
// Le client JS, lui, est en flux implicite par defaut : le jeton range est
// un condensat nu, que `verifyOtp` verifie sans rien d'autre.
//
// Voir `docs/architecture/ADR-014-reinitialisation-sans-session.md`.
//
// AUCUN COURRIEL N'EST ENVOYE D'ICI. C'est GoTrue qui envoie, par le SMTP
// configure au niveau du projet. Cette fonction ne fait que demander.
//
// CE QU'ELLE OUVRE, ET CE QU'ELLE N'OUVRE PAS. Elle repond sans JWT --
// quelqu'un qui a oublie son mot de passe n'a pas de session. N'importe
// qui peut donc declencher l'envoi d'un courriel a une adresse
// quelconque : exactement ce que permet deja `/auth/v1/recover`, ouvert
// par nature. Le quota de GoTrue est la limite reelle, et le 429 qui en
// resulte est le seul echec que le client apprend. Ce qui reste ferme :
// aucune reponse ne dit si un compte existe, et le jeton part par
// courriel, jamais dans cette reponse.

import { createClient } from 'jsr:@supabase/supabase-js@2';

import { cors } from '../_shared/origins.ts';

const Code = {
  invalidRequest: 'invalid_request',
  rateLimited: 'rate_limited',
  misconfigured: 'misconfigured',
} as const;

const SUPABASE_URL = Deno.env.get('SUPABASE_URL');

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

const EMAIL = /^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/;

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

  if (!SUPABASE_URL || !CLIENT_KEY) {
    console.error('SUPABASE_URL ou cle publiable absente.');
    return json(
      {
        code: Code.misconfigured,
        error: 'Le service de reinitialisation n est pas configure.',
      },
      503,
    );
  }

  let payload: { email?: string };
  try {
    payload = await request.json();
  } catch {
    return json({ code: Code.invalidRequest, error: 'Requete invalide.' }, 400);
  }

  const email = payload.email?.trim().toLowerCase();
  if (!email || !EMAIL.test(email)) {
    return json({ code: Code.invalidRequest, error: 'Adresse invalide.' }, 400);
  }

  // `flowType: 'implicit'` EST TOUTE LA RAISON D'ETRE DE CETTE FONCTION.
  // C'est deja le defaut du client JS, mais un defaut se retourne a une
  // montee de version : bascule en `pkce`, GoTrue rangerait un jeton
  // `pkce_...` que `reset-password` ne pourrait plus verifier, et le
  // parcours casserait sans qu'aucune ligne du depot ait change.
  const client = createClient(SUPABASE_URL, CLIENT_KEY, {
    auth: {
      persistSession: false,
      autoRefreshToken: false,
      flowType: 'implicit',
    },
  });

  // AUCUN `redirectTo`. Le modele de courriel construit l'adresse
  // lui-meme, a partir de `{{ .SiteURL }}` et de `{{ .TokenHash }}` : lui
  // passer une redirection ne changerait rien au lien et donnerait a
  // croire le contraire. Voir docs/deploiement.md.
  const { error } = await client.auth.resetPasswordForEmail(email);

  if (error) {
    // LE QUOTA SE DIT, LE RESTE NON. Une adresse inconnue et une adresse
    // connue doivent produire la meme reponse, sans quoi cette fonction
    // devient un annuaire de comptes : on saisit des adresses jusqu'a
    // trouver celles qui repondent autrement. Meme regle que l'ecran, et
    // que `SignInRejected`.
    if (error.status === 429) {
      return json(
        {
          code: Code.rateLimited,
          error: 'Trop de demandes en peu de temps. Reessayez dans une heure.',
        },
        429,
      );
    }
    console.error(`Demande refusee : ${error.message}`);
  }

  return json({ ok: true });
});
