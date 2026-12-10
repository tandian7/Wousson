// La conversation guidée (ADR-052), sans réseau ni base.
//
// Elle reçoit un message, l'état de la conversation et ce que le membre a
// le droit de faire ; elle rend les réponses, l'état suivant, et, après
// « Confirmer » seulement, l'écriture à faire. C'est la fonction Edge qui
// écrit, au nom du membre.

import type { Choice, Inbound, Outbound } from './meta.ts';
import { texts, type Locale } from './texts.ts';

/** Les saisies possibles par WhatsApp, dans l'ordre du menu. */
export type Gesture = 'collection' | 'mortality' | 'feed';
export const GESTURES: Gesture[] = ['collection', 'mortality', 'feed'];

/**
 * Les saisies que le rôle et les blocs ouvrent, comme `Permissions._duties`
 * dans l'application : le bloc Collecte porte la collecte et la mortalité,
 * le bloc Stocks la sortie d'aliment. Le responsable ne saisit ni l'une ni
 * l'autre (ADR-020). La RLS tranche de toute façon : ce menu évite seulement
 * de proposer un geste qui serait refusé.
 */
export function gesturesOf(role: string, duties: string[]): Gesture[] {
  if (role !== 'farm_operator') return [];
  return GESTURES.filter((g) =>
    g === 'feed' ? duties.includes('inventory') : duties.includes('collection'),
  );
}

export type Category = 'layer' | 'chick';
export type Destination = 'layer' | 'chick' | 'shared';

export type Step =
  | 'menu'
  | 'farm'
  | 'trays'
  | 'units'
  | 'broken'
  | 'category'
  | 'deaths'
  | 'cause'
  | 'causeText'
  | 'item'
  | 'itemText'
  | 'quantity'
  | 'confirm';

export type Draft = {
  /** Absent dans une conversation ouverte avant le menu : c'était une collecte. */
  gesture?: Gesture;
  farmId?: string;
  farmName?: string;
  trays?: number;
  units?: number;
  broken?: number;
  category?: Category;
  deaths?: number;
  /** `null` : sans cause. */
  cause?: string | null;
  itemId?: string;
  quantity?: number;
  operationId?: string;
};

export type State = { step: Step; draft: Draft };

export type FeedItem = {
  id: string;
  farmId: string;
  name: string;
  unit: string;
  /** Stock courant de la ferme, dans l'unité de l'article. */
  available: number;
  destination: Destination;
};

export type Context = {
  locale: Locale;
  /** Ce que les blocs du membre lui ouvrent (ADR-027). */
  gestures: Gesture[];
  /** Ses fermes, avec l'effectif du jour par catégorie (absent : inconnu). */
  farms: { id: string; name: string; headcount?: Record<Category, number> }[];
  /** Causes actives de l'organisation, les plus utilisées d'abord. */
  causes: string[];
  /** Aliments de ses fermes, les plus sortis d'abord. */
  feedItems: FeedItem[];
  /** La date du jour dans le fuseau de l'organisation, déjà mise en forme. */
  todayLabel: string;
  newId: () => string;
};

export type CollectionAction = {
  kind: 'collection';
  farmId: string;
  farmName: string;
  trays: number;
  units: number;
  broken: number;
  operationId: string;
};

export type MortalityAction = {
  kind: 'mortality';
  farmId: string;
  farmName: string;
  category: Category;
  quantity: number;
  cause: string | null;
  operationId: string;
};

export type FeedAction = {
  kind: 'feed';
  farmId: string;
  farmName: string;
  itemId: string;
  itemName: string;
  unit: string;
  quantity: number;
  destination: Destination;
  operationId: string;
};

export type Action = CollectionAction | MortalityAction | FeedAction;

export type Turn = {
  replies: Outbound[];
  /** `null` : la conversation est terminée, rien n'est gardé. */
  state: State | null;
  action?: Action;
};

const MAX = 100_000;

/** Une liste WhatsApp compte dix lignes au plus. */
const LIST_MAX = 10;

