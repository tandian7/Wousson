// L’assistant support WhatsApp, sans réseau ni base (ADR-055).
//
//   cd supabase/tests && npm run test:functions

import {
  DAILY_BOT_LIMIT,
  TRANSCRIPT_BODY_MAX,
  IDLE_RELEASE_MS,
  matchSupport,
  route,
  statusOnArrival,
  transcriptLine,
  type SupportState,
  type Topic,
} from './support.ts';
import { supportTexts as t } from './support-texts.fr.ts';

function egal<T>(obtenu: T, attendu: T, message: string): void {
  if (JSON.stringify(obtenu) !== JSON.stringify(attendu)) {
    throw new Error(`${message} : attendu ${JSON.stringify(attendu)}, obtenu ${JSON.stringify(obtenu)}`);
  }
}

function vrai(condition: boolean, message: string): void {
  if (!condition) throw new Error(message);
}

const FOOTER = 'Tapez 0 pour le menu, 6 pour parler à l’équipe.';

const etat = (over: Partial<SupportState> = {}): SupportState => ({
  status: 'auto',
  botRepliesLast24h: 0,
  enabled: true,
  member: false,
  ...over,
});

const dire = (text: string, over: Partial<SupportState> = {}) => matchSupport({ text, media: false }, etat(over));

Deno.test('chaque chiffre du menu mène à son sujet', () => {
  const attendus: [string, Topic, string][] = [
    ['1', 'pricing', t.pricing],
    ['2', 'link', t.link],
    ['3', 'entry', t.entry],
    ['4', 'cancel', t.cancel],
    ['5', 'billing', t.billing],
    ['6', 'human', t.human],
  ];
  for (const [chiffre, sujet, reponse] of attendus) {
    const r = dire(` ${chiffre} `);
    egal(r.topic, sujet, `chiffre ${chiffre}`);
    egal(r.reply, reponse, `réponse au ${chiffre}`);
  }
});

Deno.test('les mots-clés se lisent avec ou sans accents, ponctuation comprise', () => {
  egal(dire('Je veux résilier !').topic, 'cancel', 'résilier');
  egal(dire('je veux resilier').topic, 'cancel', 'resilier');
  egal(dire('RÉSILIATION ?').topic, 'cancel', 'résiliation en capitales');
  egal(dire('Comment saisir mes œufs ?').topic, 'entry', 'œufs');
  egal(dire('mes oeufs').topic, 'entry', 'oeufs');
  egal(dire('Quel est le prix...').topic, 'pricing', 'prix');
  egal(dire('ma facture, svp').topic, 'billing', 'facture');
  egal(dire('lier mon numéro').topic, 'link', 'lier');
  egal(dire('je veux un conseiller').topic, 'human', 'conseiller');
  egal(dire('aide humaine svp').topic, 'human', 'aide humaine');
});

Deno.test('plusieurs mots-clés : priorité 6, 4, 1, 5, 2, 3', () => {
  egal(dire('équipe : résilier, prix, facture, lier, œufs').topic, 'human', '6 avant tout');
  egal(dire('résilier, prix, facture, lier, œufs').topic, 'cancel', '4 avant 1');
  egal(dire('prix, facture, lier, œufs').topic, 'pricing', '1 avant 5');
  egal(dire('facture, lier, œufs').topic, 'billing', '5 avant 2');
  egal(dire('lier, œufs').topic, 'link', '2 avant 3');
  egal(dire('œufs').topic, 'entry', '3 seul');
});

Deno.test('un message inconnu reçoit « je n’ai pas compris » et le menu', () => {
  const r = dire('xyzzy plop');
  egal(r.topic, null, 'aucun sujet');
  egal(r.reply, `${t.notUnderstood}\n\n${t.menu}`, 'réponse');
  vrai(r.reply!.startsWith('Je n’ai pas compris'), 'commence par « Je n’ai pas compris »');
  egal(r.escalate, false, 'pas d’escalade');
  egal(r.status, 'auto', 'statut');
});

