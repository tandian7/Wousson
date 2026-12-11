// La saisie libre et vocale (ADR-056), côté base et réseau. La décision
// vient de `freeEntry` ; ici on lit l'attente, on télécharge, on transcrit
// et on écrit. L'audio reste en mémoire : ni Storage, ni base, ni journal.

import type postgres from 'npm:postgres@3.4.5';
import type { SupabaseClient } from 'jsr:@supabase/supabase-js@2';

import type { Action } from '../_shared/whatsapp/conversation.ts';
import { freeEntry, type FreeTurn, type Member, type Pending, type PendingPayload, type WriteResult } from '../_shared/whatsapp/free-entry.ts';
import { safeError } from '../_shared/whatsapp/logs.ts';
import { maskPhone, type Inbound } from '../_shared/whatsapp/meta.ts';
import type { EntryDraft, Source } from '../_shared/whatsapp/parse-ponte.ts';
import { transcriberFromEnv } from '../_shared/whatsapp/transcribe.ts';
import { downloadVoice, phoneHash, voiceInputEnabled, type AudioMessage } from '../_shared/whatsapp/voice.ts';

type AsMember = <T>(userId: string, fn: (tx: postgres.TransactionSql) => Promise<T>) => Promise<T>;

export type FreeEntryDeps = {
  admin: SupabaseClient;
  asMember: AsMember;
  write: (actions: Action[], day: string) => Promise<WriteResult>;
  accessToken: string;
};

/** L'attente du numéro, expirée comprise : à lire AVANT `purgePending`. */
export async function loadPending(admin: SupabaseClient, phone: string): Promise<Pending | null> {
  const { data, error } = await admin
    .from('whatsapp_pending_entries')
    .select('user_id, organization_id, farm_id, payload, transcript, source, expires_at')
    .eq('phone_hash', await phoneHash(phone))
    .maybeSingle();
  if (error) throw error;
  if (!data) return null;
  return {
    userId: data.user_id,
    organizationId: data.organization_id,
    farmId: data.farm_id,
    payload: data.payload as PendingPayload,
    transcript: data.transcript,
    source: data.source as Source,
    expiresAt: new Date(data.expires_at),
  };
}

/** Attentes expirées et comptages de plus de 24 heures. Un échec n'arrête rien. */
export async function purgePending(admin: SupabaseClient): Promise<void> {
  const { error } = await admin.rpc('whatsapp_purge_pending');
  if (error) console.error('whatsapp-webhook : purge des saisies en attente', safeError(error));
}

export function handleFreeEntry(
  deps: FreeEntryDeps,
  message: Inbound,
  audio: AudioMessage | undefined,
  guidedInProgress: boolean,
  pending: Pending | null,
  member: Member,
): Promise<FreeTurn> {
  const { admin } = deps;
  const who = maskPhone(message.phone);
  const hash = phoneHash(message.phone);

  return freeEntry({ message, audio: Boolean(audio), guidedInProgress }, pending, member, {
    now: () => new Date(),
    newId: () => crypto.randomUUID(),
    voiceEnabled: voiceInputEnabled(),
    takeQuota: async () => {
      const { data, error } = await admin.rpc('whatsapp_take_voice_quota', { p_phone_hash: await hash });
      if (error) throw error;
      return data === true;
    },
    download: () => downloadVoice(audio!.mediaId, deps.accessToken),
    transcribe: (bytes, mime) => transcriberFromEnv()(bytes, mime),
    facts: (draft) => factsOf(deps.asMember, member.userId, draft),
    savePending: async (p) => {
      const { error } = await admin.from('whatsapp_pending_entries').upsert(
        {
          phone_hash: await hash,
          user_id: p.userId,
          organization_id: p.organizationId,
          farm_id: p.farmId,
          payload: p.payload,
          transcript: p.transcript,
          source: p.source,
          expires_at: p.expiresAt.toISOString(),
        },
        { onConflict: 'phone_hash' },
      );
      if (error) throw error;
    },
    deletePending: async () => {
      const { error } = await admin.from('whatsapp_pending_entries').delete().eq('phone_hash', await hash);
      if (error) throw error;
    },
    write: deps.write,
    log: (event, details) => console.log(`whatsapp-webhook : ${event}`, { de: who, ...details }),
  });
}

/** Ce que les contrôles demandent, lu au nom du membre, sous RLS. */
async function factsOf(asMember: AsMember, userId: string, draft: EntryDraft) {
  const category = draft.mortality?.category ?? 'layer';
  const [row] = await asMember(userId, (tx) =>
    tx`
      select
        (select c.total_eggs from public.egg_collections c
          where c.farm_id = ${draft.farmId} and c.collection_date = ${draft.date}::date
          limit 1) as existing,
        (select avg(c.total_eggs)::float8 from public.egg_collections c
          where c.farm_id = ${draft.farmId}
            and c.collection_date >= ${draft.date}::date - 7
            and c.collection_date < ${draft.date}::date) as average7,
        public.farm_population_at(${draft.farmId}, ${draft.date}::date, ${category}) as present`
  );
  return {
    existingEggs: row?.existing == null ? null : Number(row.existing),
    average7: row?.average7 == null ? null : Number(row.average7),
    present: draft.mortality && row?.present != null ? Number(row.present) : null,
  };
}