/** Le premier entier du message : « 28 », « 28 alvéoles ». */
export function parseCount(text: string): number | null {
  const match = text.match(/\d+/);
  if (!match) return null;
  const n = Number(match[0]);
  return Number.isSafeInteger(n) && n <= MAX ? n : null;
}

/** Sans casse ni accents : « Maladie », « maladié », « MALADIE ». */
export function normalize(text: string): string {
  return text.normalize('NFD').replace(/\p{M}/gu, '').toLowerCase().replace(/\s+/g, ' ').trim();
}

/** Le seul libellé qui correspond, à l'identique ou par son début ; sinon `null`. */
export function matchLabel<T>(text: string, items: T[], label: (item: T) => string): T | null {
  const wanted = normalize(text);
  if (!wanted) return null;
  const exact = items.filter((i) => normalize(label(i)) === wanted);
  if (exact.length === 1) return exact[0];
  const partial = items.filter((i) => normalize(label(i)).startsWith(wanted));
  return partial.length === 1 ? partial[0] : null;
}

const CANCEL = /^\s*(annuler|annule|stop|cancel)\s*$/i;

export function converse(message: Inbound, state: State | null, ctx: Context): Turn {
  const t = texts(ctx.locale);

  if (message.choice === '__unsupported') {
    return { replies: [{ kind: 'text', body: t.unsupported }], state };
  }
  if (message.choice === 'cancel' || CANCEL.test(message.text)) {
    return { replies: [{ kind: 'text', body: t.cancelled }], state: null };
  }

  if (state === null) return start(ctx);

  const draft: Draft = { gesture: 'collection', ...state.draft };
  const here: State = { step: state.step, draft };
  switch (state.step) {
    case 'menu': {
      const gesture = ctx.gestures.find((g) => `gesture:${g}` === message.choice);
      if (!gesture) return { replies: [menu(ctx)], state: here };
      return chooseFarm(gesture, ctx);
    }
    case 'farm': {
      const farm = ctx.farms.find((f) => `farm:${f.id}` === message.choice);
      if (!farm) return { replies: [farmList(ctx)], state: here };
      return begin({ ...draft, farmId: farm.id, farmName: farm.name }, ctx);
    }

    // Collecte d'œufs.
    case 'trays': {
      const n = parseCount(message.text);
      if (n === null) return again(t.askTrays, t.notANumber, here);
      return {
        replies: [{ kind: 'text', body: t.askUnits }],
        state: { step: 'units', draft: { ...draft, trays: n } },
      };
    }
    case 'units': {
      const n = parseCount(message.text);
      if (n === null) return again(t.askUnits, t.notANumber, here);
      if ((draft.trays ?? 0) === 0 && n === 0) {
        return {
          replies: [{ kind: 'text', body: `${t.emptyCollection}\n\n${t.askTrays}` }],
          state: { step: 'trays', draft: { ...draft, trays: undefined } },
        };
      }
      return askBroken(t.askBroken, { ...draft, units: n }, ctx);
    }
    case 'broken': {
      const n = message.choice === 'none' ? 0 : parseCount(message.text);
      if (n === null) return askBroken(`${t.notANumber}\n\n${t.askBroken}`, draft, ctx);
      return recap({ ...draft, broken: n, operationId: ctx.newId() }, ctx);
    }

    // Mortalité.
    case 'category': {
      const category = message.choice === 'cat:layer' ? 'layer' : message.choice === 'cat:chick' ? 'chick' : null;
      if (!category) return askCategory(draft, ctx);
      return askDeaths({ ...draft, category }, ctx);
    }
    case 'deaths': {
      const n = parseCount(message.text);
      if (n === null || n === 0) {
        return askDeaths(draft, ctx, n === 0 ? t.atLeastOne : t.notANumber);
      }
      // Comme l'application : on ne déclare pas plus de mortes qu'il n'y a de bêtes.
      const present = ctx.farms.find((f) => f.id === draft.farmId)?.headcount?.[draft.category ?? 'layer'];
      if (present !== undefined && n > present) {
        return askDeaths(draft, ctx, t.tooManyDeaths(present, t.category[draft.category ?? 'layer'].toLowerCase()));
      }
      return askCause({ ...draft, deaths: n }, ctx);
    }
    case 'cause': {
      if (message.choice === 'cause:none') return recap({ ...draft, cause: null, operationId: ctx.newId() }, ctx);
      if (message.choice === 'cause:other') {
        return { replies: [{ kind: 'text', body: t.typeCause }], state: { step: 'causeText', draft } };
      }
      const chosen = message.choice?.startsWith('cause:') ? message.choice.slice('cause:'.length) : null;
      const cause = chosen && ctx.causes.includes(chosen) ? chosen : matchLabel(message.text, ctx.causes, (c) => c);
      if (!cause) return askCause(draft, ctx, message.text ? t.causeNotFound(message.text) : undefined);
      return recap({ ...draft, cause, operationId: ctx.newId() }, ctx);
    }
    case 'causeText': {
      const cause = matchLabel(message.text, ctx.causes, (c) => c);
      if (!cause) return askCause(draft, ctx, t.causeNotFound(message.text));
      return recap({ ...draft, cause, operationId: ctx.newId() }, ctx);
    }

    // Sortie d'aliment.
    case 'item': {
      if (message.choice === 'item:other') {
        return { replies: [{ kind: 'text', body: t.typeItem }], state: { step: 'itemText', draft } };
      }
      const items = itemsOf(draft, ctx);
      const item = items.find((i) => `item:${i.id}` === message.choice) ??
        matchLabel(message.text, items, (i) => i.name);
      if (!item) return askItem(draft, ctx, message.text ? t.itemNotFound(message.text) : undefined);
      return askQuantity({ ...draft, itemId: item.id }, ctx);
    }
    case 'itemText': {
      const item = matchLabel(message.text, itemsOf(draft, ctx), (i) => i.name);
      if (!item) return askItem(draft, ctx, t.itemNotFound(message.text));
      return askQuantity({ ...draft, itemId: item.id }, ctx);
    }
    case 'quantity': {
      const item = itemOf(draft, ctx);
      if (!item) return askItem(draft, ctx);
      const n = parseCount(message.text);
      if (n === null || n === 0) return askQuantity(draft, ctx, n === 0 ? t.atLeastOneUnit : t.notANumber);
      if (n > item.available) {
        return askQuantity(draft, ctx, t.tooMuch(number(item.available, ctx), item.unit, item.name));
      }
      return recap({ ...draft, quantity: n, operationId: ctx.newId() }, ctx);
    }

    case 'confirm': {
      if (message.choice !== 'confirm') return recap(draft, ctx);
      const action = actionOf(draft, ctx);
      // L'aliment a disparu entre-temps (désactivé, plus de stock) : on repart.
      if (!action) return start(ctx);
      return { replies: [], state: null, action };
    }
    default:
      // Une étape que cette version ne connaît plus, gardée en base avant
      // un déploiement (les œufs sales, ADR-053) : on repart du début.
      return start(ctx);
  }
}

