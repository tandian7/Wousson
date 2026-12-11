// La transcription (ADR-056), avec un fournisseur simulé.
//
//   cd supabase/tests && npm run test:functions

import { transcriberFromEnv, TranscriptionFailed } from './transcribe.ts';
import { audioMessages, downloadVoice, oggOpusSeconds, phoneHash, VOICE_MAX_BYTES, voiceInputEnabled } from './voice.ts';

const MEDIA_URL = 'https://lookaside.fbsbx.com/whatsapp_business/attachments/?mid=m1';

function vrai(condition: boolean, message: string): void {
  if (!condition) throw new Error(message);
}

const env = (values: Record<string, string>) => (name: string) => values[name];
const AUDIO = new Uint8Array([1, 2, 3]);

type Appel = { url: string; init?: RequestInit };

function simule(reponse: (appel: Appel) => Promise<Response> | Response) {
  const appels: Appel[] = [];
  const doFetch = ((url: string | URL | Request, init?: RequestInit) => {
    const appel = { url: String(url), init };
    appels.push(appel);
    return Promise.resolve(reponse(appel));
  }) as typeof fetch;
  return { appels, doFetch };
}

async function echec(promesse: Promise<unknown>): Promise<TranscriptionFailed> {
  try {
    await promesse;
  } catch (error) {
    if (error instanceof TranscriptionFailed) return error;
    throw error;
  }
  throw new Error('un échec était attendu');
}

Deno.test('transcription : succès chez OpenAI, en français, sans la clé dans le corps', async () => {
  const { appels, doFetch } = simule(() => Response.json({ text: ' 240 œufs, 5 cassés ' }));
  const transcrire = transcriberFromEnv({ env: env({ STT_API_KEY: 'cle-secrete' }), fetch: doFetch });
  vrai((await transcrire(AUDIO, 'audio/ogg; codecs=opus')) === '240 œufs, 5 cassés', 'texte rendu, sans espaces');
  vrai(appels.length === 1, 'un appel');
  vrai(appels[0].url === 'https://api.openai.com/v1/audio/transcriptions', appels[0].url);
  const corps = appels[0].init?.body as FormData;
  vrai(corps.get('model') === 'whisper-1', 'modèle');
  vrai(corps.get('language') === 'fr', 'langue');
  vrai((corps.get('file') as File).name === 'vocal.ogg', 'extension');
  vrai((appels[0].init?.headers as Record<string, string>).authorization === 'Bearer cle-secrete', 'jeton');
});

Deno.test('transcription : groq, même API, autre adresse et autre modèle', async () => {
  const { appels, doFetch } = simule(() => Response.json({ text: 'hier 8 alvéoles' }));
  const transcrire = transcriberFromEnv({ env: env({ STT_PROVIDER: 'groq', STT_API_KEY: 'k' }), fetch: doFetch });
  await transcrire(AUDIO, 'audio/ogg');
  vrai(appels[0].url === 'https://api.groq.com/openai/v1/audio/transcriptions', appels[0].url);
  vrai((appels[0].init?.body as FormData).get('model') === 'whisper-large-v3', 'modèle groq');
});

Deno.test('transcription : un statut 500 est un échec typé, sans le corps', async () => {
  const { doFetch } = simule(() => new Response('{"error":"audio: ..."}', { status: 500 }));
  const e = await echec(transcriberFromEnv({ env: env({ STT_API_KEY: 'k' }), fetch: doFetch })(AUDIO, 'audio/ogg'));
  vrai(e.reason === 'http' && e.status === 500, `${e.reason} ${e.status}`);
  vrai(!e.message.includes('audio:'), 'le corps du fournisseur ne remonte pas');
});

Deno.test('transcription : délai dépassé', async () => {
  const { doFetch } = simule(({ init }) =>
    new Promise<Response>((_, reject) => {
      init?.signal?.addEventListener('abort', () => reject(new DOMException('aborted', 'AbortError')));
    })
  );
  const e = await echec(transcriberFromEnv({ env: env({ STT_API_KEY: 'k' }), fetch: doFetch, timeoutMs: 20 })(AUDIO, 'audio/ogg'));
  vrai(e.reason === 'timeout', e.reason);
});

Deno.test('transcription : réseau coupé, texte vide, clé ou fournisseur absents', async () => {
  const coupe = simule(() => Promise.reject(new TypeError('network')));
  vrai((await echec(transcriberFromEnv({ env: env({ STT_API_KEY: 'k' }), fetch: coupe.doFetch })(AUDIO, 'audio/ogg'))).reason === 'network', 'réseau');
  const vide = simule(() => Response.json({ text: '  ' }));
  vrai((await echec(transcriberFromEnv({ env: env({ STT_API_KEY: 'k' }), fetch: vide.doFetch })(AUDIO, 'audio/ogg'))).reason === 'empty', 'vide');
  const rien = simule(() => Response.json({ text: 'x' }));
  vrai((await echec(transcriberFromEnv({ env: env({}), fetch: rien.doFetch })(AUDIO, 'audio/ogg'))).reason === 'config', 'sans clé');
  vrai((await echec(transcriberFromEnv({ env: env({ STT_PROVIDER: 'autre', STT_API_KEY: 'k' }), fetch: rien.doFetch })(AUDIO, 'audio/ogg'))).reason === 'config', 'fournisseur inconnu');
  vrai(rien.appels.length === 0, 'aucun appel sans configuration');
});

