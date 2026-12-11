// L'analyseur de saisie libre et vocale (ADR-056), sans réseau ni base.
//
//   cd supabase/tests && npm run test:functions

import {
  answerOf,
  isEntry,
  normalizeSpeech,
  notUnderstood,
  numberize,
  parsePonte,
  review,
  savedText,
  shortTranscript,
  toDraft,
  type EntryDraft,
  type Parsed,
} from './parse-ponte.ts';

function egal<T>(obtenu: T, attendu: T, message: string): void {
  if (JSON.stringify(obtenu) !== JSON.stringify(attendu)) {
    throw new Error(`${message} : attendu ${JSON.stringify(attendu)}, obtenu ${JSON.stringify(obtenu)}`);
  }
}

function vrai(condition: boolean, message: string): void {
  if (!condition) throw new Error(message);
}

const TODAY = '2026-12-10';
const UNE = [{ id: 'f1', name: 'Ferme Kindia' }];
const DEUX = [{ id: 'f1', name: 'Kindia' }, { id: 'f2', name: 'Mamou Nord' }];

const lire = (text: string, farms = UNE) => parsePonte(text, { today: TODAY, farms });

/** Les seuls champs chiffrés, pour comparer d'un coup. */
function chiffres(p: Parsed) {
  return { eggs: p.eggs, broken: p.broken, trays: p.trays, deaths: p.deaths };
}

function brouillon(text: string, farms = UNE): EntryDraft {
  const r = toDraft(lire(text, farms), { today: TODAY, farms });
  if (r.kind !== 'draft') throw new Error(`brouillon attendu pour « ${text} », obtenu ${r.kind}`);
  return r.draft;
}

// ---------------------------------------------------------------------
// Nombres en lettres
// ---------------------------------------------------------------------

Deno.test('nombres : les formes françaises courantes', () => {
  const cas: [string, number][] = [
    ['deux cent quarante', 240],
    ['quatre vingt', 80],
    ['quatre vingts', 80],
    ['quatre vingt dix', 90],
    ['quatre vingt dix neuf', 99],
    ['soixante dix', 70],
    ['soixante et onze', 71],
    ['vingt et un', 21],
    ['mille deux cents', 1200],
    ['cent quatre vingt dix', 190],
    ['dix sept', 17],
    ['une', 1],
    ['un', 1],
    ['une douzaine', 12],
    ['deux douzaines', 24],
    ['trois mille cinq cent quatre vingt deux', 3582],
  ];
  for (const [mots, attendu] of cas) {
    egal(numberize(mots.split(' ')), [attendu], mots);
  }
});

Deno.test('nombres : les tirets et les chiffres groupés', () => {
  egal(numberize(normalizeSpeech('quatre-vingt-dix-neuf').split(' ')), [99], 'quatre-vingt-dix-neuf');
  egal(numberize(normalizeSpeech('1 200 œufs').split(' ')), [1200, 'oeufs'], '1 200');
  egal(numberize(normalizeSpeech('1.200 œufs').split(' ')), [1200, 'oeufs'], '1.200');
  egal(numberize(['cinq', 'six']), [5, 6], 'deux nombres qui se suivent restent deux');
});

// ---------------------------------------------------------------------
// Phrases réalistes
// ---------------------------------------------------------------------

Deno.test('phrase : « Bonjour aujourd’hui on a eu 240 œufs, 5 cassés, 30 alvéoles »', () => {
  const p = lire('Bonjour aujourd\'hui on a eu 240 œufs, 5 cassés, 30 alvéoles');
  egal(chiffres(p), { eggs: 240, broken: 5, trays: 30, deaths: undefined }, 'chiffres');
  egal(p.date, TODAY, 'aujourd’hui');
  egal(p.fields, ['eggs', 'broken', 'trays', 'date'], 'champs reconnus');
  const d = brouillon('Bonjour aujourd\'hui on a eu 240 œufs, 5 cassés, 30 alvéoles');
  egal(d.collection, { trays: 30, units: 240, broken: 5 }, 'alvéoles et œufs à l’unité gardés tous les deux');
});

Deno.test('phrase : « deux cent quarante oeufs et six casses »', () => {
  egal(chiffres(lire('deux cent quarante oeufs et six casses')), { eggs: 240, broken: 6, trays: undefined, deaths: undefined }, 'chiffres');
  egal(brouillon('deux cent quarante oeufs et six casses').collection, { trays: 8, units: 0, broken: 6 }, '240 œufs font 8 alvéoles');
});