function start(ctx: Context): Turn {
  const t = texts(ctx.locale);
  if (ctx.gestures.length === 0) return { replies: [{ kind: 'text', body: t.noRight }], state: null };
  if (ctx.farms.length === 0) return { replies: [{ kind: 'text', body: t.noFarm }], state: null };
  if (ctx.gestures.length === 1) return chooseFarm(ctx.gestures[0], ctx, t.welcome);
  return { replies: [menu(ctx, t.welcome)], state: { step: 'menu', draft: {} } };
}

function menu(ctx: Context, intro?: string): Outbound {
  const t = texts(ctx.locale);
  return {
    kind: 'list',
    body: intro ? `${intro}\n\n${t.chooseGesture}` : t.chooseGesture,
    button: t.gesturesButton,
    rows: GESTURES.filter((g) => ctx.gestures.includes(g)).map((g) => ({ id: `gesture:${g}`, title: t.gesture[g] })),
  };
}

function chooseFarm(gesture: Gesture, ctx: Context, intro?: string): Turn {
  if (ctx.farms.length === 1) {
    const [farm] = ctx.farms;
    return begin({ gesture, farmId: farm.id, farmName: farm.name }, ctx, intro);
  }
  return { replies: [farmList(ctx, intro)], state: { step: 'farm', draft: { gesture } } };
}