// ---------------------------------------------------------------------
// Le vocal reçu
// ---------------------------------------------------------------------

Deno.test('vocal : coupé sans VOICE_INPUT_ENABLED ou sans clé', () => {
  vrai(!voiceInputEnabled(env({})), 'rien');
  vrai(!voiceInputEnabled(env({ VOICE_INPUT_ENABLED: 'true' })), 'sans clé');
  vrai(!voiceInputEnabled(env({ VOICE_INPUT_ENABLED: 'false', STT_API_KEY: 'k' })), 'coupé');
  vrai(voiceInputEnabled(env({ VOICE_INPUT_ENABLED: 'true', STT_API_KEY: 'k' })), 'ouvert');
});

Deno.test('vocal : repéré dans le webhook, empreinte du numéro', async () => {
  const payload = {
    entry: [{ changes: [{ value: { messages: [
      { id: 'w1', from: '224622000000', type: 'audio', audio: { id: 'm1', mime_type: 'audio/ogg; codecs=opus', voice: true } },
      { id: 'w2', from: '224622000000', type: 'text', text: { body: 'x' } },
    ] } }] }],
  };
  const audio = audioMessages(payload);
  vrai(audio.length === 1 && audio[0].mediaId === 'm1' && audio[0].phone === '+224622000000', JSON.stringify(audio));
  const h = await phoneHash('+224622000000');
  vrai(/^[0-9a-f]{64}$/.test(h) && h === (await phoneHash('+224622000000')), 'empreinte stable');
});

/** Un Ogg Opus minimal : en-tête OpusHead, puis une page à la position donnée. */
function ogg(granule: number, preSkip = 312): Uint8Array {
  const page = (payload: Uint8Array, pos: number) => {
    const b = new Uint8Array(27 + 1 + payload.length);
    b.set([0x4f, 0x67, 0x67, 0x53]);
    const v = new DataView(b.buffer);
    v.setUint32(6, pos % 2 ** 32, true);
    v.setUint32(10, Math.floor(pos / 2 ** 32), true);
    b[26] = 1;
    b[27] = payload.length;
    b.set(payload, 28);
    return b;
  };
  const head = new Uint8Array(19);
  head.set(new TextEncoder().encode('OpusHead'));
  head[8] = 1;
  head[9] = 1;
  new DataView(head.buffer).setUint16(10, preSkip, true);
  const a = page(head, 0);
  const z = page(new Uint8Array(10), granule);
  const out = new Uint8Array(a.length + z.length);
  out.set(a);
  out.set(z, a.length);
  return out;
}

Deno.test('vocal : la durée se lit dans l’Ogg Opus', () => {
  const s = oggOpusSeconds(ogg(48_000 * 12 + 312));
  vrai(s === 12, `durée ${s}`);
  vrai(oggOpusSeconds(new Uint8Array(100)) === null, 'pas un Ogg');
});

Deno.test('vocal : téléchargé en deux temps, refusé trop long ou trop lourd', async () => {
  const fichier = (bytes: Uint8Array, taille = bytes.length) =>
    simule(({ url }) =>
      url.startsWith('https://graph.facebook.com/')
        ? Response.json({ url: MEDIA_URL, mime_type: 'audio/ogg', file_size: taille })
        : new Response(bytes)
    );

  const court = fichier(ogg(48_000 * 20));
  const ok = await downloadVoice('m1', 'jeton', court.doFetch);
  vrai(ok.kind === 'ok', ok.kind);
  vrai(court.appels.length === 2 && court.appels[0].url === 'https://graph.facebook.com/v23.0/m1', 'deux appels');
  vrai((court.appels[1].init?.headers as Record<string, string>).authorization === 'Bearer jeton', 'même jeton');

  vrai((await downloadVoice('m1', 'j', fichier(ogg(48_000 * 61)).doFetch)).kind === 'tooLong', 'plus d’une minute');
  const lourd = fichier(new Uint8Array(1), 3 * 1024 * 1024);
  vrai((await downloadVoice('m1', 'j', lourd.doFetch)).kind === 'tooLong', 'plus de 2 Mo');
  vrai(lourd.appels.length === 1, 'le fichier trop lourd n’est pas téléchargé');
});

/** Graph rend `url`, puis `fichier` répond au téléchargement. */
function media(url: string, fichier: (appel: Appel) => Response) {
  return simule((appel) =>
    appel.url.startsWith('https://graph.facebook.com/v23.0/')
      ? Response.json({ url, mime_type: 'audio/ogg', file_size: 1000 })
      : fichier(appel)
  );
}

