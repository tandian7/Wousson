// Le client serveur, et la lecture des cles.
//
// POURQUOI CE FICHIER EXISTE. `keyFrom` etait recopie a l'identique dans
// quatre fonctions. Supabase remplace `SUPABASE_ANON_KEY` et
// `SUPABASE_SERVICE_ROLE_KEY` par deux dictionnaires JSON ; le jour ou les
// anciennes disparaissent, il y avait quatre endroits a corriger, et rien
// pour dire lequel avait ete oublie.

import { createClient, type SupabaseClient } from 'jsr:@supabase/supabase-js@2';

export const SUPABASE_URL = Deno.env.get('SUPABASE_URL');

/**
 * Une cle, lue du dictionnaire quand il existe, de l'ancienne variable
 * sinon.
 *
 * `SUPABASE_SECRET_KEYS` et `SUPABASE_PUBLISHABLE_KEYS` sont du JSON, pas
 * des chaines : `{"default": "sb_secret_..."}`.
 */
export function keyFrom(dictName: string, legacyName: string): string | undefined {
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

export const CLIENT_KEY = keyFrom('SUPABASE_PUBLISHABLE_KEYS', 'SUPABASE_ANON_KEY');
export const SERVER_KEY = keyFrom('SUPABASE_SECRET_KEYS', 'SUPABASE_SERVICE_ROLE_KEY');

/**
 * Client `service_role`. Contourne RLS.
 *
 * RESERVE A CE QUI N'A PAS D'UTILISATEUR : un webhook d'operateur telecom
 * n'a pas de session Supabase. Pour repondre a un appel client, on prend
 * [asCaller] : la requete reste soumise a RLS et au role de l'appelant.
 */
export function serviceClient(): SupabaseClient {
  return createClient(SUPABASE_URL!, SERVER_KEY!, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
}

/**
 * Client agissant AU NOM de l'appelant, avec son jeton.
 *
 * C'est ce qui fait que `payments-checkout` ne peut pas ouvrir une
 * intention chez le voisin : la fonction SQL lit `auth.uid()` et verifie le
 * role, exactement comme si l'application l'avait appelee directement.
 */
export function asCaller(authorization: string): SupabaseClient {
  return createClient(SUPABASE_URL!, CLIENT_KEY!, {
    auth: { persistSession: false, autoRefreshToken: false },
    global: { headers: { Authorization: authorization } },
  });
}

function absentes(paires: [string, string | undefined][]): string[] {
  return paires.filter(([, value]) => !value).map(([name]) => name);
}

/**
 * Ce qui manque pour agir sans utilisateur : un webhook, une tache.
 *
 * LA CLE PUBLIABLE N'Y FIGURE PAS. L'exiger ferait repondre 503 a un
 * webhook parfaitement capable de travailler -- il n'a personne au nom de
 * qui agir.
 */
export function missingServer(): string[] {
  return absentes([
    ['SUPABASE_URL', SUPABASE_URL],
    ['SUPABASE_SECRET_KEYS ou SUPABASE_SERVICE_ROLE_KEY', SERVER_KEY],
  ]);
}

/** Ce qui manque pour agir AU NOM d'un appelant, en plus du reste. */
export function missingCore(): string[] {
  return [
    ...missingServer(),
    ...absentes([
      ['SUPABASE_PUBLISHABLE_KEYS ou SUPABASE_ANON_KEY', CLIENT_KEY],
    ]),
  ];
}
