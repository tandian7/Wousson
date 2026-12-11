// La saisie libre et vocale (ADR-056) : le routage, avec des ports simulés.
//
//   cd supabase/tests && npm run test:functions

import type { Action } from './conversation.ts';
import { FARM_CHOICE, freeEntry, type FreeInput, type FreeTurn, type Member, type Pending, type Ports } from './free-entry.ts';
import type { Inbound } from './meta.ts';
import { route } from './support.ts';
import { TranscriptionFailed } from './transcribe.ts';
import { voiceTexts } from './voice-texts.ts';

function egal<T>(obtenu: T, attendu: T, message: string): void {
  if (JSON.stringify(obtenu) !== JSON.stringify(attendu)) {
    throw new Error(`${message} : attendu ${JSON.stringify(attendu)}, obtenu ${JSON.stringify(obtenu)}`);
  }
}

function vrai(condition: boolean, message: string): void {
  if (!condition) throw new Error(message);
}

const NOW = new Date('2026-12-10T10:00:00Z');
const MEMBRE: Member = {
  userId: 'u1',
  organizationId: 'o1',
  locale: 'fr',
  gestures: ['collection', 'mortality'],
  farms: [{ id: 'f1', name: 'Ferme Kindia' }],
  today: '2026-12-10',
};
const DEUX_FERMES: Member = { ...MEMBRE, farms: [{ id: 'f1', name: 'Kindia' }, { id: 'f2', name: 'Mamou' }] };

/** Une base en mémoire : l'attente du numéro, et les lignes écrites par `operation_id`. */
function banc(options: { voice?: boolean; quota?: boolean; transcript?: string | Error } = {}) {
  const state = {
    pending: null as Pending | null,
    rows: new Map<string, Action>(),
    downloads: 0,
    transcriptions: 0,
    writes: 0,
    ids: 0,
    logs: [] as string[],
  };
  const ports: Ports = {
    now: () => NOW,
    newId: () => `op-${++state.ids}`,
    voiceEnabled: options.voice ?? true,
    takeQuota: () => Promise.resolve(options.quota ?? true),
    download: () => {
      state.downloads++;
      return Promise.resolve({ kind: 'ok', bytes: new Uint8Array([1, 2, 3]), mime: 'audio/ogg' });
    },
    transcribe: () => {
      state.transcriptions++;
      const t = options.transcript ?? '240 œufs 5 cassés';
      return t instanceof Error ? Promise.reject(t) : Promise.resolve(t);
    },
    facts: () => Promise.resolve({ existingEggs: null, average7: null, present: 500 }),
    savePending: (p) => {
      state.pending = p;
      return Promise.resolve();
    },
    deletePending: () => {
      state.pending = null;
      return Promise.resolve();
    },
    write: (actions) => {
      state.writes++;
      // `on conflict (organization_id, operation_id) do nothing`
      for (const a of actions) if (!state.rows.has(a.operationId)) state.rows.set(a.operationId, a);
      return Promise.resolve({ ok: true });
    },
    log: (event, details) => state.logs.push(`${event} ${JSON.stringify(details ?? {})}`),
  };
  return { state, ports };
}

const texte = (text: string, choice?: string): FreeInput => ({
  message: { wamid: 'w', phone: '+224600000000', text, ...(choice ? { choice } : {}) },
  audio: false,
  guidedInProgress: false,
});
const vocal: FreeInput = {
  message: { wamid: 'w', phone: '+224600000000', text: '', choice: '__unsupported' },
  audio: true,
  guidedInProgress: false,
};

function corps(turn: FreeTurn): string {
  if (!turn.handled) throw new Error('le message devait être pris par la saisie libre');
  const [r] = turn.replies;
  return r.body;
}

Deno.test("le vocal d'un numéro inconnu part au support, sans téléchargement", () => {
  const audio: Inbound = { wamid: 'w', phone: '+224600000000', text: '', choice: '__unsupported' };
  egal(route(audio, { linked: false, entryInProgress: false, supportUntil: null, now: NOW }), 'support', 'route');
});

Deno.test('vocal désactivé : une invitation à écrire, rien téléchargé', async () => {
  const { state, ports } = banc({ voice: false });
  const turn = await freeEntry(vocal, null, MEMBRE, ports);
  egal(corps(turn), voiceTexts.voiceOff, 'réponse');
  egal(state.downloads, 0, 'téléchargements');
});

Deno.test('quota dépassé : refusé, rien téléchargé ni transcrit', async () => {
  const { state, ports } = banc({ quota: false });
  egal(corps(await freeEntry(vocal, null, MEMBRE, ports)), voiceTexts.quotaReached, 'réponse');
  egal([state.downloads, state.transcriptions], [0, 0], 'appels');
});

Deno.test('transcription en échec : le message de l’ADR, rien en attente', async () => {
  const { state, ports } = banc({ transcript: new TranscriptionFailed('timeout') });
  egal(corps(await freeEntry(vocal, null, MEMBRE, ports)), voiceTexts.transcriptionFailed, 'réponse');
  egal(state.pending, null, 'attente');
  vrai(state.logs.every((l) => !l.includes('œufs')), 'la transcription ne passe pas au journal');
});

