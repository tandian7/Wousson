// Le vocal reçu (ADR-056) : le repérer, le télécharger, le mesurer. Il
// reste en mémoire le temps de la transcription et n'est jamais écrit.

import { isTranscribable } from './transcribe.ts';

export const VOICE_MAX_SECONDS = 60;
export const VOICE_MAX_BYTES = 2 * 1024 * 1024;
export const VOICE_DAILY_LIMIT = 20;
/** Une saisie à confirmer attend 30 minutes. */
export const PENDING_TTL_MS = 30 * 60 * 1000;

const GRAPH = 'https://graph.facebook.com/v23.0';

/** `VOICE_INPUT_ENABLED=true` et une clé de transcription : sinon, rien. */
export function voiceInputEnabled(env: (name: string) => string | undefined = (k) => Deno.env.get(k)): boolean {
  return env('VOICE_INPUT_ENABLED') === 'true' && Boolean(env('STT_API_KEY'));
}

/** SHA-256 du numéro, en hexadécimal : la clé des saisies en attente. */
export async function phoneHash(phone: string): Promise<string> {
  const digest = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(phone));
  return [...new Uint8Array(digest)].map((b) => b.toString(16).padStart(2, '0')).join('');
}

export type AudioMessage = { wamid: string; phone: string; mediaId: string; mime: string };

/** Les messages audio d'un webhook ; `parseInbound` les rend `__unsupported`. */
export function audioMessages(payload: unknown): AudioMessage[] {
  const out: AudioMessage[] = [];
  for (const entry of (payload as { entry?: unknown[] })?.entry ?? []) {
    for (const change of (entry as { changes?: unknown[] })?.changes ?? []) {
      for (const raw of (change as { value?: { messages?: unknown[] } })?.value?.messages ?? []) {
        // deno-lint-ignore no-explicit-any
        const m = raw as Record<string, any>;
        if (m?.type !== 'audio' || typeof m.id !== 'string' || typeof m.from !== 'string') continue;
        if (typeof m.audio?.id !== 'string') continue;
        out.push({
          wamid: m.id,
          phone: `+${m.from.replace(/\D/g, '')}`,
          mediaId: m.audio.id,
          mime: String(m.audio.mime_type ?? 'audio/ogg'),
        });
      }
    }
  }
  return out;
}

export type Download =
  | { kind: 'ok'; bytes: Uint8Array; mime: string }
  | { kind: 'tooLong' }
  | { kind: 'unsupported' };

export const VOICE_DOWNLOAD_TIMEOUT_MS = 10_000;

const META_HOSTS = ['lookaside.fbsbx.com', 'graph.facebook.com'];
const META_SUFFIXES = ['.fbcdn.net', '.fbsbx.com', '.whatsapp.net'];

/** Le jeton Meta ne part qu'en HTTPS, vers un hôte Meta. */
export function isMetaMediaUrl(raw: string): boolean {
  let url: URL;
  try {
    url = new URL(raw);
  } catch {
    return false;
  }
  if (url.protocol !== 'https:') return false;
  const host = url.hostname.toLowerCase();
  return META_HOSTS.includes(host) || META_SUFFIXES.some((s) => host.endsWith(s));
}

type DownloadOptions = { timeoutMs?: number; signal?: AbortSignal };

/**
 * L'API Graph en deux temps : l'adresse du média, puis le fichier, avec le
 * même jeton. La taille se vérifie avant et pendant la lecture, la durée après.
 */
export async function downloadVoice(
  mediaId: string,
  token: string,
  doFetch: typeof fetch = fetch,
  options: DownloadOptions = {},
): Promise<Download> {
  const timeoutMs = options.timeoutMs ?? VOICE_DOWNLOAD_TIMEOUT_MS;
  const signal = () => {
    const timeout = AbortSignal.timeout(timeoutMs);
    return options.signal ? AbortSignal.any([timeout, options.signal]) : timeout;
  };
  const auth = { authorization: `Bearer ${token}` };
  const meta = await doFetch(`${GRAPH}/${encodeURIComponent(mediaId)}`, { headers: auth, signal: signal() });
  if (!meta.ok) {
    await meta.body?.cancel();
    throw new Error(`média Meta illisible : ${meta.status}`);
  }
  const info = (await meta.json()) as { url?: string; mime_type?: string; file_size?: number };
  const mime = String(info.mime_type ?? 'audio/ogg');
  if (!info.url || !isTranscribable(mime) || !isMetaMediaUrl(info.url)) return { kind: 'unsupported' };
  if (Number(info.file_size ?? 0) > VOICE_MAX_BYTES) return { kind: 'tooLong' };

  // Une redirection emmènerait le jeton ailleurs : elle est un échec.
  const file = await doFetch(info.url, { headers: auth, redirect: 'manual', signal: signal() });
  if (!file.ok) {
    await file.body?.cancel();
    const redirected = file.type === 'opaqueredirect' || (file.status >= 300 && file.status < 400);
    throw new Error(redirected ? 'média Meta redirigé : refusé' : `média Meta non téléchargé : ${file.status}`);
  }
  if (Number(file.headers.get('content-length') ?? 0) > VOICE_MAX_BYTES) {
    await file.body?.cancel();
    return { kind: 'tooLong' };
  }
  const bytes = await readAtMost(file.body, VOICE_MAX_BYTES);
  if (!bytes) return { kind: 'tooLong' };
  const seconds = oggOpusSeconds(bytes);
  if (seconds !== null && seconds > VOICE_MAX_SECONDS) return { kind: 'tooLong' };
  return { kind: 'ok', bytes, mime };
}

/** Le corps, ou `null` dès qu'il dépasse `max` octets : le flux est alors annulé. */
async function readAtMost(body: ReadableStream<Uint8Array> | null, max: number): Promise<Uint8Array | null> {
  if (!body) return new Uint8Array(0);
  const reader = body.getReader();
  const chunks: Uint8Array[] = [];
  let total = 0;
  for (;;) {
    const { done, value } = await reader.read();
    if (done) break;
    total += value.byteLength;
    if (total > max) {
      await reader.cancel();
      return null;
    }
    chunks.push(value);
  }
  const out = new Uint8Array(total);
  let offset = 0;
  for (const c of chunks) {
    out.set(c, offset);
    offset += c.byteLength;
  }
  return out;
}

/**
 * La durée d'un Ogg Opus, sans le décoder : la position de la dernière page,
 * moins le pré-roulement de l'en-tête, à 48 kHz. `null` si ce n'en est pas un.
 */
export function oggOpusSeconds(bytes: Uint8Array): number | null {
  const isOggAt = (i: number) =>
    bytes[i] === 0x4f && bytes[i + 1] === 0x67 && bytes[i + 2] === 0x67 && bytes[i + 3] === 0x53;
  if (bytes.length < 28 || !isOggAt(0)) return null;
  const view = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);

  // Première page : « OpusHead », puis version, canaux, pré-roulement.
  const segments = bytes[26];
  const head = 27 + segments;
  const magic = new TextDecoder().decode(bytes.subarray(head, head + 8));
  if (magic !== 'OpusHead' || bytes.length < head + 12) return null;
  const preSkip = view.getUint16(head + 10, true);

  for (let i = bytes.length - 27; i >= 0; i--) {
    if (!isOggAt(i)) continue;
    const low = view.getUint32(i + 6, true);
    const high = view.getUint32(i + 10, true);
    if (high === 0xffffffff) continue;
    const granule = high * 2 ** 32 + low;
    return Math.max(0, granule - preSkip) / 48_000;
  }
  return null;
}
