// L’assistant support WhatsApp (ADR-055) : une fonction pure.
//
// `route` décide qui traite un message ; `matchSupport` décide ce que
// l’assistant répond. Aucun accès réseau ni base ici : le webhook lit
// l’état, appelle ces fonctions, puis écrit et envoie.

import { supportTexts as t } from './support-texts.fr.ts';

/** `WOUSSON ABCD2345` : le code de liaison passe avant tout (ADR-052). */
export const LINK_CODE = /^\s*WOUSSON\s+([A-Za-z2-9]{8})\s*$/i;

/** Réponses automatiques au plus, par numéro et par 24 heures. */
export const DAILY_BOT_LIMIT = 30;

/**
 * Messages entrants enregistrés au plus, par conversation et par 24 heures.
 * Au-delà, le message n’est ni enregistré ni suivi d’une réponse.
 */
export const DAILY_INBOUND_LIMIT = 200;

/** Durée de « à traiter » sans message, avant que l’assistant reprenne. */
export const IDLE_RELEASE_MS = 48 * 60 * 60 * 1000;

/** Durée du mode assistant d’un membre relié, prolongée à chaque message. */
export const MEMBER_SUPPORT_MS = 30 * 60 * 1000;

export type Topic = 'menu' | 'pricing' | 'link' | 'entry' | 'cancel' | 'billing' | 'human' | 'media';
export type SupportStatus = 'auto' | 'a_traiter' | 'clos';

export type SupportMessage = { text: string; media: boolean };

export type SupportState = {
  status: SupportStatus;
  /** Réponses automatiques envoyées à ce numéro depuis 24 heures. */
  botRepliesLast24h: number;
  /** `SUPPORT_BOT_ENABLED` différent de `false`. */
  enabled: boolean;
  /** Un membre relié, entré par « aide » : il peut sortir par « annuler ». */
  member: boolean;
};

export type SupportTurn = {
  /** Ce qui part ; `null` : silence. */
  reply: string | null;
  /** Le sujet reconnu ; `null` : une question que le menu ne couvre pas. */
  topic: Topic | null;
  /** Passer la conversation à l’équipe et la prévenir. */
  escalate: boolean;
  status: SupportStatus;
  /** Un membre quitte l’assistant et revient à la saisie. */
  leave: boolean;
};

/**
 * Le point d’extension pour les messages non compris. Il reçoit le texte
 * normalisé et rend une réponse, ou `null` pour le menu. Aujourd’hui, aucun.
 */
export type Fallback = (normalized: string) => { reply: string; topic: Topic | null } | null;
export const noFallback: Fallback = () => null;

/** Minuscules, sans accents, ponctuation et espaces réduits à un espace. */
export function normalizeSupport(text: string): string {
  return text
    .toLowerCase()
    .replace(/œ/g, 'oe')
    .replace(/æ/g, 'ae')
    .normalize('NFD')
    .replace(/\p{M}/gu, '')
    .replace(/[^\p{L}\p{N}]+/gu, ' ')
    .trim();
}

// Chaque mot-clé est un début de mot : « tarif » couvre « tarifs »,
// « factur » couvre « facture » et « facturation ». L’ordre des sujets est
// l’ordre de priorité : 6, 4, 1, 5, 2, 3.
type MenuTopic = Exclude<Topic, 'menu' | 'media'>;

const TOPICS: { topic: MenuTopic; digit: string; stems: string[]; phrases?: string[] }[] = [
  { topic: 'human', digit: '6', stems: ['humain', 'conseill', 'agent', 'equipe'], phrases: ['aide humaine'] },
  { topic: 'cancel', digit: '4', stems: ['resili', 'annul', 'arret', 'rembours'] },
  { topic: 'pricing', digit: '1', stems: ['prix', 'tarif', 'abonnement', 'essai', 'gratuit', 'combien'] },
  { topic: 'billing', digit: '5', stems: ['factur', 'carte', 'paiement', 'paddle'] },
  { topic: 'link', digit: '2', stems: ['lier', 'liaison', 'code', 'connect', 'associ'] },
  { topic: 'entry', digit: '3', stems: ['saisi', 'ponte', 'oeuf', 'enregistr'] },
];

const GREETINGS = new Set(['bonjour', 'bonsoir', 'salut', 'hello', 'menu', 'aide', 'help', '0']);
const MENU_ONLY = new Set(['0', 'menu']);
const LEAVE = new Set(['annuler', 'annule', 'stop', 'cancel', 'quitter']);

/** Ce qu’un membre relié écrit pour entrer dans l’assistant. */
const HELP_REQUEST = new Set(['aide', 'help', 'support']);

const ANSWERS: Record<Exclude<Topic, 'menu' | 'human' | 'media'>, string> = {
  pricing: t.pricing,
  link: t.link,
  entry: t.entry,
  cancel: t.cancel,
  billing: t.billing,
};