function farmList(ctx: Context, intro?: string): Outbound {
  const t = texts(ctx.locale);
  const rows: Choice[] = ctx.farms.slice(0, LIST_MAX).map((f) => ({ id: `farm:${f.id}`, title: f.name }));
  return {
    kind: 'list',
    body: intro ? `${intro}\n\n${t.chooseFarm}` : t.chooseFarm,
    button: t.farmsButton,
    rows,
  };
}

/** La ferme est choisie : la première question de la saisie. */
function begin(draft: Draft, ctx: Context, intro?: string): Turn {
  const t = texts(ctx.locale);
  const prefix = (body: string) => (intro ? `${intro}\n\n${body}` : body);
  switch (draft.gesture) {
    case 'mortality':
      return askCategory(draft, ctx, prefix(t.mortalityFor(draft.farmName!, ctx.todayLabel)));
    case 'feed': {
      if (itemsOf(draft, ctx).length === 0) {
        return { replies: [{ kind: 'text', body: prefix(t.noFeed(draft.farmName!)) }], state: null };
      }
      return askItem(draft, ctx, prefix(t.feedFor(draft.farmName!, ctx.todayLabel)));
    }
    default: {
      const body = t.collectionFor(draft.farmName!, ctx.todayLabel) + '\n\n' + t.askTrays;
      return { replies: [{ kind: 'text', body: prefix(body) }], state: { step: 'trays', draft } };
    }
  }
}

function askBroken(body: string, draft: Draft, ctx: Context): Turn {
  const t = texts(ctx.locale);
  return {
    replies: [{ kind: 'buttons', body, buttons: [{ id: 'none', title: t.none }] }],
    state: { step: 'broken', draft },
  };
}

function askCategory(draft: Draft, ctx: Context, intro?: string): Turn {
  const t = texts(ctx.locale);
  return {
    replies: [{
      kind: 'buttons',
      body: intro ? `${intro}\n\n${t.askCategory}` : t.askCategory,
      buttons: [
        { id: 'cat:layer', title: t.category.layer },
        { id: 'cat:chick', title: t.category.chick },
      ],
    }],
    state: { step: 'category', draft },
  };
}

function askDeaths(draft: Draft, ctx: Context, problem?: string): Turn {
  const t = texts(ctx.locale);
  const question = t.askDeaths(t.category[draft.category ?? 'layer'].toLowerCase());
  return {
    replies: [{ kind: 'text', body: problem ? `${problem}\n\n${question}` : question }],
    state: { step: 'deaths', draft },
  };
}

/** Les causes les plus utilisées, « Sans cause », et « Autre » s'il en reste. */
function askCause(draft: Draft, ctx: Context, problem?: string): Turn {
  const t = texts(ctx.locale);
  const overflow = ctx.causes.length > LIST_MAX - 1;
  const shown = ctx.causes.slice(0, overflow ? LIST_MAX - 2 : LIST_MAX - 1);
  const rows: Choice[] = [
    ...shown.map((c) => ({ id: `cause:${c}`, title: c })),
    { id: 'cause:none', title: t.noCause },
    ...(overflow ? [{ id: 'cause:other', title: t.other }] : []),
  ];
  return {
    replies: [{
      kind: 'list',
      body: problem ? `${problem}\n\n${t.askCause}` : t.askCause,
      button: t.causesButton,
      rows,
    }],
    state: { step: 'cause', draft },
  };
}

function itemsOf(draft: Draft, ctx: Context): FeedItem[] {
  return ctx.feedItems.filter((i) => i.farmId === draft.farmId && i.available > 0);
}

