// Ce que veut dire une saisie libre (ADR-056) : un vocal transcrit, ou un
// texte tapé sans passer par le menu. Sans réseau ni base.
//
// Un seul analyseur pour la voix et le texte : à règles, prévisible, et
// toujours suivi d'une confirmation. Il ne devine pas : un nombre qui ne
// touche aucun mot-clé est ignoré.

import type { Category } from './conversation.ts';
import { voiceTexts as t } from './voice-texts.ts';

export { n } from './voice-texts.ts';

export const EGGS_PER_TRAY = 30;
const MAX = 100_000;
const TRANSCRIPT_MAX = 120;

export type FarmRef = { id: string; name: string };
export type Field = 'eggs' | 'broken' | 'trays' | 'deaths' | 'feed' | 'farm' | 'date';
export type FeedUnit = 'sac' | 'kg';
export type Source = 'voice' | 'text';

export type Parsed = {
  eggs?: number;
  broken?: number;
  trays?: number;
  deaths?: number;
  deathCategory?: Category;
  feed?: { quantity: number; unit: FeedUnit | null };
  farmId?: string;
  farmName?: string;
  /** Ferme citée que rien ne désigne. */
  farmUnknown?: string;
  /** `YYYY-MM-DD`, seulement si une date est citée et valable. */
  date?: string;
  dateLabel?: 'aujourd’hui' | 'hier' | 'avant-hier';
  dateRefused?: 'future' | 'invalid';
  fields: Field[];
};

export type ParseOptions = { today: string; farms: FarmRef[] };

// ---------------------------------------------------------------------
// Mots
// ---------------------------------------------------------------------

/** Minuscules, sans accents, « œ » en « oe » ; `|` marque une fin de proposition. */
export function normalizeSpeech(text: string): string {
  return text
    .replace(/[œŒ]/g, 'oe')
    .replace(/[æÆ]/g, 'ae')
    .normalize('NFD')
    .replace(/\p{M}/gu, '')
    .toLowerCase()
    .replace(/(\d)\.(\d{3})(?!\d)/g, '$1$2')
    .replace(/(\d),(\d)/g, '$1§$2')
    .replace(/[,;.!?\n\r]+/g, ' | ')
    .replace(/§/g, '.')
    .replace(/[^a-z0-9.| ]+/g, ' ')
    .replace(/\s+/g, ' ')
    .trim();
}

const UNITS: Record<string, number> = {
  un: 1, une: 1, deux: 2, trois: 3, quatre: 4, cinq: 5, six: 6, sept: 7, huit: 8, neuf: 9,
  dix: 10, onze: 11, douze: 12, treize: 13, quatorze: 14, quinze: 15, seize: 16,
};
const TENS: Record<string, number> = {
  vingt: 20, vingts: 20, trente: 30, quarante: 40, cinquante: 50, soixante: 60,
  septante: 70, huitante: 80, octante: 80, nonante: 90,
};

export type Token = string | number;

/**
 * Les nombres en lettres deviennent des nombres : « deux cent quarante »,
 * « quatre vingt dix neuf », « soixante et onze », « mille deux cents »,
 * « une douzaine ». Les chiffres aussi, « 1 200 » compris.
 */