Deno.test('vocal : le jeton ne part qu’en HTTPS vers un hôte Meta', async () => {
  for (const url of [
    'https://cdn.example/m1',
    'https://lookaside.fbsbx.com.example.org/m1',
    'https://evilfbcdn.net/m1',
    'http://lookaside.fbsbx.com/m1',
    'ftp://lookaside.fbsbx.com/m1',
    'pas une adresse',
  ]) {
    const s = media(url, () => new Response(ogg(48_000)));
    const r = await downloadVoice('m1', 'jeton', s.doFetch);
    vrai(r.kind === 'unsupported', `${url} : ${r.kind}`);
    vrai(s.appels.length === 1, `${url} : aucun appel au fichier`);
  }
  for (const url of [
    MEDIA_URL,
    'https://graph.facebook.com/m1',
    'https://scontent.xx.fbcdn.net/m1',
    'https://mmg.whatsapp.net/m1',
    'https://x.fbsbx.com/m1',
  ]) {
    const s = media(url, () => new Response(ogg(48_000)));
    vrai((await downloadVoice('m1', 'jeton', s.doFetch)).kind === 'ok', url);
  }
});

Deno.test('vocal : une redirection est refusée, et le fichier se demande sans la suivre', async () => {
  const s = media(MEDIA_URL, () => new Response(null, { status: 302, headers: { location: 'https://ailleurs.example/' } }));
  let erreur = '';
  try {
    await downloadVoice('m1', 'jeton', s.doFetch);
  } catch (e) {
    erreur = (e as Error).message;
  }
  vrai(erreur.includes('redirigé'), `erreur : ${erreur}`);
  vrai(s.appels.length === 2 && s.appels[1].init?.redirect === 'manual', 'redirect manual');
  vrai(s.appels.every((a) => a.init?.signal instanceof AbortSignal), 'délai sur les deux appels');
});

Deno.test('vocal : content-length au-delà de 2 Mo, refusé sans lire le corps', async () => {
  let tire = 0;
  const corps = new ReadableStream<Uint8Array>({
    pull(c) {
      tire++;
      c.enqueue(new Uint8Array(1024));
    },
  });
  const s = media(MEDIA_URL, () => new Response(corps, { headers: { 'content-length': String(VOICE_MAX_BYTES + 1) } }));
  vrai((await downloadVoice('m1', 'j', s.doFetch)).kind === 'tooLong', 'trop lourd');
  vrai(tire <= 1, `corps lu : ${tire}`);
});

Deno.test('vocal : un flux sans content-length est coupé dès 2 Mo', async () => {
  let envoye = 0;
  let annule = false;
  const morceau = 256 * 1024;
  const corps = new ReadableStream<Uint8Array>({
    pull(c) {
      envoye += morceau;
      c.enqueue(new Uint8Array(morceau));
    },
    cancel() {
      annule = true;
    },
  });
  const s = media(MEDIA_URL, () => new Response(corps));
  vrai((await downloadVoice('m1', 'j', s.doFetch)).kind === 'tooLong', 'trop lourd');
  vrai(annule, 'flux annulé');
  vrai(envoye <= VOICE_MAX_BYTES + 2 * morceau, `lu ${envoye} octets`);
});

Deno.test('vocal : délai dépassé, le téléchargement échoue', async () => {
  const s = media(MEDIA_URL, ({ init }) => {
    const corps = new ReadableStream<Uint8Array>({
      start(c) {
        init?.signal?.addEventListener('abort', () => c.error(new DOMException('délai', 'TimeoutError')));
      },
    });
    return new Response(corps);
  });
  let echoue = false;
  try {
    await downloadVoice('m1', 'j', s.doFetch, { timeoutMs: 20 });
  } catch {
    echoue = true;
  }
  vrai(echoue, 'délai');
});

Deno.test('transcription : la requête ne porte ni numéro ni nom, seulement le fichier, le modèle, la langue', async () => {
  const { appels, doFetch } = simule(() => Response.json({ text: 'x' }));
  await transcriberFromEnv({ env: env({ STT_API_KEY: 'k' }), fetch: doFetch })(AUDIO, 'audio/ogg');
  const init = appels[0].init!;
  const corps = init.body as FormData;
  egalListe([...corps.keys()].sort(), ['file', 'language', 'model', 'response_format']);
  vrai(corps.get('response_format') === 'json', 'format');
  vrai((corps.get('file') as File).name === 'vocal.ogg', 'nom de fichier fixe');
  egalListe(Object.keys(init.headers as Record<string, string>), ['authorization']);
  vrai(!appels[0].url.includes('?'), 'aucun paramètre dans l’adresse');
  const champs = [...corps.entries()].map(([k, v]) => [k, typeof v === 'string' ? v : (v as File).name]);
  const tout = JSON.stringify([appels[0].url, init.headers, champs]);
  vrai(!/224|\+\d{6,}|Ferme|Kindia/.test(tout), tout);
});

function egalListe(obtenu: string[], attendu: string[]): void {
  vrai(JSON.stringify(obtenu) === JSON.stringify(attendu), `${JSON.stringify(obtenu)} au lieu de ${JSON.stringify(attendu)}`);
}