Deno.test('phrase : « hier 8 alveoles 2 morts »', () => {
  const p = lire('hier 8 alveoles 2 morts');
  egal(chiffres(p), { eggs: undefined, broken: undefined, trays: 8, deaths: 2 }, 'chiffres');
  egal(p.date, '2026-12-09', 'hier');
  egal(p.dateLabel, 'hier', 'libellé');
  egal(p.deathCategory, 'layer', 'pondeuses par défaut');
  const d = brouillon('hier 8 alveoles 2 morts');
  egal(d.mortality, { category: 'layer', quantity: 2 }, 'mortalité');
  egal(d.collection, { trays: 8, units: 0, broken: 0 }, 'collecte');
});

Deno.test('phrase : « ferme Kindia 310 oeufs » désigne la ferme', () => {
  const p = lire('ferme Kindia 310 oeufs', DEUX);
  egal(p.farmId, 'f1', 'ferme');
  egal(p.eggs, 310, 'œufs');
  egal(brouillon('ferme Kindia 310 oeufs', DEUX).collection, { trays: 10, units: 10, broken: 0 }, '310 = 10 alvéoles et 10');
});

Deno.test('phrase : « euh bonjour on a ramassé cent quatre-vingt-dix œufs »', () => {
  egal(lire('euh bonjour on a ramassé cent quatre-vingt-dix œufs').eggs, 190, 'œufs');
});

Deno.test('phrase : « quatre-vingt-dix-neuf œufs »', () => {
  egal(lire('quatre-vingt-dix-neuf œufs').eggs, 99, 'œufs');
});

Deno.test('phrase : « soixante et onze alvéoles »', () => {
  egal(lire('soixante et onze alvéoles').trays, 71, 'alvéoles');
});

Deno.test('phrase : « mille deux cents œufs »', () => {
  egal(lire('mille deux cents œufs').eggs, 1200, 'œufs');
});

Deno.test('phrase : « une douzaine d’oeufs cassés » compte des cassés', () => {
  const p = lire('une douzaine d\'oeufs cassés');
  egal(chiffres(p), { eggs: undefined, broken: 12, trays: undefined, deaths: undefined }, 'cassés');
});

Deno.test('phrase : le nombre après son mot-clé', () => {
  egal(chiffres(lire('cassés : 5')), { eggs: undefined, broken: 5, trays: undefined, deaths: undefined }, 'cassés : 5');
  egal(chiffres(lire('œufs 240 cassés 5')), { eggs: 240, broken: 5, trays: undefined, deaths: undefined }, 'œufs 240 cassés 5');
  egal(chiffres(lire('mortalité 3')), { eggs: undefined, broken: undefined, trays: undefined, deaths: 3 }, 'mortalité 3');
});

Deno.test('phrase : texte tapé sans ponctuation', () => {
  egal(chiffres(lire('240 oeufs 5 casses 30 alveoles')), { eggs: 240, broken: 5, trays: 30, deaths: undefined }, 'sans virgule');
  egal(chiffres(lire('28 plateaux et 15 oeufs')), { eggs: 15, broken: undefined, trays: 28, deaths: undefined }, 'plateaux');
});

Deno.test('phrase : la mortalité des poussins', () => {
  const p = lire('3 poussins morts');
  egal(p.deaths, 3, 'morts');
  egal(p.deathCategory, 'chick', 'poussins cités');
  egal(lire('2 poules mortes').deathCategory, 'layer', 'poules');
});

Deno.test('phrase : l’aliment est reconnu mais pas saisi', () => {
  const p = lire('2 sacs d\'aliment');
  egal(p.feed, { quantity: 2, unit: 'sac' }, 'sacs');
  egal(lire('50 kg d\'aliment').feed, { quantity: 50, unit: 'kg' }, 'kilos');
  const d = brouillon('240 oeufs et 2 sacs d\'aliment');
  vrai(d.feedMentioned, 'aliment signalé');
  const { body } = review(d, { source: 'voice', transcript: '240 oeufs et 2 sacs d’aliment' });
  vrai(body.includes('écrivez « bonjour »'), 'la confirmation renvoie au menu');
});

Deno.test('phrase : une correction dite après l’emporte', () => {
  egal(lire('240 œufs, non pardon, 250 œufs').eggs, 250, 'dernière valeur');
});

Deno.test('phrase : un nombre isolé ne veut rien dire', () => {
  const p = lire('28');
  egal(p.fields, [], 'aucun champ');
  vrai(!isEntry(p), 'pas une saisie : le menu guidé reprend');
});

Deno.test('phrase : sans chiffre, rien n’est reconnu', () => {
  for (const phrase of ['bonjour', 'bonjour, ça va ?', 'on a eu des œufs aujourd’hui', 'merci beaucoup']) {
    vrai(!isEntry(lire(phrase)), `« ${phrase} » n’est pas une saisie`);
    egal(toDraft(lire(phrase), { today: TODAY, farms: UNE }).kind, 'nothing', phrase);
  }
  const reponse = notUnderstood('on a eu des œufs aujourd’hui');
  vrai(reponse.startsWith('Je n’ai pas compris de chiffres dans votre message.'), 'message');
  vrai(reponse.includes('« on a eu des œufs aujourd’hui »'), 'la transcription est citée');
});