export function numberize(words: string[]): Token[] {
  const out: Token[] = [];
  let active = false;
  let total = 0;
  let cur = 0;
  const flush = () => {
    if (active) out.push(total + cur);
    active = false;
    total = 0;
    cur = 0;
  };

  for (let i = 0; i < words.length; i++) {
    const w = words[i];
    if (/^\d+(\.\d+)?$/.test(w)) {
      flush();
      let n = Number(w);
      // « 1 200 » : un groupe de trois chiffres prolonge le précédent, sauf
      // après « le », où « le 12 240 œufs » est une date suivie d'un nombre.
      while (/^\d{1,3}$/.test(w) && /^\d{3}$/.test(words[i + 1] ?? '') && words[i - 1] !== 'le') {
        n = n * 1000 + Number(words[++i]);
      }
      out.push(n);
      continue;
    }
    if (w === 'zero') {
      flush();
      out.push(0);
      continue;
    }
    if (w in UNITS) {
      const v = UNITS[w];
      if (!(active && cur % 10 === 0 && (cur % 100) + v < 100)) flush();
      active = true;
      cur += v;
      continue;
    }
    if (w in TENS) {
      const v = TENS[w];
      if (active && v === 20 && cur % 100 === 4) {
        cur += 76;
        continue;
      }
      if (!(active && cur % 100 === 0)) flush();
      active = true;
      cur += v;
      continue;
    }
    if (w === 'cent' || w === 'cents') {
      if (active && cur >= 100) flush();
      cur = (cur === 0 ? 1 : cur) * 100;
      active = true;
      continue;
    }
    if (w === 'mille') {
      total = (total + cur || 1) * 1000;
      cur = 0;
      active = true;
      continue;
    }
    if (w === 'douzaine' || w === 'douzaines') {
      cur = (cur === 0 ? 1 : cur) * 12;
      active = true;
      flush();
      continue;
    }
    if (w === 'et' && active && ['un', 'une', 'onze'].includes(words[i + 1])) continue;
    flush();
    out.push(w);
  }
  flush();
  return out;
}

type Keyword = { field: 'eggs' | 'broken' | 'trays' | 'deaths' | 'feed'; unit?: FeedUnit };

const KEYWORDS: Record<string, Keyword> = {
  oeuf: { field: 'eggs' },
  ponte: { field: 'eggs' },
  casse: { field: 'broken' },
  cassee: { field: 'broken' },
  fele: { field: 'broken' },
  felee: { field: 'broken' },
  fendu: { field: 'broken' },
  fendue: { field: 'broken' },
  alveole: { field: 'trays' },
  plateau: { field: 'trays' },
  plaque: { field: 'trays' },
  plaquette: { field: 'trays' },
  mort: { field: 'deaths' },
  morte: { field: 'deaths' },
  mortalite: { field: 'deaths' },
  deces: { field: 'deaths' },
  creve: { field: 'deaths' },
  crevee: { field: 'deaths' },
  aliment: { field: 'feed' },
  sac: { field: 'feed', unit: 'sac' },
  kg: { field: 'feed', unit: 'kg' },
  kilo: { field: 'feed', unit: 'kg' },
  kilogramme: { field: 'feed', unit: 'kg' },
};

function keyword(token: Token): Keyword | null {
  if (typeof token !== 'string') return null;
  return KEYWORDS[token] ?? (token.length > 3 ? KEYWORDS[token.replace(/[sx]$/, '')] : undefined) ?? null;
}

const CATEGORY: Record<string, Category> = {
  poussin: 'chick', poussins: 'chick',
  pondeuse: 'layer', pondeuses: 'layer', poule: 'layer', poules: 'layer',
};

const FARM_WORDS = new Set(['ferme', 'fermes', 'batiment', 'batiments', 'poulailler']);
const LINKS = new Set(['de', 'du', 'la', 'l', 'd', 'des', 'le']);

/** Ce qui peut séparer un nombre de son mot-clé sans rien changer au sens. */
const FILLERS = new Set([
  ...LINKS, ...FARM_WORDS, ...Object.keys(CATEGORY),
  'les', 'en', 'au', 'aux', 'a', 'ai', 'avons', 'avez', 'ont', 'on', 'nous', 'j', 'il', 'y', 'eu', 'ca',
  'est', 'sont', 'etait', 'fait', 'font', 'dont', 'environ', 'seulement', 'total',
  'plein', 'pleins', 'pleine', 'pleines', 'bon', 'bons', 'bonne', 'bonnes', 'entier', 'entiers',
  'pondu', 'pondus', 'ramasse', 'ramasses', 'ramassee', 'ramassees', 'collecte', 'collectes',
  'recolte', 'recoltes', 'poulet', 'poulets',
  'bonjour', 'bonsoir', 'salut', 'euh', 'heu', 'hum', 'ben', 'bah', 'alors', 'donc', 'voila', 'ce', 'matin', 'soir',
]);