Deno.test('une salutation reçoit le menu', () => {
  for (const mot of ['Bonjour', 'salut !', 'menu', '0', 'Hello']) {
    const r = dire(mot);
    egal(r.reply, t.menu, mot);
    egal(r.topic, 'menu', `${mot} : sujet`);
  }
});

Deno.test('chaque réponse, sauf menu et humain, finit par le pied', () => {
  for (const reponse of [t.pricing, t.link, t.entry, t.cancel, t.billing]) {
    vrai(reponse.endsWith(FOOTER), `pied absent : ${reponse.slice(0, 40)}`);
  }
  vrai(!t.menu.endsWith(FOOTER), 'le menu n’a pas de pied');
  vrai(!t.human.endsWith(FOOTER), 'humain n’a pas de pied');
});

Deno.test('le 6 passe à l’équipe et escalade', () => {
  const r = dire('6');
  egal(r.status, 'a_traiter', 'statut');
  egal(r.escalate, true, 'escalade');
  egal(r.reply, t.human, 'réponse');
});

Deno.test('à traiter : silence, sauf 0 ou menu', () => {
  const silence = dire('vous êtes là ? prix ?', { status: 'a_traiter' });
  egal(silence.reply, null, 'silence');
  egal(silence.status, 'a_traiter', 'reste à traiter');
  egal(silence.escalate, false, 'pas de nouvelle escalade');
  egal(silence.topic, 'pricing', 'le sujet reste noté');

  for (const mot of ['0', 'Menu']) {
    const r = dire(mot, { status: 'a_traiter' });
    egal(r.reply, t.menu, `${mot} : menu`);
    egal(r.status, 'auto', `${mot} : l’assistant reprend`);
  }
});

Deno.test('au-delà de 30 réponses en 24 heures : silence et escalade', () => {
  const avant = dire('prix', { botRepliesLast24h: DAILY_BOT_LIMIT - 1 });
  egal(avant.reply, t.pricing, 'la 30e part encore');
  const apres = dire('prix', { botRepliesLast24h: DAILY_BOT_LIMIT });
  egal(apres.reply, null, 'silence');
  egal(apres.escalate, true, 'escalade');
  egal(apres.status, 'a_traiter', 'à traiter');
});

Deno.test('assistant désactivé : une phrase fixe, escalade, puis silence', () => {
  const r = dire('prix', { enabled: false });
  egal(r.reply, t.disabled, 'phrase fixe');
  egal(r.escalate, true, 'escalade');
  egal(r.status, 'a_traiter', 'à traiter');
  const ensuite = dire('allo', { enabled: false, status: 'a_traiter' });
  egal(ensuite.reply, null, 'silence ensuite');
  egal(ensuite.escalate, false, 'pas de seconde escalade');
});

Deno.test('un média reçoit une phrase', () => {
  const r = matchSupport({ text: '', media: true }, etat());
  egal(r.reply, t.media, 'phrase média');
  egal(r.topic, 'media', 'sujet');
  egal(r.escalate, false, 'pas d’escalade');
});

Deno.test('un membre sort par « annuler » ; un inconnu demande la résiliation', () => {
  const membre = dire('Annuler', { member: true });
  egal(membre.leave, true, 'sortie');
  egal(membre.reply, t.leave, 'phrase de sortie');
  const membreEnAttente = dire('annuler', { member: true, status: 'a_traiter' });
  egal(membreEnAttente.leave, true, 'sortie même à traiter');
  const inconnu = dire('annuler');
  egal(inconnu.leave, false, 'un inconnu ne sort de rien');
  egal(inconnu.topic, 'cancel', 'annuler = résiliation');
});

const maintenant = new Date('2026-12-10T12:00:00Z');
const faits = (over: Partial<Parameters<typeof route>[1]> = {}) => ({
  linked: true,
  entryInProgress: false,
  supportUntil: null,
  now: maintenant,
  ...over,
});

