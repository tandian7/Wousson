// L’équipe Wousson répond à une conversation du support WhatsApp (ADR-055).
//
// L’AUTORISATION VIENT DE LA RLS. La conversation est lue avec le jeton de
// l’appelant : seule `app.is_platform_admin()` la rend visible. La clé
// serveur ne sert qu’ensuite, à lire le numéro complet que l’application
// ne voit jamais.
//
// Texte libre, jamais de modèle : Meta ne l’accepte que dans les 24 heures
// qui suivent le dernier message de la personne.

import { cors } from '../_shared/origins.ts';
import { asCaller, missingCore, serviceClient } from '../_shared/service.ts';
import { providerError, safeError } from '../_shared/whatsapp/logs.ts';
import { maskPhone, toCloudApi } from '../_shared/whatsapp/meta.ts';

const WINDOW_MS = 24 * 60 * 60 * 1000;
/** Un double appui renvoie le même texte : il ne repart pas dans ce délai. */
const DUPLICATE_MS = 10_000;
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

Deno.serve(async (request) => {
  const enTetes = cors(request);

  function json(body: unknown, status = 200): Response {
    return new Response(JSON.stringify(body), {
      status,
      headers: { ...enTetes, 'Content-Type': 'application/json' },
    });
  }

  function fail(code: string, error: string, status: number): Response {
    console.error(`réponse du support refusée : ${code}`);
    return json({ code, error }, status);
  }

  if (request.method === 'OPTIONS') {
    return new Response('ok', { headers: enTetes });
  }

  if (request.method !== 'POST') {
    return fail('invalid_request', 'Méthode non prise en charge.', 405);
  }

  const accessToken = Deno.env.get('WHATSAPP_ACCESS_TOKEN');
  const phoneNumberId = Deno.env.get('WHATSAPP_PHONE_NUMBER_ID');
  const absentes = [
    ...missingCore(),
    ...(accessToken ? [] : ['WHATSAPP_ACCESS_TOKEN']),
    ...(phoneNumberId ? [] : ['WHATSAPP_PHONE_NUMBER_ID']),
  ];
  if (absentes.length > 0) {
    console.error(`Variables manquantes : ${absentes.join(', ')}`);
    return fail('misconfigured', 'Le service n’est pas configuré.', 503);
  }

  const authorization = request.headers.get('Authorization');
  if (!authorization) {
    return fail('unauthenticated', 'Session requise.', 401);
  }

  let payload: { conversation_id?: unknown; body?: unknown };
  try {
    payload = await request.json();
  } catch {
    return fail('invalid_request', 'Requête invalide.', 400);
  }

  const conversationId = typeof payload.conversation_id === 'string' ? payload.conversation_id : '';
  const body = typeof payload.body === 'string' ? payload.body.replace(/\r\n?/g, '\n').trim() : '';
  if (!UUID.test(conversationId)) {
    return fail('invalid_request', 'Conversation inconnue.', 400);
  }
  if (body.length < 1 || body.length > 4096) {
    return fail('invalid_request', 'Le message doit compter de 1 à 4096 caractères.', 400);
  }

  const { data: visible, error: readError } = await asCaller(authorization)
    .from('support_conversations')
    .select('id, last_inbound_at')
    .eq('id', conversationId)
    .maybeSingle();
  if (readError) {
    console.error('support_conversations', safeError(readError));
    return fail('server_error', 'La conversation n’a pas pu être lue. Réessayez.', 500);
  }
  if (!visible) {
    return fail('forbidden', 'Réservé à l’équipe Wousson.', 403);
  }

  const last = visible.last_inbound_at ? new Date(visible.last_inbound_at).getTime() : null;
  if (last === null || Date.now() - last > WINDOW_MS) {
    return fail('window_closed', 'Fenêtre fermée : répondez par e-mail.', 409);
  }

  const admin = serviceClient();
  const { data: row, error: phoneError } = await admin
    .from('support_conversations')
    .select('phone')
    .eq('id', conversationId)
    .single();
  if (phoneError || !row) {
    console.error('support_conversations (numéro)', phoneError ? safeError(phoneError) : 'introuvable');
    return fail('server_error', 'La conversation n’a pas pu être lue. Réessayez.', 500);
  }

  const { data: recent, error: recentError } = await admin
    .from('support_messages')
    .select('id')
    .eq('conversation_id', conversationId)
    .eq('source', 'admin')
    .eq('body', body)
    .gte('created_at', new Date(Date.now() - DUPLICATE_MS).toISOString())
    .limit(1);
  if (recentError) {
    console.error('support_messages (doublon)', safeError(recentError));
    return fail('server_error', 'La conversation n’a pas pu être lue. Réessayez.', 500);
  }
  if (recent && recent.length > 0) {
    console.log('whatsapp-support-reply : doublon ignoré', { à: maskPhone(row.phone) });
    return json({ ok: true, duplicate: true });
  }

  const response = await fetch(`https://graph.facebook.com/v23.0/${phoneNumberId}/messages`, {
    method: 'POST',
    headers: {
      authorization: `Bearer ${accessToken}`,
      'content-type': 'application/json',
    },
    body: JSON.stringify(toCloudApi(row.phone, { kind: 'text', body })),
  });
  if (!response.ok) {
    console.error('whatsapp-support-reply : envoi refusé', {
      à: maskPhone(row.phone),
      ...providerError(response.status, await response.text()),
    });
    return fail('send_failed', 'WhatsApp a refusé le message. Réessayez ou répondez par e-mail.', 502);
  }

  const { error: insertError } = await admin.from('support_messages').insert({
    conversation_id: conversationId,
    direction: 'out',
    body,
    source: 'admin',
  });
  const { error: updateError } = await admin
    .from('support_conversations')
    .update({ updated_at: new Date().toISOString() })
    .eq('id', conversationId);
  if (insertError || updateError) {
    // Le message est parti : on ne le fait pas renvoyer par l’écran.
    console.error('whatsapp-support-reply : envoyé mais non enregistré', {
      message: insertError ? safeError(insertError) : null,
      conversation: updateError ? safeError(updateError) : null,
    });
  }

  console.log('whatsapp-support-reply : envoyé', { à: maskPhone(row.phone) });
  return json({ ok: true });
});