/** Ce qui sépare deux propositions : la ponctuation, « et », « puis », « plus ». */
const BOUNDARIES = new Set(['|', 'et', 'puis', 'plus']);

const MONTHS = [
  'janvier', 'fevrier', 'mars', 'avril', 'mai', 'juin',
  'juillet', 'aout', 'septembre', 'octobre', 'novembre', 'decembre',
];

// ---------------------------------------------------------------------
// Dates (ADR-015 : jamais dans le futur)
// ---------------------------------------------------------------------

function iso(d: Date): string {
  return d.toISOString().slice(0, 10);
}

function shift(day: string, days: number): string {
  const d = new Date(`${day}T00:00:00Z`);
  d.setUTCDate(d.getUTCDate() + days);
  return iso(d);
}

function dayOf(year: number, month: number, day: number): string | null {
  const d = new Date(Date.UTC(year, month - 1, day));
  return d.getUTCMonth() === month - 1 && d.getUTCDate() === day ? iso(d) : null;
}

type DateHit = Pick<Parsed, 'date' | 'dateLabel' | 'dateRefused'>;

/** Retire les dates des jetons ; rend la dernière citée. */
function takeDate(tokens: Token[], today: string): DateHit | null {
  let hit: DateHit | null = null;
  const [y, m, d] = today.split('-').map(Number);
  for (let i = 0; i < tokens.length; i++) {
    const w = tokens[i];
    const next = tokens[i + 1];
    const drop = (n: number) => tokens.splice(i, n, '|');
    if ((w === 'aujourd' && next === 'hui') || w === 'aujourdhui') {
      drop(w === 'aujourd' ? 2 : 1);
      hit = { date: today, dateLabel: 'aujourd’hui' };
    } else if (w === 'avant' && next === 'hier') {
      drop(2);
      hit = { date: shift(today, -2), dateLabel: 'avant-hier' };
    } else if (w === 'hier') {
      drop(1);
      hit = { date: shift(today, -1), dateLabel: 'hier' };
    } else if (w === 'demain' || (w === 'apres' && next === 'demain')) {
      drop(w === 'demain' ? 1 : 2);
      hit = { dateRefused: 'future' };
    } else if (
      (w === 'le' || w === 'du') && typeof next === 'number' && Number.isInteger(next) &&
      next >= 1 && next <= 31 && !keyword(tokens[i + 2] ?? '')
    ) {
      const monthAt = typeof tokens[i + 2] === 'string' ? MONTHS.indexOf(tokens[i + 2] as string) : -1;
      if (monthAt >= 0) {
        const year = tokens[i + 3];
        const withYear = typeof year === 'number' && year >= 2000 && year <= 2100;
        drop(withYear ? 4 : 3);
        const date = dayOf(withYear ? year : y, monthAt + 1, next);
        hit = !date ? { dateRefused: 'invalid' } : date > today ? { dateRefused: 'future' } : { date };
      } else {
        drop(2);
        // « le 12 » : ce mois-ci, ou le mois dernier si le 12 n'est pas encore arrivé.
        const date = next <= d ? dayOf(y, m, next) : dayOf(m === 1 ? y - 1 : y, m === 1 ? 12 : m - 1, next);
        hit = date ? { date } : { dateRefused: 'invalid' };
      }
    }
  }
  return hit;
}

// ---------------------------------------------------------------------
// Ferme
// ---------------------------------------------------------------------

function wordsOf(text: string): Token[] {
  return numberize(normalizeSpeech(text).split(' ').filter(Boolean));
}

type FarmHit = { farm?: FarmRef; unknown?: string };