function topicOf(normalized: string): MenuTopic | null {
  const byDigit = TOPICS.find((x) => x.digit === normalized);
  if (byDigit) return byDigit.topic;
  const words = normalized.split(' ');
  for (const x of TOPICS) {
    if (x.phrases?.some((p) => normalized.includes(p))) return x.topic;
    if (words.some((w) => x.stems.some((s) => w.startsWith(s)))) return x.topic;
  }
  return null;
}

function turn(reply: string | null, topic: Topic | null, status: SupportStatus, escalate = false): SupportTurn {
  return { reply, topic, escalate, status, leave: false };
}

/** Ce que l’assistant répond à un message, dans un état donné. */
export function matchSupport(
  message: SupportMessage,
  state: SupportState,
  fallback: Fallback = noFallback,
): SupportTurn {
  const normalized = message.media ? '' : normalizeSupport(message.text);
  const waiting = state.status === 'a_traiter';

  if (state.member && LEAVE.has(normalized)) {
    return { ...turn(t.leave, 'menu', state.status), leave: true };
  }

  // L’assistant coupé : une phrase fixe, et l’équipe reprend.
  if (!state.enabled) {
    return waiting ? turn(null, null, 'a_traiter') : turn(t.disabled, null, 'a_traiter', true);
  }

  // « À traiter » : l’équipe a la main. Seul le menu fait reprendre l’assistant.
  if (waiting) {
    return MENU_ONLY.has(normalized) ? turn(t.menu, 'menu', 'auto') : turn(null, topicOf(normalized), 'a_traiter');
  }

  // Trop de réponses en un jour : silence, et l’équipe est prévenue.
  if (state.botRepliesLast24h >= DAILY_BOT_LIMIT) {
    return turn(null, message.media ? 'media' : topicOf(normalized), 'a_traiter', true);
  }

  if (message.media) return turn(t.media, 'media', 'auto');

  const topic = topicOf(normalized);
  if (topic === 'human') return turn(t.human, 'human', 'a_traiter', true);
  if (topic) return turn(ANSWERS[topic], topic, 'auto');

  if (normalized.split(' ').some((w) => GREETINGS.has(w))) return turn(t.menu, 'menu', 'auto');

  const extra = fallback(normalized);
  if (extra) return turn(extra.reply, extra.topic, 'auto');

  return turn(`${t.notUnderstood}\n\n${t.menu}`, null, 'auto');
}

export type Route = 'link' | 'entry' | 'support';

export type RouteFacts = {
  /** Le numéro est relié à un compte (ADR-052). */
  linked: boolean;
  /** Une saisie guidée est en cours et n’a pas expiré. */
  entryInProgress: boolean;
  /** Fin du mode assistant d’un membre relié, s’il en a un. */
  supportUntil: Date | null;
  now: Date;
};

/**
 * Qui traite le message. Le code de liaison d’abord, puis la saisie d’un
 * membre relié ; l’assistant ne prend que ce qui reste.
 */
export function route(message: { text: string }, facts: RouteFacts): Route {
  if (LINK_CODE.test(message.text)) return 'link';
  if (!facts.linked) return 'support';
  if (facts.entryInProgress) return 'entry';
  if (facts.supportUntil && facts.supportUntil.getTime() > facts.now.getTime()) return 'support';
  return HELP_REQUEST.has(normalizeSupport(message.text)) ? 'support' : 'entry';
}

const SPEAKER = { user: 'Personne', bot: 'Assistant', admin: 'Équipe' } as const;
export type SupportSource = keyof typeof SPEAKER;

/** Longueur d’un message cité dans le courriel d’escalade. */
export const TRANSCRIPT_BODY_MAX = 300;

/**
 * Une ligne du courriel d’escalade : « 10/12 14:05 Personne : texte », en UTC.
 * Sur une seule ligne, tronquée : un message ne peut pas imiter le reste du courriel.
 */
export function transcriptLine(source: SupportSource, at: Date, body: string): string {
  const two = (n: number) => String(n).padStart(2, '0');
  const stamp = `${two(at.getUTCDate())}/${two(at.getUTCMonth() + 1)} ${two(at.getUTCHours())}:${two(at.getUTCMinutes())}`;
  const flat = body.replace(/[\r\n\u2028\u2029]+/g, ' ');
  const cut = flat.length > TRANSCRIPT_BODY_MAX ? `${flat.slice(0, TRANSCRIPT_BODY_MAX)}…` : flat;
  return `${stamp} ${SPEAKER[source]} : ${cut}`;
}

/** Le statut à la réception : clos ou oublié 48 heures, l’assistant reprend. */
export function statusOnArrival(status: SupportStatus, lastInboundAt: Date | null, now: Date): SupportStatus {
  if (status === 'clos') return 'auto';
  if (status === 'a_traiter' && lastInboundAt && now.getTime() - lastInboundAt.getTime() > IDLE_RELEASE_MS) {
    return 'auto';
  }
  return status;
}