Deno.test('vocal trop long', async () => {
  const { ports } = banc();
  ports.download = () => Promise.resolve({ kind: 'tooLong' });
  egal(corps(await freeEntry(vocal, null, MEMBRE, ports)), voiceTexts.tooLong, 'réponse');
});

Deno.test('vocal compris : rien ne s’écrit sans OUI', async () => {
  const { state, ports } = banc();
  const turn = await freeEntry(vocal, null, MEMBRE, ports);
  vrai(corps(turn).includes('Répondez OUI'), 'la confirmation demande OUI');
  vrai(turn.handled && turn.replacesGuided, 'la saisie remplace la conversation guidée');
  egal(state.writes, 0, 'écritures');
  egal(state.pending?.source, 'voice', 'source');
  egal(state.pending?.expiresAt.getTime(), NOW.getTime() + 30 * 60 * 1000, 'expiration');
});

Deno.test('OUI écrit la collecte et la mortalité, une fois, même rejoué', async () => {
  const { state, ports } = banc({ transcript: 'hier 240 œufs, 5 cassés, 2 mortes' });
  await freeEntry(vocal, null, MEMBRE, ports);
  const attente = state.pending!;

  const turn = await freeEntry(texte('Oui'), attente, MEMBRE, ports);
  vrai(corps(turn).startsWith('Saisie enregistrée'), 'récapitulatif');
  egal(state.pending, null, 'attente supprimée');
  egal(state.rows.size, 2, 'collecte et mortalité');
  const collecte = [...state.rows.values()].find((a) => a.kind === 'collection');
  egal(collecte && { trays: collecte.trays, units: collecte.units }, { trays: 8, units: 0 }, 'collecte');

  // Le même OUI rejoué avec l'attente lue avant sa suppression.
  await freeEntry(texte('oui'), attente, MEMBRE, ports);
  egal(state.rows.size, 2, 'aucune ligne de plus');

  // Un OUI de plus, sans attente : rien ne s'écrit, le menu guidé reprend.
  const encore = await freeEntry(texte('oui'), null, MEMBRE, ports);
  egal(encore.handled, false, 'conversation guidée');
});

Deno.test('le jour cité est celui écrit', async () => {
  const { state, ports } = banc({ transcript: 'hier 240 œufs' });
  let jour = '';
  ports.write = (_actions, day) => {
    jour = day;
    return Promise.resolve({ ok: true });
  };
  await freeEntry(vocal, null, MEMBRE, ports);
  await freeEntry(texte('ok'), state.pending, MEMBRE, ports);
  egal(jour, '2026-12-09', 'date');
});

Deno.test('attente expirée : rien ne s’écrit', async () => {
  const { state, ports } = banc();
  await freeEntry(vocal, null, MEMBRE, ports);
  const expiree = { ...state.pending!, expiresAt: new Date(NOW.getTime() - 1) };
  egal(corps(await freeEntry(texte('OUI'), expiree, MEMBRE, ports)), voiceTexts.expired, 'réponse');
  egal(state.writes, 0, 'écritures');
  egal(state.pending, null, 'attente supprimée');
});

Deno.test('NON annule', async () => {
  const { state, ports } = banc();
  await freeEntry(texte('240 œufs'), null, MEMBRE, ports);
  vrai(state.pending !== null, 'en attente');
  vrai(corps(await freeEntry(texte('non'), state.pending, MEMBRE, ports)).includes('annulé'), 'réponse');
  egal([state.pending, state.writes], [null, 0], 'rien écrit');
});

Deno.test('texte libre reconnu : même confirmation qu’un vocal', async () => {
  const { state, ports } = banc();
  const body = corps(await freeEntry(texte('240 œufs 5 cassés'), null, MEMBRE, ports));
  vrai(body.startsWith('J’ai lu : « 240 œufs 5 cassés »'), body);
  egal(state.pending?.source, 'text', 'source');
});

Deno.test('texte sans quantité : la conversation guidée reprend', async () => {
  const { state, ports } = banc();
  egal((await freeEntry(texte('bonjour'), null, MEMBRE, ports)).handled, false, 'bonjour');
  egal((await freeEntry(texte('28'), null, MEMBRE, ports)).handled, false, '28');
  egal(state.pending, null, 'attente');
});

Deno.test('pendant une conversation guidée, le texte reste à la conversation', async () => {
  const { state, ports } = banc();
  const turn = await freeEntry({ ...texte('240 œufs'), guidedInProgress: true }, null, MEMBRE, ports);
  egal(turn.handled, false, 'conversation guidée');
  egal(state.pending, null, 'attente');
});

Deno.test('un compte en anglais garde la conversation guidée, vocal compris', async () => {
  const { state, ports } = banc();
  const en = { ...MEMBRE, locale: 'en' as const };
  egal((await freeEntry(vocal, null, en, ports)).handled, false, 'vocal');
  egal((await freeEntry(texte('240 œufs'), null, en, ports)).handled, false, 'texte');
  egal(state.downloads, 0, 'téléchargements');
});