function takeFarm(tokens: Token[], farms: FarmRef[]): FarmHit | null {
  const afterFarmWord = (at: number): boolean => {
    let k = at - 1;
    while (k >= 0 && LINKS.has(String(tokens[k]))) k--;
    return k >= 0 && FARM_WORDS.has(String(tokens[k]));
  };

  let best: { farm: FarmRef; start: number; length: number } | null = null;
  let tie = false;
  for (const farm of farms) {
    const full = wordsOf(farm.name).map(String);
    const core = full.filter((w) => !FARM_WORDS.has(w) && !LINKS.has(w));
    const name = core.length ? core : full;
    if (!name.length) continue;
    // Un nom court ou un numéro (« Ferme A », « Bâtiment 2 ») ne compte
    // qu'après « ferme » ou « bâtiment ».
    const strong = name.join('').length >= 3 && !/^\d+$/.test(name.join(''));
    for (let i = 0; i + name.length <= tokens.length; i++) {
      if (!name.every((w, k) => String(tokens[i + k]) === w)) continue;
      if (!strong && !afterFarmWord(i)) continue;
      if (!best || name.length > best.length) {
        best = { farm, start: i, length: name.length };
        tie = false;
      } else if (name.length === best.length && best.farm.id !== farm.id) {
        tie = true;
      }
    }
  }
  if (best && !tie) {
    let start = best.start;
    while (start > 0 && (LINKS.has(String(tokens[start - 1])) || FARM_WORDS.has(String(tokens[start - 1])))) start--;
    tokens.splice(start, best.start + best.length - start, '|');
    return { farm: best.farm };
  }

  // « ferme Mamou » sans ferme de ce nom : on le dira.
  for (let i = 0; i < tokens.length; i++) {
    if (!FARM_WORDS.has(String(tokens[i]))) continue;
    let k = i + 1;
    while (LINKS.has(String(tokens[k]))) k++;
    const name: string[] = [];
    while (
      name.length < 3 && k < tokens.length && typeof tokens[k] === 'string' &&
      !BOUNDARIES.has(tokens[k] as string) && !FILLERS.has(tokens[k] as string) && !keyword(tokens[k])
    ) {
      name.push(tokens[k++] as string);
    }
    if (name.length) {
      tokens.splice(i, k - i, '|');
      return { unknown: name.join(' ') };
    }
  }
  return null;
}

// ---------------------------------------------------------------------
// Nombres et mots-clés
// ---------------------------------------------------------------------

type Item = { num: number } | { kw: Keyword } | { other: true };

/**
 * Dans une proposition, un nombre se rattache au mot-clé qui le suit
 * (« 240 œufs ») ou qui le précède (« cassés 5 ») : on garde le sens de
 * lecture qui rattache le plus de nombres, celui qui suit à égalité.
 */
function pairsOf(items: Item[]): { kw: Keyword; value: number }[] {
  const read = (forward: boolean) => {
    const found: { kw: Keyword; value: number }[] = [];
    for (let j = 0; j + 1 < items.length; j++) {
      const [a, b] = forward ? [items[j], items[j + 1]] : [items[j + 1], items[j]];
      if ('num' in a && 'kw' in b) {
        found.push({ kw: b.kw, value: a.num });
        j++;
      }
    }
    return found;
  };
  const forward = read(true);
  const backward = read(false);
  return backward.length > forward.length ? backward : forward;
}