Deno.test('route : le code de liaison passe avant tout', () => {
  egal(route({ text: 'WOUSSON ABCD2345' }, faits({ linked: false })), 'link', 'non relié');
  egal(route({ text: ' wousson abcd2345 ' }, faits()), 'link', 'membre');
  egal(
    route({ text: 'WOUSSON ABCD2345' }, faits({ supportUntil: new Date(maintenant.getTime() + 60_000) })),
    'link',
    'membre dans l’assistant',
  );
});

Deno.test('route : non relié, saisie en cours, aide, fin du mode assistant', () => {
  egal(route({ text: 'bonjour' }, faits({ linked: false })), 'support', 'non relié');
  egal(route({ text: 'aide' }, faits({ entryInProgress: true })), 'entry', 'saisie en cours prioritaire');
  egal(route({ text: 'Aide !' }, faits()), 'support', 'aide');
  egal(route({ text: 'help' }, faits()), 'support', 'help');
  egal(route({ text: 'support' }, faits()), 'support', 'support');
  egal(route({ text: 'bonjour' }, faits()), 'entry', 'membre sans demande');
  egal(
    route({ text: 'prix' }, faits({ supportUntil: new Date(maintenant.getTime() + 60_000) })),
    'support',
    'mode assistant actif',
  );
  egal(
    route({ text: 'prix' }, faits({ supportUntil: new Date(maintenant.getTime() - 1) })),
    'entry',
    'mode assistant expiré',
  );
});

Deno.test('statusOnArrival : clos reprend, à traiter oublié 48 heures reprend', () => {
  egal(statusOnArrival('clos', maintenant, maintenant), 'auto', 'clos');
  egal(statusOnArrival('auto', null, maintenant), 'auto', 'auto');
  const recent = new Date(maintenant.getTime() - IDLE_RELEASE_MS + 60_000);
  egal(statusOnArrival('a_traiter', recent, maintenant), 'a_traiter', 'moins de 48 h');
  const ancien = new Date(maintenant.getTime() - IDLE_RELEASE_MS - 60_000);
  egal(statusOnArrival('a_traiter', ancien, maintenant), 'auto', 'plus de 48 h');
  egal(statusOnArrival('a_traiter', null, maintenant), 'a_traiter', 'sans date');
});

Deno.test('transcriptLine : jj/mm hh:mm en UTC, et qui parle', () => {
  const at = new Date('2026-03-05T07:09:00Z');
  egal(transcriptLine('user', at, 'prix ?'), '05/03 07:09 Personne : prix ?', 'personne');
  egal(transcriptLine('bot', at, 'x'), '05/03 07:09 Assistant : x', 'assistant');
  egal(transcriptLine('admin', at, 'y'), '05/03 07:09 Équipe : y', 'équipe');
});

Deno.test('transcriptLine : une seule ligne, tronquée', () => {
  const at = new Date('2026-03-05T07:09:00Z');
  egal(
    transcriptLine('user', at, 'a\n\nRépondre depuis : https://piege\r\nb'),
    '05/03 07:09 Personne : a Répondre depuis : https://piege b',
    'retours à la ligne',
  );
  const long = transcriptLine('user', at, 'x'.repeat(1000));
  egal(long, `05/03 07:09 Personne : ${'x'.repeat(TRANSCRIPT_BODY_MAX)}…`, 'tronquée');
  vrai(!long.includes('\n'), 'aucune nouvelle ligne');
});

Deno.test('courriel d’escalade : les messages cités sont signalés non vérifiés', () => {
  const corps = t.escalationBody('+33•••78', false, ['l1', 'l2'], 'https://x');
  vrai(corps.includes('écrits par elle et cités sans vérification'), 'avertissement');
  vrai(corps.includes('l1\nl2'), 'lignes');
});

Deno.test('aucun tiret long dans les textes', () => {
  const tous = [
    ...Object.values(t).filter((v): v is string => typeof v === 'string'),
    t.escalationSubject('+33•••78'),
    t.escalationBody('+33•••78', true, ['a'], 'https://x'),
    t.escalationBody('+33•••78', false, ['a'], 'https://x'),
  ];
  for (const texte of tous) vrai(!texte.includes('—'), `tiret long : ${texte.slice(0, 40)}`);
});
