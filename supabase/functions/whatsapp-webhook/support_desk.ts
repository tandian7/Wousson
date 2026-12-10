// L’assistant support WhatsApp, côté base et réseau (ADR-055).
//
// La décision vient de `matchSupport` ; ici on lit l’état, on écrit, on
// envoie et on prévient l’équipe. Clé serveur : ces tables n’appartiennent
// à aucune organisation, et un numéro inconnu n’a personne au nom de qui agir.

import type { SupabaseClient } from 'jsr:@supabase/supabase-js@2';

import { APP_ORIGIN } from '../_shared/origins.ts';
import { providerError, safeError } from '../_shared/whatsapp/logs.ts';
import { maskPhone, type Inbound, type Outbound } from '../_shared/whatsapp/meta.ts';
import {
  DAILY_INBOUND_LIMIT,
  matchSupport,
  MEMBER_SUPPORT_MS,
  statusOnArrival,
  transcriptLine,
  type SupportSource,
  type SupportStatus,
} from '../_shared/whatsapp/support.ts';
import { supportTexts } from '../_shared/whatsapp/support-texts.fr.ts';

const TEAM_EMAIL = 'contact@wousson.com';
const BODY_MAX = 4096;

export type SupportRow = {
  id: string;
  status: SupportStatus;
  last_inbound_at: string | null;
  support_until: string | null;
};

/** Renvoie `true` si tous les messages ont été acceptés par Meta. */
export type Send = (phone: string, messages: Outbound[]) => Promise<boolean>;

const COLUMNS = 'id, status, last_inbound_at, support_until';

/**
 * Efface ce qui a plus de 90 jours. À appeler AVANT `loadSupportConversation` :
 * la conversation d’une personne revenue après 90 jours disparaît ici, et se
 * recrée proprement plutôt que de recevoir un message orphelin.
 */
export async function purgeSupport(admin: SupabaseClient): Promise<void> {
  const { error } = await admin.rpc('support_purge');
  if (error) console.error('whatsapp-webhook : purge du support', safeError(error));
}

export async function loadSupportConversation(admin: SupabaseClient, phone: string): Promise<SupportRow | null> {
  const { data, error } = await admin.from('support_conversations').select(COLUMNS).eq('phone', phone).maybeSingle();
  if (error) throw error;
  return data as SupportRow | null;
}

export async function handleSupport(
  admin: SupabaseClient,
  message: Inbound,
  userId: string | null,
  row: SupportRow | null,
  send: Send,
): Promise<void> {
  const who = maskPhone(message.phone);
  const now = new Date();

  const conversation = row ?? (await createConversation(admin, message.phone));
  const since = new Date(now.getTime() - 24 * 60 * 60 * 1000).toISOString();

  const { count: inbound, error: inboundError } = await admin
    .from('support_messages')
    .select('id', { count: 'exact', head: true })
    .eq('conversation_id', conversation.id)
    .eq('direction', 'in')
    .gte('created_at', since);
  if (inboundError) throw inboundError;
  if ((inbound ?? 0) >= DAILY_INBOUND_LIMIT) {
    console.warn('whatsapp-webhook : support, plafond atteint', { de: who });
    return;
  }

  const status = statusOnArrival(
    conversation.status,
    conversation.last_inbound_at ? new Date(conversation.last_inbound_at) : null,
    now,
  );

  const { count, error: countError } = await admin
    .from('support_messages')
    .select('id', { count: 'exact', head: true })
    .eq('conversation_id', conversation.id)
    .eq('source', 'bot')
    .gte('created_at', since);
  if (countError) throw countError;

  const media = message.choice === '__unsupported';
  const turn = matchSupport(
    { text: message.text, media },
    {
      status,
      botRepliesLast24h: count ?? 0,
      enabled: Deno.env.get('SUPPORT_BOT_ENABLED') !== 'false',
      member: Boolean(userId),
    },
  );

  await insertMessage(admin, {
    conversation_id: conversation.id,
    direction: 'in',
    body: media ? supportTexts.mediaPlaceholder : message.text,
    source: 'user',
    matched_topic: turn.topic,
  });

  const nowIso = now.toISOString();
  const { error: updateError } = await admin
    .from('support_conversations')
    .update({
      status: turn.status,
      last_inbound_at: nowIso,
      updated_at: nowIso,
      user_id: userId,
      support_until: userId && !turn.leave ? new Date(now.getTime() + MEMBER_SUPPORT_MS).toISOString() : null,
      ...(turn.escalate ? { escalated_at: nowIso } : {}),
    })
    .eq('id', conversation.id);
  if (updateError) throw updateError;

  console.log('whatsapp-webhook : support', {
    de: who,
    sujet: turn.topic ?? 'non compris',
    statut: turn.status,
    escalade: turn.escalate,
    réponse: turn.reply ? 'oui' : 'silence',
  });

  if (turn.reply) {
    const sent = await send(message.phone, [{ kind: 'text', body: turn.reply }]);
    if (sent) {
      await insertMessage(admin, {
        conversation_id: conversation.id,
        direction: 'out',
        body: turn.reply,
        source: 'bot',
        matched_topic: turn.topic,
      });
    }
  }

  if (turn.escalate) await notifyTeam(admin, conversation.id, who, Boolean(userId));
}

