// La preuve du mot de passe, pour un geste qui ne se defait pas.
//
// ELLE SE FAIT ICI ET NON DANS L'APPLICATION. `signInWithPassword` y
// remplacerait la session de l'appareil a chaque tentative, reussie ou non
// (ADR-017). La session ouverte par ce controle ne sert qu'a lui, et elle
// est fermee aussitot.

import { CLIENT_KEY, serviceClient, SUPABASE_URL } from './service.ts';

/**
 * `rate_limited` n'est pas `invalid` : sans cette distinction, quelqu'un
 * qui a bien tape son mot de passe lirait qu'il ne correspond pas.
 */
export type PasswordProof = 'ok' | 'invalid' | 'rate_limited';

export async function provePassword(
  email: string,
  password: string,
): Promise<PasswordProof> {
  const controle = await fetch(
    `${SUPABASE_URL}/auth/v1/token?grant_type=password`,
    {
      method: 'POST',
      headers: { apikey: CLIENT_KEY!, 'Content-Type': 'application/json' },
      body: JSON.stringify({ email, password }),
    },
  );
  const preuve = await controle.json().catch(() => null);

  if (controle.status === 429) return 'rate_limited';
  if (!controle.ok || !preuve?.access_token) return 'invalid';

  // `local` : seule la session de controle est fermee, l'appareil reste
  // connecte.
  const { error } = await serviceClient().auth.admin.signOut(
    preuve.access_token,
    'local',
  );
  if (error) {
    console.error(`Session de contrôle non fermée : ${error.message}`);
  }

  return 'ok';
}