function itemOf(draft: Draft, ctx: Context): FeedItem | undefined {
  return itemsOf(draft, ctx).find((i) => i.id === draft.itemId);
}

/** Les aliments les plus sortis de la ferme, et « Autre » s'il en reste. */
function askItem(draft: Draft, ctx: Context, intro?: string): Turn {
  const t = texts(ctx.locale);
  const items = itemsOf(draft, ctx);
  const overflow = items.length > LIST_MAX;
  const rows: Choice[] = [
    ...items.slice(0, overflow ? LIST_MAX - 1 : LIST_MAX).map((i) => ({ id: `item:${i.id}`, title: i.name })),
    ...(overflow ? [{ id: 'item:other', title: t.other }] : []),
  ];
  return {
    replies: [{
      kind: 'list',
      body: intro ? `${intro}\n\n${t.askItem}` : t.askItem,
      button: t.itemsButton,
      rows,
    }],
    state: { step: 'item', draft: { ...draft, itemId: undefined } },
  };
}

function askQuantity(draft: Draft, ctx: Context, problem?: string): Turn {
  const t = texts(ctx.locale);
  const item = itemOf(draft, ctx)!;
  const question = t.askQuantity(item.unit, item.name, number(item.available, ctx));
  return {
    replies: [{ kind: 'text', body: problem ? `${problem}\n\n${question}` : question }],
    state: { step: 'quantity', draft },
  };
}

function number(n: number, ctx: Context): string {
  return new Intl.NumberFormat(ctx.locale === 'en' ? 'en' : 'fr-FR', { maximumFractionDigits: 2 }).format(n);
}

function recapBody(draft: Draft, ctx: Context): string | null {
  const t = texts(ctx.locale);
  const farm = draft.farmName!;
  switch (draft.gesture) {
    case 'mortality':
      return t.recapMortality(farm, ctx.todayLabel, draft.deaths ?? 0, t.category[draft.category ?? 'layer'].toLowerCase(), draft.cause ?? null);
    case 'feed': {
      const item = itemOf(draft, ctx);
      if (!item) return null;
      return t.recapFeed(farm, ctx.todayLabel, number(draft.quantity ?? 0, ctx), item.unit, item.name, t.destination[item.destination]);
    }
    default:
      return t.recap(farm, ctx.todayLabel, draft.trays ?? 0, draft.units ?? 0, draft.broken ?? 0);
  }
}

function recap(draft: Draft, ctx: Context): Turn {
  const t = texts(ctx.locale);
  const body = recapBody(draft, ctx);
  if (body === null) return start(ctx);
  return {
    replies: [
      {
        kind: 'buttons',
        body,
        buttons: [
          { id: 'confirm', title: t.confirm },
          { id: 'cancel', title: t.cancel },
        ],
      },
    ],
    state: { step: 'confirm', draft },
  };
}

function actionOf(draft: Draft, ctx: Context): Action | null {
  const base = { farmId: draft.farmId!, farmName: draft.farmName!, operationId: draft.operationId! };
  switch (draft.gesture) {
    case 'mortality':
      return {
        kind: 'mortality',
        ...base,
        category: draft.category ?? 'layer',
        quantity: draft.deaths ?? 0,
        cause: draft.cause ?? null,
      };
    case 'feed': {
      const item = itemOf(draft, ctx);
      if (!item) return null;
      return {
        kind: 'feed',
        ...base,
        itemId: item.id,
        itemName: item.name,
        unit: item.unit,
        quantity: draft.quantity ?? 0,
        destination: item.destination,
      };
    }
    default:
      return {
        kind: 'collection',
        ...base,
        trays: draft.trays ?? 0,
        units: draft.units ?? 0,
        broken: draft.broken ?? 0,
      };
  }
}

function again(question: string, problem: string, state: State): Turn {
  return { replies: [{ kind: 'text', body: `${problem}\n\n${question}` }], state };
}