export function parsePonte(text: string, options: ParseOptions): Parsed {
  const tokens = wordsOf(text);
  const date = takeDate(tokens, options.today);
  const farm = takeFarm(tokens, options.farms);

  const result: Parsed = { fields: [] };
  const fields = new Set<Field>();

  let segment: Token[] = [];
  const close = () => {
    const items: Item[] = [];
    let category: Category | undefined;
    for (const w of segment) {
      if (typeof w === 'string' && CATEGORY[w]) category ??= CATEGORY[w];
      if (typeof w === 'number') items.push({ num: w });
      else if (keyword(w)) items.push({ kw: keyword(w)! });
      else if (!FILLERS.has(w)) items.push({ other: true });
    }
    // « œufs cassés » : un seul mot-clé, les cassés.
    for (let j = 0; j + 1 < items.length; j++) {
      const a = items[j];
      const b = items[j + 1];
      if ('kw' in a && 'kw' in b && a.kw.field === 'eggs' && b.kw.field === 'broken') items.splice(j, 1);
    }
    for (const { kw, value } of pairsOf(items)) {
      if (value < 0 || value > MAX) continue;
      if (kw.field === 'feed') {
        // Une correction dite après l'emporte : la dernière valeur reste.
        result.feed = { quantity: value, unit: kw.unit ?? result.feed?.unit ?? null };
        fields.add('feed');
        continue;
      }
      if (!Number.isInteger(value)) continue;
      result[kw.field] = value;
      fields.add(kw.field);
      if (kw.field === 'deaths') result.deathCategory = category ?? 'layer';
    }
    segment = [];
  };
  for (const w of tokens) {
    if (typeof w === 'string' && BOUNDARIES.has(w)) close();
    else segment.push(w);
  }
  close();

  if (date) {
    Object.assign(result, date);
    fields.add('date');
  }
  if (farm?.farm) {
    result.farmId = farm.farm.id;
    result.farmName = farm.farm.name;
    fields.add('farm');
  } else if (farm?.unknown) {
    result.farmUnknown = farm.unknown;
  }
  result.fields = (['eggs', 'broken', 'trays', 'deaths', 'feed', 'farm', 'date'] as Field[]).filter((f) => fields.has(f));
  return result;
}

/** Une saisie, et pas seulement « bonjour » ou « hier » : il faut une quantité. */
export function isEntry(parsed: Parsed): boolean {
  return parsed.fields.some((f) => f !== 'farm' && f !== 'date');
}

// ---------------------------------------------------------------------
// Brouillon
// ---------------------------------------------------------------------

export type EntryDraft = {
  farmId: string;
  farmName: string;
  date: string;
  dateLabel?: Parsed['dateLabel'];
  /** Ce qui a été dit, pour la confirmation. */
  heard: { eggs?: number; trays?: number; broken?: number };
  /** `null` : pas d'œufs cités (des cassés seuls ne font pas une collecte). */
  collection: { trays: number; units: number; broken: number } | null;
  mortality: { category: Category; quantity: number } | null;
  feedMentioned: boolean;
  /** Ferme citée inconnue, remplacée par la seule ferme du membre. */
  farmUnknown?: string;
};

export type DraftResult =
  | { kind: 'nothing' }
  | { kind: 'noFarm' }
  | { kind: 'dateRefused'; reason: 'future' | 'invalid' }
  | { kind: 'chooseFarm'; unknown?: string }
  | { kind: 'draft'; draft: EntryDraft };

/**
 * Le résultat de l'analyse devient une saisie à confirmer. `farmId` : la
 * ferme choisie dans la liste, quand le message n'en désignait aucune.
 */
export function toDraft(parsed: Parsed, options: ParseOptions & { farmId?: string }): DraftResult {
  if (!isEntry(parsed)) return { kind: 'nothing' };
  if (parsed.dateRefused) return { kind: 'dateRefused', reason: parsed.dateRefused };
  if (options.farms.length === 0) return { kind: 'noFarm' };

  const chosen = options.farms.find((f) => f.id === (options.farmId ?? parsed.farmId));
  let farm = chosen;
  let farmUnknown: string | undefined;
  if (!farm) {
    if (options.farms.length > 1) return { kind: 'chooseFarm', unknown: parsed.farmUnknown };
    farm = options.farms[0];
    farmUnknown = parsed.farmUnknown;
  }

  const { eggs, trays, broken } = parsed;
  let collection: EntryDraft['collection'] = null;
  if (trays !== undefined || eggs !== undefined) {
    // Alvéoles citées : les œufs sont à l'unité, en plus. Œufs seuls : on
    // remplit les alvéoles de 30, le reste à l'unité.
    collection = trays !== undefined
      ? { trays, units: eggs ?? 0, broken: broken ?? 0 }
      : { trays: Math.floor(eggs! / EGGS_PER_TRAY), units: eggs! % EGGS_PER_TRAY, broken: broken ?? 0 };
    if (collection.trays === 0 && collection.units === 0) collection = null;
  }

  return {
    kind: 'draft',
    draft: {
      farmId: farm.id,
      farmName: farm.name,
      date: parsed.date ?? options.today,
      dateLabel: parsed.date ? parsed.dateLabel : 'aujourd’hui',
      heard: { eggs, trays, broken },
      collection,
      mortality: parsed.deaths ? { category: parsed.deathCategory ?? 'layer', quantity: parsed.deaths } : null,
      feedMentioned: parsed.feed !== undefined,
      ...(farmUnknown ? { farmUnknown } : {}),
    },
  };
}

