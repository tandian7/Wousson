// Cree une invitation puis tente de l'envoyer par courriel.
//
// Deux clients, deux roles, et c'est le point important :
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

import { createClient } from 'jsr:@supabase/supabase-js@2';

const CORS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers':
    'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

/** Ces trois variables sont injectees par la plateforme. */
const SUPABASE_URL = Deno.env.get('SUPABASE_URL')!;
const ANON_KEY = Deno.env.get('SUPABASE_ANON_KEY')!;
const SERVICE_ROLE_KEY = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;

/** Ou l'invite atterrit apres avoir clique. */
const APP_URL = Deno.env.get('APP_URL') ?? 'http://localhost:8080';

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...CORS, 'Content-Type': 'application/json' },
  });
}

Deno.serve(async (request) => {
  if (request.method === 'OPTIONS') {
    return new Response('ok', { headers: CORS });
  }

  const authorization = request.headers.get('Authorization');
  if (!authorization) {
    return json({ error: 'Authentification requise.' }, 401);
  }

  let payload: { email?: string; role?: string; farm_id?: string };
  try {
    payload = await request.json();
  } catch {
    return json({ error: 'Requete invalide.' }, 400);
  }

  const email = payload.email?.trim().toLowerCase();
  const role = payload.role;
  if (!email || !role) {
    return json({ error: 'Adresse et role sont obligatoires.' }, 400);
  }

  // --- 1. Creation, avec les droits de l'appelant -------------------------

  const asCaller = createClient(SUPABASE_URL, ANON_KEY, {
    global: { headers: { Authorization: authorization } },
    auth: { persistSession: false },
  });

  const { data: invitation, error: createError } = await asCaller.rpc(
    'create_invitation',
    { p_email: email, p_role: role, p_farm_id: payload.farm_id ?? null },
  );

  if (createError) {
    // Les codes viennent de `create_invitation` et disent quelque chose
    // d'utile a l'utilisateur. On ne renvoie jamais la trace brute.
    const status = createError.code === '42501' ? 403 : 400;
    const message =
      createError.code === '42501'
        ? "Vous n'avez pas le droit d'inviter dans cette organisation."
        : createError.code === '23505'
          ? 'Cette adresse est deja membre de votre organisation.'
          : createError.message;
    return json({ error: message }, status);
  }

  const token = invitation.token as string;
  const acceptUrl = `${APP_URL}/accept-invitation?token=${token}`;

  // --- 2. Envoi, avec la cle serveur -------------------------------------

  const asAdmin = createClient(SUPABASE_URL, SERVICE_ROLE_KEY, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  let delivered = false;
  let deliveryNote: string | null = null;

  const { error: inviteError } = await asAdmin.auth.admin.inviteUserByEmail(
    email,
    { redirectTo: acceptUrl },
  );

  if (!inviteError) {
    delivered = true;
  } else {
    // Cas courant : le compte existe deja. `inviteUserByEmail` ne sait
    // alors rien faire, mais un lien magique fonctionne.
    const { error: linkError } = await asAdmin.auth.admin.generateLink({
      type: 'magiclink',
      email,
      options: { redirectTo: acceptUrl },
    });
    if (!linkError) {
      delivered = true;
    } else {
      // L'invitation EXISTE malgre l'echec d'envoi. Le lien est renvoye
      // au client pour transmission manuelle : perdre l'invitation parce
      // que le courriel n'est pas parti serait le pire resultat.
      deliveryNote = inviteError.message;
    }
  }

  return json({
    invitation_id: invitation.invitation_id,
    email: invitation.email,
    role: invitation.role,
    expires_at: invitation.expires_at,
    token,
    accept_url: acceptUrl,
    delivered_by_email: delivered,
    delivery_note: deliveryNote,
  });
});
