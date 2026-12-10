// La saisie par WhatsApp, sans réseau ni base (ADR-052).
//
//   cd supabase/tests && npm run test:functions

import { converse, gesturesOf, matchLabel, parseCount, type Context, type FeedItem, type State } from './conversation.ts';
import { describePayload, hasValidSignature, maskPhone, parseInbound, toCloudApi, type Inbound } from './meta.ts';
import { hmacSha256Hex } from '../signature.ts';

/** Sans égard à l'ordre des clés d'un objet. */
function canon(v: unknown): string {
  return JSON.stringify(v, (_k, x) =>
    x && typeof x === 'object' && !Array.isArray(x)
      ? Object.fromEntries(Object.entries(x).sort(([a], [b]) => a.localeCompare(b)))
      : x);
}

function egal<T>(obtenu: T, attendu: T, message: string): void {
  if (canon(obtenu) !== canon(attendu)) {
    throw new Error(`${message} : attendu ${JSON.stringify(attendu)}, obtenu ${JSON.stringify(obtenu)}`);
  }
}

function vrai(condition: boolean, message: string): void {
  if (!condition) throw new Error(message);
}

const ctx = (over: Partial<Context> = {}): Context => ({
  locale: 'fr',
  gestures: ['collection'],
  causes: [],
  feedItems: [],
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
  const t = converse(msg('bonjour'), null, ctx({ gestures: [] }));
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

const sac = (over: Partial<FeedItem> = {}): FeedItem => ({
  id: 'i1', farmId: 'f1', name: 'Aliment ponte', unit: 'kg', available: 250, destination: 'layer', ...over,
});

const tout = (over: Partial<Context> = {}) =>
  ctx({ gestures: ['collection', 'mortality', 'feed'], causes: ['Maladie', 'Chaleur'], feedItems: [sac()], ...over });

Deno.test('menu : les blocs du membre ouvrent les gestes', () => {
  egal(gesturesOf('farm_operator', ['collection']), ['collection', 'mortality'], 'Collecte : collecte et mortalité');
  egal(gesturesOf('farm_operator', ['inventory']), ['feed'], 'Stocks : sortie d’aliment');
  egal(gesturesOf('farm_operator', ['sales', 'expenses']), [], 'ventes et dépenses : rien encore');
  egal(gesturesOf('farm_manager', ['collection', 'inventory']), [], 'le responsable ne saisit pas par WhatsApp');
});

Deno.test('menu : plusieurs gestes, on choisit d’abord quoi saisir', () => {
  const t = converse(msg('bonjour'), null, tout());
  egal(t.state?.step, 'menu', 'le menu attend un choix');
  const menu = t.replies[0];
  vrai(menu.kind === 'list' && menu.rows.map((r) => r.id).join() === 'gesture:collection,gesture:mortality,gesture:feed',
    'les trois gestes, dans l’ordre');

  const collecte = converse(msg('Collecte', 'gesture:collection'), t.state, tout());
  egal(collecte.state?.step, 'trays', 'la collecte commence aux alvéoles');

  const inconnu = converse(msg('vente', 'gesture:sale'), t.state, tout());
  egal(inconnu.state?.step, 'menu', 'un geste non ouvert redemande le menu');
});

Deno.test('mortalité : catégorie, nombre, cause, puis Confirmer', () => {
  const c = tout();
  const avant = jouer([msg('salut'), msg('Mortalité', 'gesture:mortality'), msg('Pondeuses', 'cat:layer'), msg('4'),
    msg('Maladie', 'cause:Maladie')], c);
  egal(avant.state?.step, 'confirm', 'le récapitulatif attend');
  vrai(avant.replies[0].kind === 'buttons' && avant.replies[0].body.includes('4 pondeuses mortes') &&
    avant.replies[0].body.includes('Cause : Maladie'), 'le récapitulatif dit le nombre, la catégorie et la cause');
  vrai(avant.action === undefined, 'rien ne s’écrit avant Confirmer');

  const t = converse(msg('Confirmer', 'confirm'), avant.state, c);
  egal(t.action, {
    kind: 'mortality', farmId: 'f1', farmName: 'Ferme A', operationId: 'op-1',
    category: 'layer', quantity: 4, cause: 'Maladie',
  }, 'l’écriture porte la catégorie, le nombre et la cause');
});

Deno.test('mortalité : zéro se refuse, sans cause et cause tapée passent', () => {
  const c = tout();
  const zero = jouer([msg('salut'), msg('m', 'gesture:mortality'), msg('Poussins', 'cat:chick'), msg('0')], c);
  egal(zero.state?.step, 'deaths', 'zéro bête se redemande');

  const sans = jouer([msg('salut'), msg('m', 'gesture:mortality'), msg('Poussins', 'cat:chick'), msg('2'),
    msg('Sans cause', 'cause:none'), msg('Confirmer', 'confirm')], c);
  vrai(sans.action?.kind === 'mortality' && sans.action.cause === null && sans.action.category === 'chick',
    'sans cause, la cause reste vide');

  const tapee = jouer([msg('salut'), msg('m', 'gesture:mortality'), msg('P', 'cat:layer'), msg('1'), msg('chaleur')], c);
  vrai(tapee.replies[0].kind === 'buttons' && tapee.replies[0].body.includes('Cause : Chaleur'),
    'une cause tapée sans accent ni majuscule est reconnue');

  const trop = jouer([msg('salut'), msg('m', 'gesture:mortality'), msg('P', 'cat:layer'), msg('1200')],
    tout({ farms: [{ id: 'f1', name: 'Ferme A', headcount: { layer: 1000, chick: 0 } }] }));
  egal(trop.state?.step, 'deaths', 'plus de mortes que de bêtes se redemande');
  vrai(trop.replies[0].kind === 'text' && trop.replies[0].body.includes('1000 pondeuses'), 'l’effectif est dit');

  const inconnue = jouer([msg('salut'), msg('m', 'gesture:mortality'), msg('P', 'cat:layer'), msg('1'), msg('vol')], c);
  egal(inconnue.state?.step, 'cause', 'une cause inconnue redemande la liste');
});

Deno.test('mortalité : neuf causes au plus, puis « Autre »', () => {
  const causes = Array.from({ length: 12 }, (_, i) => `Cause ${i + 1}`);
  const t = jouer([msg('salut'), msg('m', 'gesture:mortality'), msg('P', 'cat:layer'), msg('3')], tout({ causes }));
  const liste = t.replies[0];
  vrai(liste.kind === 'list' && liste.rows.length === 10, 'dix lignes, la limite de Meta');
  vrai(liste.kind === 'list' && liste.rows.at(-2)?.id === 'cause:none' && liste.rows.at(-1)?.id === 'cause:other',
    'Sans cause puis Autre en fin de liste');

  const autre = converse(msg('Autre', 'cause:other'), t.state, tout({ causes }));
  egal(autre.state?.step, 'causeText', 'Autre fait taper la cause');
  const tapee = converse(msg('cause 11'), autre.state, tout({ causes }));
  vrai(tapee.replies[0].kind === 'buttons' && tapee.replies[0].body.includes('Cause 11'), 'la cause tapée est retrouvée');
});

Deno.test('aliment : article, quantité plafonnée au stock, puis Confirmer', () => {
  const c = tout();
  const trop = jouer([msg('salut'), msg('a', 'gesture:feed'), msg('Aliment ponte', 'item:i1'), msg('300')], c);
  egal(trop.state?.step, 'quantity', 'plus que le stock se redemande');
  vrai(trop.replies[0].kind === 'text' && trop.replies[0].body.includes('Il ne reste que 250 kg'), 'le stock est dit');

  const avant = jouer([msg('salut'), msg('a', 'gesture:feed'), msg('Aliment ponte', 'item:i1'), msg('40 kg')], c);
  vrai(avant.replies[0].kind === 'buttons' && avant.replies[0].body.includes('Sortie de 40 kg de Aliment ponte') &&
    avant.replies[0].body.includes('Pour : pondeuses'), 'le récapitulatif dit la quantité et la destination');

  const t = converse(msg('Confirmer', 'confirm'), avant.state, c);
  egal(t.action, {
    kind: 'feed', farmId: 'f1', farmName: 'Ferme A', operationId: 'op-1',
    itemId: 'i1', itemName: 'Aliment ponte', unit: 'kg', quantity: 40, destination: 'layer',
  }, 'l’écriture porte l’article, la quantité et la destination de l’article');
});

Deno.test('aliment : sans stock dans la ferme, rien ne commence', () => {
  const t = jouer([msg('salut'), msg('a', 'gesture:feed')], tout({ feedItems: [sac({ available: 0 })] }));
  egal(t.state, null, 'la conversation s’arrête');
  vrai(t.replies[0].kind === 'text' && t.replies[0].body.includes('Aucun aliment'), 'le message dit pourquoi');
});

Deno.test('aliment : seuls les articles de la ferme choisie, tapés ou choisis', () => {
  const c = tout({
    farms: [{ id: 'f1', name: 'Ferme A' }, { id: 'f2', name: 'Ferme B' }],
    feedItems: [sac(), sac({ id: 'i2', farmId: 'f2', name: 'Aliment poussin', destination: 'chick' })],
  });
  const t = jouer([msg('salut'), msg('a', 'gesture:feed'), msg('Ferme B', 'farm:f2')], c);
  const liste = t.replies[0];
  vrai(liste.kind === 'list' && liste.rows.map((r) => r.id).join() === 'item:i2', 'l’aliment de la ferme B seul');

  const etranger = converse(msg('Aliment ponte', 'item:i1'), t.state, c);
  egal(etranger.state?.step, 'item', 'l’aliment d’une autre ferme est refusé');
  const tape = converse(msg('aliment pou'), t.state, c);
  egal(tape.state?.step, 'quantity', 'le début du nom suffit');
});

Deno.test('matchLabel : exact, puis début unique, sinon rien', () => {
  const l = ['Maladie', 'Maladie respiratoire', 'Chaleur'];
  egal(matchLabel('maladie', l, (x) => x), 'Maladie', 'l’égalité gagne sur le début');
  egal(matchLabel('mal', l, (x) => x), null, 'deux débuts possibles : rien');
  egal(matchLabel('CHAL', l, (x) => x), 'Chaleur', 'sans casse');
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