// ---------------------------------------------------------------------
// Dates
// ---------------------------------------------------------------------

Deno.test('date : « le 12 » passé est ce mois-ci, à venir le mois dernier', () => {
  egal(lire('le 5, 240 œufs').date, '2026-12-05', 'le 5');
  egal(lire('le 12 240 œufs').date, '2026-11-12', 'le 12 : le 12 décembre n’est pas encore là');
  egal(lire('le 12 240 œufs').eggs, 240, 'le nombre qui suit la date n’est pas fondu avec elle');
  egal(lire('le douze, 240 œufs').date, '2026-11-12', 'en lettres');
  egal(lire('avant-hier 200 œufs').date, '2026-12-08', 'avant-hier');
  egal(lire('le 3 décembre 200 œufs').date, '2026-12-03', 'avec le mois');
});

Deno.test('date : une date future est refusée (ADR-015)', () => {
  for (const phrase of ['demain 240 œufs', 'le 20 décembre 240 œufs', 'après-demain 3 morts']) {
    const p = lire(phrase);
    egal(p.dateRefused, 'future', phrase);
    egal(toDraft(p, { today: TODAY, farms: UNE }), { kind: 'dateRefused', reason: 'future' }, phrase);
  }
  egal(lire('le 31 240 œufs').dateRefused, 'invalid', 'le 31 novembre n’existe pas');
});

// ---------------------------------------------------------------------
// Fermes
// ---------------------------------------------------------------------

Deno.test('ferme : plusieurs fermes et aucune citée, on demande laquelle', () => {
  egal(toDraft(lire('240 œufs', DEUX), { today: TODAY, farms: DEUX }), { kind: 'chooseFarm', unknown: undefined }, 'liste');
  const choisie = toDraft(lire('240 œufs', DEUX), { today: TODAY, farms: DEUX, farmId: 'f2' });
  egal(choisie.kind === 'draft' && choisie.draft.farmName, 'Mamou Nord', 'la ferme choisie ensuite');
});

Deno.test('ferme : une ferme inconnue', () => {
  const p = lire('ferme Boké 240 œufs', DEUX);
  egal(p.farmUnknown, 'boke', 'nom cité');
  egal(p.eggs, 240, 'les œufs restent compris');
  egal(toDraft(p, { today: TODAY, farms: DEUX }), { kind: 'chooseFarm', unknown: 'boke' }, 'on demande');
  const seule = brouillon('ferme Boké 240 œufs');
  egal(seule.farmId, 'f1', 'une seule ferme : elle est prise');
  vrai(review(seule, { source: 'voice', transcript: 'x' }).body.includes('Je ne trouve pas la ferme « boke »'), 'et c’est dit');
});

Deno.test('ferme : citée par son nom, avec bâtiment, sans accent', () => {
  egal(lire('à la ferme de Mamou Nord, 120 oeufs', DEUX).farmId, 'f2', 'nom de deux mots');
  egal(lire('mamou nord 120 oeufs', DEUX).farmId, 'f2', 'sans le mot ferme');
  const courtes = [{ id: 'a', name: 'Bâtiment A' }, { id: 'b', name: 'Bâtiment B' }];
  egal(lire('bâtiment B, 90 œufs', courtes).farmId, 'b', 'nom court après bâtiment');
  egal(lire('a eu 90 œufs', courtes).farmId, undefined, 'un nom court seul ne désigne rien');
});

Deno.test('ferme : aucune ferme rattachée', () => {
  egal(toDraft(lire('240 œufs', []), { today: TODAY, farms: [] }).kind, 'noFarm', 'aucune ferme');
});

// ---------------------------------------------------------------------
// Confirmation et contrôles
// ---------------------------------------------------------------------

Deno.test('confirmation : le format attendu', () => {
  const d = brouillon('Bonjour aujourd\'hui on a eu 240 œufs, 5 cassés, 30 alvéoles');
  const { body, entry } = review(d, {
    source: 'voice',
    transcript: 'Bonjour aujourd’hui on a eu 240 œufs, 5 cassés, 30 alvéoles',
  });
  const attendu = [
    'J’ai entendu : « Bonjour aujourd’hui on a eu 240 œufs, 5 cassés, 30 alvéoles »',
    '',
    'Je vais enregistrer pour Ferme Kindia, le 10/12/2026 (aujourd’hui) :',
    '• Œufs : 240',
    '• Cassés : 5',
    '• Alvéoles : 30 (= 900 œufs)',
    '• Total : 1 140 œufs',
    '',
    'Attention : 240 œufs à l’unité en plus des alvéoles, soit 1 140 œufs en tout. Si 240 était le total, renvoyez la saisie sans les alvéoles.',
    '',
    'Répondez OUI pour enregistrer, NON pour annuler, ou renvoyez un vocal corrigé.',
  ].join('\n');
  egal(body, attendu, 'texte');
  egal(entry, {
    farmId: 'f1', farmName: 'Ferme Kindia', date: TODAY,
    collection: { trays: 30, units: 240, broken: 5 }, mortality: null,
  }, 'ce qui s’écrira');
  vrai(!/[—–·→]/.test(body), 'aucun tiret long ni symbole décoratif');
});