export function totalEggs(c: { trays: number; units: number }): number {
  return c.trays * EGGS_PER_TRAY + c.units;
}

// ---------------------------------------------------------------------
// Contrôles et confirmation
// ---------------------------------------------------------------------

export type ReviewContext = {
  source: Source;
  transcript: string;
  /** Total de la collecte déjà saisie ce jour-là pour cette ferme, s'il y en a une. */
  existingEggs?: number | null;
  /** Moyenne des collectes des 7 derniers jours, s'il y en a. */
  average7?: number | null;
  /** Effectif présent de la catégorie déclarée morte, s'il est connu. */
  present?: number | null;
};

export type Problem =
  | { kind: 'brokenOverEggs'; broken: number; eggs: number }
  | { kind: 'brokenOnly'; broken: number }
  | { kind: 'existing'; eggs: number }
  | { kind: 'tooManyDeaths'; present: number }
  | { kind: 'aboveAverage'; total: number; average: number }
  | { kind: 'unitsOverTray'; units: number; total: number };

/** Ce qui s'écrira après OUI ; `null` si plus rien ne peut l'être. */
export type Entry = {
  farmId: string;
  farmName: string;
  date: string;
  collection: { trays: number; units: number; broken: number } | null;
  mortality: { category: Category; quantity: number } | null;
};

/**
 * Les contrôles de cohérence. Ceux qui bloquent retirent la partie de la
 * saisie que PostgreSQL refuserait de toute façon ; les autres préviennent.
 */
export function check(draft: EntryDraft, ctx: Omit<ReviewContext, 'source' | 'transcript'>): {
  problems: Problem[];
  entry: Entry | null;
} {
  const problems: Problem[] = [];
  let collection = draft.collection;
  let mortality = draft.mortality;

  if (!collection && (draft.heard.broken ?? 0) > 0) {
    problems.push({ kind: 'brokenOnly', broken: draft.heard.broken! });
  }
  if (collection && ctx.existingEggs != null) {
    problems.push({ kind: 'existing', eggs: ctx.existingEggs });
    collection = null;
  }
  if (collection) {
    const total = totalEggs(collection);
    if (collection.broken > total) {
      problems.push({ kind: 'brokenOverEggs', broken: collection.broken, eggs: total });
      collection = null;
    } else {
      if (draft.heard.trays !== undefined && collection.units >= EGGS_PER_TRAY) {
        problems.push({ kind: 'unitsOverTray', units: collection.units, total });
      }
      if (ctx.average7 && ctx.average7 > 0 && total > 2 * ctx.average7) {
        problems.push({ kind: 'aboveAverage', total, average: Math.round(ctx.average7) });
      }
    }
  }
  if (mortality && ctx.present != null && mortality.quantity > ctx.present) {
    problems.push({ kind: 'tooManyDeaths', present: ctx.present });
    mortality = null;
  }

  const entry = collection || mortality
    ? { farmId: draft.farmId, farmName: draft.farmName, date: draft.date, collection, mortality }
    : null;
  return { problems, entry };
}

export function dateText(date: string, label?: Parsed['dateLabel']): string {
  const [y, m, d] = date.split('-');
  return label ? `${d}/${m}/${y} (${label})` : `${d}/${m}/${y}`;
}

