// La saisie par WhatsApp, sans réseau ni base (ADR-052).
//
//   cd supabase/tests && npm run test:functions

import { converse, parseCount, type Context, type State } from './conversation.ts';
import { describePayload, hasValidSignature, maskPhone, parseInbound, toCloudApi, type Inbound } from './meta.ts';
import { hmacSha256Hex } from '../signature.ts';

function egal<T>(obtenu: T, attendu: T, message: string): void {
  if (JSON.stringify(obtenu) !== JSON.stringify(attendu)) {
    throw new Error(`${message} : attendu ${JSON.stringify(attendu)}, obtenu ${JSON.stringify(obtenu)}`);
  }
}

function vrai(condition: boolean, message: string): void {
  if (!condition) throw new Error(message);
}

const ctx = (over: Partial<Context> = {}): Context => ({
  locale: 'fr',
  canCollect: true,
  farms: [{ id: 'f1', name: 'Ferme A' }],
  todayLabel: '07/12/2026',
  newId: () => 'op-1',
  ...over,
});

const msg = (text: string, choice?: string): Inbound => ({
  wamid: 'w',
  phone: '+224622000000',
  text,
  choice,
});

/** Joue une suite de messages, rend le dernier tour. */
function jouer(messages: Inbound[], c = ctx()) {
  let state: State | null = null;
  let turn = converse(messages[0], state, c);
  for (const m of messages.slice(1)) {
    state = turn.state;
    turn = converse(m, state, c);
  }
  return turn;
}

Deno.test('conversation : une collecte complète ne s’écrit qu’après Confirmer', () => {
  const avant = jouer([msg('bonjour'), msg('28'), msg('15'), msg('3')]);
  vrai(avant.action === undefined, 'rien ne s’écrit avant Confirmer');
  egal(avant.state?.step, 'confirm', 'après les cassés, le récapitulatif attend la confirmation');
  const recap = avant.replies[0];
  vrai(
    recap.kind === 'buttons' && recap.body.includes('Cassés : 3') && !/sale/i.test(recap.body),
    'le récapitulatif ne parle que des cassés (ADR-053)',
  );

  const apres = jouer([msg('bonjour'), msg('28'), msg('15'), msg('3'), msg('Confirmer', 'confirm')]);
  egal(apres.action, {
    kind: 'collection',
    farmId: 'f1',
    farmName: 'Ferme A',
    trays: 28,
    units: 15,
    broken: 3,
    operationId: 'op-1',
  }, 'l’écriture porte chaque champ et l’identifiant de l’opération');
  egal(apres.state, null, 'la conversation se termine');
});

Deno.test('conversation : une étape d’avant le déploiement repart du début', () => {
  const ancienne = { step: 'dirty', draft: { farmId: 'f1', farmName: 'Ferme A', trays: 28 } } as unknown as State;
  const t = converse(msg('2'), ancienne, ctx());
  egal(t.state?.step, 'trays', 'la collecte recommence aux alvéoles');
  vrai(t.action === undefined, 'rien ne s’écrit');
});

Deno.test('conversation : annuler efface le brouillon à toute étape', () => {
  const t = jouer([msg('bonjour'), msg('28'), msg('annuler')]);
  egal(t.state, null, 'plus de brouillon');
  vrai(t.action === undefined, 'rien ne s’écrit');
});

Deno.test('conversation : plusieurs fermes, la ferme se choisit dans une liste', () => {
  const c = ctx({ farms: [{ id: 'f1', name: 'Ferme A' }, { id: 'f2', name: 'Ferme B' }] });
  const t = converse(msg('salut'), null, c);
  egal(t.replies[0].kind, 'list', 'une liste des fermes');
  egal(t.state?.step, 'farm', 'on attend la ferme');

  const faux = converse(msg('Ferme Z', 'farm:zz'), t.state, c);
  egal(faux.state?.step, 'farm', 'une ferme inconnue redemande la liste');

  const choisie = converse(msg('Ferme B', 'farm:f2'), t.state, c);
  egal(choisie.state?.draft.farmId, 'f2', 'la ferme choisie est retenue');
});

Deno.test('conversation : sans le bloc Collecte, rien ne commence', () => {
  const t = converse(msg('bonjour'), null, ctx({ canCollect: false }));
  egal(t.state, null, 'aucune conversation');
  vrai(t.replies[0].kind === 'text' && t.replies[0].body.includes('bloc Collecte'), 'le message dit pourquoi');
});