Deno.test('confirmation : œufs seuls convertis en alvéoles', () => {
  const { body } = review(brouillon('240 œufs'), { source: 'text', transcript: '240 œufs' });
  vrai(body.includes('• Œufs : 240 (8 alvéoles)'), body);
  vrai(body.startsWith('J’ai lu : « 240 œufs »'), 'texte tapé');
  vrai(body.endsWith('ou renvoyez la saisie corrigée.'), 'fin pour le texte');
  vrai(review(brouillon('250 œufs'), { source: 'text', transcript: '' }).body.includes('(8 alvéoles et 10 à l’unité)'), 'reste à l’unité');
});

Deno.test('contrôle : une collecte existe déjà, seule la mortalité reste', () => {
  const d = brouillon('240 œufs 2 morts');
  const r = review(d, { source: 'voice', transcript: '240 œufs 2 morts', existingEggs: 230 });
  vrai(r.body.includes('Une collecte existe déjà : 230 œufs ; elle ne sera pas remplacée, corrigez-la dans l’application.'), r.body);
  egal(r.entry?.collection, null, 'la collecte ne s’écrit pas');
  egal(r.entry?.mortality, { category: 'layer', quantity: 2 }, 'la mortalité reste à confirmer');
  const seule = review(brouillon('240 œufs'), { source: 'voice', transcript: '', existingEggs: 230 });
  egal(seule.entry, null, 'plus rien à enregistrer');
  vrai(!seule.body.includes('Répondez OUI'), 'on ne demande pas OUI pour rien');
});

Deno.test('contrôle : plus de cassés que d’œufs', () => {
  const r = review(brouillon('3 œufs 5 cassés'), { source: 'voice', transcript: '' });
  egal(r.problems.map((p) => p.kind), ['brokenOverEggs'], 'repéré');
  egal(r.entry, null, 'PostgreSQL le refuserait : rien ne s’écrit');
});

Deno.test('contrôle : plus du double de la moyenne des 7 jours', () => {
  const r = review(brouillon('900 œufs'), { source: 'voice', transcript: '', average7: 300 });
  egal(r.problems.map((p) => p.kind), ['aboveAverage'], 'repéré');
  vrai(r.entry?.collection !== null, 'simple avertissement');
  egal(review(brouillon('600 œufs'), { source: 'voice', transcript: '', average7: 300 }).problems, [], 'le double exactement passe');
});

Deno.test('contrôle : des cassés seuls ou trop de morts', () => {
  const cassés = review(brouillon('5 cassés'), { source: 'voice', transcript: '' });
  egal(cassés.problems.map((p) => p.kind), ['brokenOnly'], 'cassés seuls');
  egal(cassés.entry, null, 'rien à écrire');
  const morts = review(brouillon('12 morts'), { source: 'voice', transcript: '', present: 10 });
  egal(morts.problems.map((p) => p.kind), ['tooManyDeaths'], 'trop de morts');
  egal(morts.entry, null, 'rien à écrire');
});

Deno.test('enregistré : « Saisie enregistrée ✅ » et le récapitulatif', () => {
  const r = review(brouillon('hier 8 alveoles 2 morts'), { source: 'voice', transcript: '' });
  egal(
    savedText(r.entry!, 'hier'),
    'Saisie enregistrée ✅\nFerme Kindia, 09/12/2026 (hier)\n• Collecte : 8 alvéoles et 0 à l’unité, soit 240 œufs, dont 0 cassé\n• Mortalité : 2 pondeuses',
    'récapitulatif',
  );
});

Deno.test('transcription citée : une ligne, 120 caractères au plus', () => {
  const long = 'on a eu '.repeat(30);
  const court = shortTranscript(long);
  vrai(court.length === 120 && court.endsWith('…'), `longueur ${court.length}`);
  egal(shortTranscript('  240\n œufs  '), '240 œufs', 'espaces');
});

Deno.test('réponse : OUI et NON', () => {
  for (const oui of ['oui', 'OUI', 'Oui.', 'ok', 'OK !', 'd’accord', 'd\'accord', 'valider', 'yes']) egal(answerOf(oui), 'yes', oui);
  for (const non of ['non', 'Non', 'annuler', 'no']) egal(answerOf(non), 'no', non);
  for (const autre of ['240 œufs', 'oui 240', 'peut-être']) egal(answerOf(autre), null, autre);
});
