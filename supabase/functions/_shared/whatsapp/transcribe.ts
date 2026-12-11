// La transcription d'un vocal (ADR-056), derrière une interface.
//
// Le seul fichier qui nomme un fournisseur de transcription. Il ne journalise
// ni l'audio, ni le texte, ni la clé : l'erreur ne porte qu'une raison et un
// statut HTTP.

export type Transcriber = (audio: Uint8Array, mime: string) => Promise<string>;

export type TranscriptionReason = 'config' | 'timeout' | 'http' | 'network' | 'empty';

export class TranscriptionFailed extends Error {
  constructor(readonly reason: TranscriptionReason, readonly status?: number) {
    super(`transcription impossible : ${reason}${status ? ` (${status})` : ''}`);
    this.name = 'TranscriptionFailed';
  }
}

type Provider = { baseUrl: string; model: string };

/** Même API (`/audio/transcriptions`), autre adresse et autre modèle. */
export const PROVIDERS: Record<string, Provider> = {
  openai: { baseUrl: 'https://api.openai.com/v1', model: 'whisper-1' },
  groq: { baseUrl: 'https://api.groq.com/openai/v1', model: 'whisper-large-v3' },
};

export const TRANSCRIPTION_TIMEOUT_MS = 20_000;

/** Whisper reconnaît le format au nom du fichier. */
const EXTENSIONS: Record<string, string> = {
  'audio/ogg': 'ogg',
  'audio/opus': 'ogg',
  'audio/mpeg': 'mp3',
  'audio/mp4': 'm4a',
  'audio/m4a': 'm4a',
  'audio/wav': 'wav',
  'audio/webm': 'webm',
};

/** `audio/ogg; codecs=opus` devient `audio/ogg`. */
export function baseMime(mime: string): string {
  return mime.split(';')[0].trim().toLowerCase();
}

export function isTranscribable(mime: string): boolean {
  return baseMime(mime) in EXTENSIONS;
}

type Options = {
  env?: (name: string) => string | undefined;
  fetch?: typeof fetch;
  timeoutMs?: number;
};

/** `STT_PROVIDER` (openai par défaut, groq) et `STT_API_KEY`. */
export function transcriberFromEnv(options: Options = {}): Transcriber {
  const env = options.env ?? ((name: string) => Deno.env.get(name));
  const doFetch = options.fetch ?? fetch;
  const timeoutMs = options.timeoutMs ?? TRANSCRIPTION_TIMEOUT_MS;
  const provider = PROVIDERS[(env('STT_PROVIDER') || 'openai').toLowerCase()];
  const key = env('STT_API_KEY');

  return async (audio, mime) => {
    if (!provider || !key) throw new TranscriptionFailed('config');
    const type = baseMime(mime);
    const form = new FormData();
    form.append('file', new Blob([audio], { type }), `vocal.${EXTENSIONS[type] ?? 'ogg'}`);
    form.append('model', provider.model);
    form.append('language', 'fr');
    form.append('response_format', 'json');

    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), timeoutMs);
    let text: string;
    try {
      const response = await doFetch(`${provider.baseUrl}/audio/transcriptions`, {
        method: 'POST',
        headers: { authorization: `Bearer ${key}` },
        body: form,
        signal: controller.signal,
      });
      if (!response.ok) {
        // Le corps d'erreur peut citer la requête : on ne le lit pas.
        await response.body?.cancel();
        throw new TranscriptionFailed('http', response.status);
      }
      text = String(((await response.json()) as { text?: unknown }).text ?? '').trim();
    } catch (error) {
      if (error instanceof TranscriptionFailed) throw error;
      throw new TranscriptionFailed(controller.signal.aborted ? 'timeout' : 'network');
    } finally {
      clearTimeout(timer);
    }
    if (!text) throw new TranscriptionFailed('empty');
    return text;
  };
}