async function createConversation(admin: SupabaseClient, phone: string): Promise<SupportRow> {
  // Deux messages simultanés d’un même numéro : le second ne crée rien.
  const { error } = await admin.from('support_conversations').upsert(
    { phone, phone_hash: await sha256Hex(phone), phone_masked: maskPhone(phone) },
    { onConflict: 'phone', ignoreDuplicates: true },
  );
  if (error) throw error;
  const created = await loadSupportConversation(admin, phone);
  if (!created) throw new Error('conversation de support introuvable après création');
  return created;
}

async function insertMessage(
  admin: SupabaseClient,
  m: { conversation_id: string; direction: 'in' | 'out'; body: string; source: SupportSource; matched_topic: string | null },
): Promise<void> {
  const { error } = await admin.from('support_messages').insert({ ...m, body: m.body.slice(0, BODY_MAX) });
  if (error) throw error;
}

async function sha256Hex(value: string): Promise<string> {
  const digest = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(value));
  return [...new Uint8Array(digest)].map((b) => b.toString(16).padStart(2, '0')).join('');
}

/** Courriel à l’équipe. Un échec se journalise : l’escalade reste visible dans l’application. */
async function notifyTeam(admin: SupabaseClient, conversationId: string, who: string, linked: boolean): Promise<void> {
  const apiKey = Deno.env.get('BREVO_API_KEY');
  if (!apiKey) {
    console.warn('whatsapp-webhook : BREVO_API_KEY absente, escalade sans courriel', { de: who });
    return;
  }
  try {
    const { data, error } = await admin
      .from('support_messages')
      .select('source, body, created_at')
      .eq('conversation_id', conversationId)
      .order('created_at', { ascending: false })
      .limit(10);
    if (error) throw error;
    const lines = (data ?? [])
      .reverse()
      .map((m) => transcriptLine(m.source as SupportSource, new Date(m.created_at), m.body));

    const response = await fetch('https://api.brevo.com/v3/smtp/email', {
      method: 'POST',
      headers: { 'api-key': apiKey, 'content-type': 'application/json', accept: 'application/json' },
      body: JSON.stringify({
        sender: { email: Deno.env.get('SUPPORT_EMAIL_FROM') || 'noreply@wousson.com', name: 'Wousson' },
        to: [{ email: TEAM_EMAIL }],
        subject: supportTexts.escalationSubject(who),
        textContent: supportTexts.escalationBody(who, linked, lines, `${APP_ORIGIN}/platform/whatsapp/${conversationId}`),
      }),
    });
    if (response.ok) {
      console.log('whatsapp-webhook : équipe prévenue par courriel', { de: who });
    } else {
      console.error('whatsapp-webhook : courriel d’escalade refusé', providerError(response.status, await response.text()));
    }
  } catch (error) {
    console.error('whatsapp-webhook : courriel d’escalade', safeError(error));
  }
}