Deno.test('sans le bloc Collecte : pas d’analyseur, pas de téléchargement', async () => {
  const { state, ports } = banc();
  const sans = { ...MEMBRE, gestures: [] };
  egal((await freeEntry(texte('240 œufs'), null, sans, ports)).handled, false, 'texte');
  vrai(corps(await freeEntry(vocal, null, sans, ports)).includes('Votre rôle'), 'vocal');
  egal(state.downloads, 0, 'téléchargements');
});

Deno.test('plusieurs fermes sans citation : la liste, puis la confirmation', async () => {
  const { state, ports } = banc();
  const turn = await freeEntry(texte('240 œufs'), null, DEUX_FERMES, ports);
  vrai(turn.handled && turn.replies[0].kind === 'list', 'liste des fermes');
  egal(state.pending?.farmId, null, 'ferme à choisir');

  egal(corps(await freeEntry(texte('oui'), state.pending, DEUX_FERMES, ports)).includes('Pour quelle ferme'), true, 'OUI redemande');
  egal(state.writes, 0, 'écritures');

  const choix = await freeEntry(texte('Mamou', `${FARM_CHOICE}f2`), state.pending, DEUX_FERMES, ports);
  vrai(corps(choix).includes('Je vais enregistrer pour Mamou'), corps(choix));
  egal(state.pending?.farmId, 'f2', 'ferme choisie');
});

Deno.test('une nouvelle saisie remplace l’attente', async () => {
  const { state, ports } = banc();
  await freeEntry(texte('240 œufs'), null, MEMBRE, ports);
  await freeEntry(texte('300 œufs'), state.pending, MEMBRE, ports);
  egal(state.pending?.payload.stage === 'confirm' && state.pending.payload.entry.collection?.trays, 10, '300 œufs');
});

Deno.test('attente vivante et texte quelconque : le rappel, pas le menu', async () => {
  const { state, ports } = banc();
  await freeEntry(texte('240 œufs'), null, MEMBRE, ports);
  egal(corps(await freeEntry(texte('bonjour'), state.pending, MEMBRE, ports)), voiceTexts.askConfirm('text'), 'rappel');
});

Deno.test('collecte existante : seule la mortalité reste à confirmer', async () => {
  const { state, ports } = banc();
  ports.facts = () => Promise.resolve({ existingEggs: 230, average7: null, present: 500 });
  await freeEntry(texte('240 œufs 2 morts'), null, MEMBRE, ports);
  await freeEntry(texte('oui'), state.pending, MEMBRE, ports);
  egal([...state.rows.values()].map((a) => a.kind), ['mortality'], 'mortalité seule');
});

Deno.test('cassés au-delà des œufs : pas de OUI demandé, rien en attente', async () => {
  const { state, ports } = banc();
  const body = corps(await freeEntry(texte('20 œufs 25 cassés'), null, MEMBRE, ports));
  vrai(body.includes('Rien ne peut être enregistré'), body);
  egal(state.pending, null, 'attente');
});

Deno.test('une date future est refusée', async () => {
  const { state, ports } = banc();
  egal(corps(await freeEntry(texte('demain 240 œufs'), null, MEMBRE, ports)), voiceTexts.futureDate, 'réponse');
  egal(state.pending, null, 'attente');
});

Deno.test('écriture refusée : l’attente reste, un nouvel OUI réessaie', async () => {
  const { state, ports } = banc();
  await freeEntry(texte('240 œufs'), null, MEMBRE, ports);
  ports.write = () => Promise.resolve({ ok: false, text: 'Rien n’a été enregistré : mois clos.' });
  egal(corps(await freeEntry(texte('oui'), state.pending, MEMBRE, ports)), 'Rien n’a été enregistré : mois clos.', 'réponse');
  vrai(state.pending !== null, 'attente gardée');
});

Deno.test('collecte déjà enregistrée au OUI : l’attente part, un nouvel OUI n’écrit rien', async () => {
  const { state, ports } = banc();
  await freeEntry(texte('240 œufs'), null, MEMBRE, ports);
  const deja = 'Rien n’a été enregistré : la collecte de ce jour est déjà enregistrée.';
  let essais = 0;
  ports.write = () => {
    essais++;
    return Promise.resolve({ ok: false, text: deja, alreadySaved: true });
  };
  const attente = state.pending;
  egal(corps(await freeEntry(texte('oui'), attente, MEMBRE, ports)), deja, 'réponse');
  egal(state.pending, null, 'attente supprimée');
  egal((await freeEntry(texte('oui'), state.pending, MEMBRE, ports)).handled, false, 'plus rien à confirmer');
  egal(essais, 1, 'une seule tentative');
});

Deno.test('l’attente d’un autre compte est ignorée et effacée', async () => {
  const { state, ports } = banc();
  await freeEntry(texte('240 œufs'), null, MEMBRE, ports);
  const autre = { ...MEMBRE, userId: 'u2' };
  egal((await freeEntry(texte('oui'), state.pending, autre, ports)).handled, false, 'pas de OUI pour un autre');
  egal([state.pending, state.writes], [null, 0], 'rien écrit');
});