/** La transcription telle qu'on la cite : une ligne, 120 caractères au plus. */
export function shortTranscript(text: string): string {
  const one = text.replace(/\s+/g, ' ').trim();
  return one.length <= TRANSCRIPT_MAX ? one : `${one.slice(0, TRANSCRIPT_MAX - 1)}…`;
}

function lines(draft: EntryDraft): string[] {
  const out: string[] = [];
  const { eggs, trays, broken } = draft.heard;
  const c = draft.collection;
  if (eggs !== undefined) {
    out.push(trays === undefined && c && c.trays > 0 ? t.lineEggsAsTrays(eggs, c.trays, c.units) : t.lineEggs(eggs));
  }
  if (broken !== undefined) out.push(t.lineBroken(broken));
  if (trays !== undefined) out.push(t.lineTrays(trays));
  if (trays !== undefined && eggs !== undefined && c) out.push(t.lineTotal(totalEggs(c)));
  if (draft.mortality) out.push(t.lineDeaths(draft.mortality.quantity, draft.mortality.category));
  return out;
}

function problemText(p: Problem, draft: EntryDraft): string {
  switch (p.kind) {
    case 'existing':
      return t.existing(p.eggs);
    case 'brokenOverEggs':
      return t.brokenOverEggs(p.broken, p.eggs);
    case 'brokenOnly':
      return t.brokenOnly;
    case 'tooManyDeaths':
      return t.tooManyDeaths(p.present, draft.mortality?.category ?? 'layer');
    case 'aboveAverage':
      return t.aboveAverage(p.total, p.average);
    case 'unitsOverTray':
      return t.unitsOverTray(p.units, p.total);
  }
}

/**
 * Le message de confirmation, et ce qui s'écrira après OUI. Sans `entry`,
 * le message ne demande rien : il n'y a rien à enregistrer.
 */
export function review(draft: EntryDraft, ctx: ReviewContext): { body: string; entry: Entry | null; problems: Problem[] } {
  const { problems, entry } = check(draft, ctx);
  const parts: string[] = [
    t.heard(ctx.source, shortTranscript(ctx.transcript)),
  ];
  if (draft.farmUnknown) parts.push(t.farmUnknownSingle(draft.farmUnknown));
  parts.push(`${t.willRecord(draft.farmName, dateText(draft.date, draft.dateLabel))}\n${lines(draft).map((l) => `• ${l}`).join('\n')}`);
  const notes = problems.map((p) => problemText(p, draft));
  if (draft.feedMentioned) notes.push(t.feedNotByVoice);
  if (notes.length) parts.push(notes.join('\n'));
  parts.push(entry ? t.askConfirm(ctx.source) : t.nothingToRecord);
  return { body: parts.join('\n\n'), entry, problems };
}

/** Après OUI et l'écriture réussie. */
export function savedText(entry: Entry, dateLabel?: Parsed['dateLabel']): string {
  const out: string[] = [];
  if (entry.collection) {
    const c = entry.collection;
    out.push(t.savedCollection(c.trays, c.units, totalEggs(c), c.broken));
  }
  if (entry.mortality) out.push(t.lineDeaths(entry.mortality.quantity, entry.mortality.category));
  return `${t.saved}\n${entry.farmName}, ${dateText(entry.date, dateLabel)}\n${out.map((l) => `• ${l}`).join('\n')}`;
}

export function notUnderstood(transcript: string): string {
  return t.notUnderstood(shortTranscript(transcript));
}

// ---------------------------------------------------------------------
// Réponse à une confirmation
// ---------------------------------------------------------------------

const YES = new Set(['oui', 'ok', 'okay', 'd accord', 'daccord', 'valider', 'valide', 'yes', 'oui oui', 'oui merci', 'ok merci']);
const NO = new Set(['non', 'annuler', 'annule', 'no', 'non merci']);

export function answerOf(text: string): 'yes' | 'no' | null {
  const w = normalizeSpeech(text).replace(/\|/g, ' ').replace(/\s+/g, ' ').trim();
  if (YES.has(w)) return 'yes';
  if (NO.has(w)) return 'no';
  return null;
}