Deno.test('conversation : un nombre incompris se redemande, une collecte vide est refusée', () => {
  const incompris = jouer([msg('bonjour'), msg('beaucoup')]);
  egal(incompris.state?.step, 'trays', 'on redemande les alvéoles');

  const vide = jouer([msg('bonjour'), msg('0'), msg('0')]);
  egal(vide.state?.step, 'trays', 'une collecte sans œuf repart des alvéoles');
});

Deno.test('conversation : une image ne fait pas avancer', () => {
  const debut = jouer([msg('bonjour'), msg('28')]);
  const t = converse(msg('', '__unsupported'), debut.state, ctx());
  egal(t.state, debut.state, 'l’état ne bouge pas');
});

Deno.test('conversation : en anglais pour un compte anglais', () => {
  const t = converse(msg('hello'), null, ctx({ locale: 'en' }));
  vrai(t.replies[0].kind === 'text' && t.replies[0].body.startsWith('Hello'), 'la réponse est en anglais');
});

Deno.test('parseCount : le premier entier, borné', () => {
  egal(parseCount('28 alvéoles'), 28, 'avec un mot');
  egal(parseCount('rien'), null, 'sans chiffre');
  egal(parseCount('99999999'), null, 'au-delà de la borne');
});

Deno.test('meta : un webhook signé passe, un autre est refusé', async () => {
  const corps = '{"entry":[]}';
  const bonne = `sha256=${await hmacSha256Hex('secret', corps)}`;
  vrai(await hasValidSignature(corps, bonne, 'secret'), 'la bonne signature passe');
  vrai(!(await hasValidSignature(corps, bonne, 'autre')), 'un autre secret est refusé');
  vrai(!(await hasValidSignature(corps, null, 'secret')), 'sans en-tête, refusé');
});

Deno.test('meta : texte, bouton et image se lisent ; les statuts sont ignorés', () => {
  const payload = {
    entry: [{
      changes: [{
        value: {
          statuses: [{ id: 'x', status: 'delivered' }],
          messages: [
            { id: 'w1', from: '224622000000', type: 'text', text: { body: '28' } },
            { id: 'w2', from: '224622000000', type: 'interactive', interactive: { button_reply: { id: 'confirm', title: 'Confirmer' } } },
            { id: 'w3', from: '224622000000', type: 'image', image: {} },
          ],
        },
      }],
    }],
  };
  egal(parseInbound(payload), [
    { wamid: 'w1', phone: '+224622000000', text: '28' },
    { wamid: 'w2', phone: '+224622000000', text: 'Confirmer', choice: 'confirm' },
    { wamid: 'w3', phone: '+224622000000', text: '', choice: '__unsupported' },
  ], 'trois messages, au format international');
});

Deno.test('meta : les boutons et la liste respectent les limites de Meta', () => {
  const boutons = toCloudApi('+224622000000', {
    kind: 'buttons',
    body: 'x',
    buttons: [1, 2, 3, 4].map((i) => ({ id: `b${i}`, title: 'Un titre bien trop long pour un bouton' })),
  }) as any;
  egal(boutons.to, '224622000000', 'le destinataire sans +');
  egal(boutons.interactive.action.buttons.length, 3, 'trois boutons au plus');
  vrai(boutons.interactive.action.buttons[0].reply.title.length <= 20, 'titre de 20 caractères au plus');
});

Deno.test('meta : le journal dit ce que porte un webhook, sans le numéro entier', () => {
  const webhook = {
    entry: [{
      changes: [
        { field: 'messages', value: { messages: [{ id: 'w1', from: '224622123456', type: 'text', text: { body: 'Bonjour' } }] } },
        { field: 'messages', value: { statuses: [{ id: 's1' }] } },
        { field: 'account_update', value: {} },
      ],
    }],
  };
  egal(describePayload(webhook), { fields: ['messages', 'account_update'], messages: 1, statuses: 1 }, 'champs et comptes');
  egal(describePayload(null), { fields: [], messages: 0, statuses: 0 }, 'corps vide');
  egal(maskPhone('+224622123456'), '+22••••••••56', 'numéro masqué');
  egal(maskPhone('+1'), '•••', 'numéro trop court');
});
