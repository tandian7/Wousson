// La conversation guidée (ADR-052), sans réseau ni base.
//
// Elle reçoit un message, l'état de la conversation et ce que le membre a
// le droit de faire ; elle rend les réponses, l'état suivant, et, après
// « Confirmer » seulement, l'écriture à faire. C'est la fonction Edge qui
// écrit, au nom du membre.

import type { Choice, Inbound, Outbound } from './meta.ts';
import { texts, type Locale } from './texts.ts';

export type Step = 'farm' | 'trays' | 'units' | 'broken' | 'dirty' | 'confirm';

export type Draft = {
  farmId?: string;
  farmName?: string;
  trays?: number;
  units?: number;
  broken?: number;
  dirty?: number;
  operationId?: string;
};

export type State = { step: Step; draft: Draft };

export type Context = {
  locale: Locale;
  /** Le bloc Collecte, et un rôle qui la saisit. */
  canCollect: boolean;
  farms: { id: string; name: string }[];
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
  dirty: number;
  operationId: string;
};

export type Turn = {
  replies: Outbound[];
  /** `null` : la conversation est terminée, rien n'est gardé. */
  state: State | null;
  action?: CollectionAction;
};

const MAX = 100_000;

/** Le premier entier du message : « 28 », « 28 alvéoles ». */
export function parseCount(text: string): number | null {
  const match = text.match(/\d+/);
  if (!match) return null;
  const n = Number(match[0]);
  return Number.isSafeInteger(n) && n <= MAX ? n : null;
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

  const draft = state.draft;
  switch (state.step) {
    case 'farm': {
      const farm = ctx.farms.find((f) => `farm:${f.id}` === message.choice);
      if (!farm) return { replies: [farmList(ctx)], state };
      return askTrays({ ...draft, farmId: farm.id, farmName: farm.name }, ctx);
    }
    case 'trays': {
      const n = parseCount(message.text);
      if (n === null) return again(t.askTrays, t.notANumber, state);
      return {
        replies: [{ kind: 'text', body: t.askUnits }],
        state: { step: 'units', draft: { ...draft, trays: n } },
      };
    }
    case 'units': {
      const n = parseCount(message.text);
      if (n === null) return again(t.askUnits, t.notANumber, state);
      if ((draft.trays ?? 0) === 0 && n === 0) {
        return {
          replies: [{ kind: 'text', body: `${t.emptyCollection}\n\n${t.askTrays}` }],
          state: { step: 'trays', draft: { ...draft, trays: undefined } },
        };
      }
      return askLoss('broken', t.askBroken, { ...draft, units: n }, ctx);
    }
    case 'broken': {
      const n = message.choice === 'none' ? 0 : parseCount(message.text);
      if (n === null) return askLoss('broken', `${t.notANumber}\n\n${t.askBroken}`, draft, ctx);
      return askLoss('dirty', t.askDirty, { ...draft, broken: n }, ctx);
    }
    case 'dirty': {
      const n = message.choice === 'none' ? 0 : parseCount(message.text);
      if (n === null) return askLoss('dirty', `${t.notANumber}\n\n${t.askDirty}`, draft, ctx);
      return recap({ ...draft, dirty: n, operationId: ctx.newId() }, ctx);
    }
    case 'confirm': {
      if (message.choice !== 'confirm') return recap(draft, ctx);
      return {
        replies: [],
        state: null,
        action: {
          kind: 'collection',
          farmId: draft.farmId!,
          farmName: draft.farmName!,
          trays: draft.trays ?? 0,
          units: draft.units ?? 0,
          broken: draft.broken ?? 0,
          dirty: draft.dirty ?? 0,
          operationId: draft.operationId!,
        },
      };
    }
  }
}

function start(ctx: Context): Turn {
  const t = texts(ctx.locale);
  if (!ctx.canCollect) return { replies: [{ kind: 'text', body: t.noRight }], state: null };
  if (ctx.farms.length === 0) return { replies: [{ kind: 'text', body: t.noFarm }], state: null };
  if (ctx.farms.length === 1) {
    const [farm] = ctx.farms;
    return askTrays({ farmId: farm.id, farmName: farm.name }, ctx, t.welcome);
  }
  return { replies: [farmList(ctx, t.welcome)], state: { step: 'farm', draft: {} } };
}

function farmList(ctx: Context, intro?: string): Outbound {
  const t = texts(ctx.locale);
  const rows: Choice[] = ctx.farms.map((f) => ({ id: `farm:${f.id}`, title: f.name }));
  return {
    kind: 'list',
    body: intro ? `${intro}\n\n${t.chooseFarm}` : t.chooseFarm,
    button: t.farmsButton,
    rows,
  };
}

function askTrays(draft: Draft, ctx: Context, intro?: string): Turn {
  const t = texts(ctx.locale);
  const body = t.collectionFor(draft.farmName!, ctx.todayLabel) + '\n\n' + t.askTrays;
  return {
    replies: [{ kind: 'text', body: intro ? `${intro}\n\n${body}` : body }],
    state: { step: 'trays', draft },
  };
}

function askLoss(step: 'broken' | 'dirty', body: string, draft: Draft, ctx: Context): Turn {
  const t = texts(ctx.locale);
  return {
    replies: [{ kind: 'buttons', body, buttons: [{ id: 'none', title: t.none }] }],
    state: { step, draft },
  };
}

function recap(draft: Draft, ctx: Context): Turn {
  const t = texts(ctx.locale);
  return {
    replies: [
      {
        kind: 'buttons',
        body: t.recap(draft.farmName!, ctx.todayLabel, draft.trays ?? 0, draft.units ?? 0, draft.broken ?? 0, draft.dirty ?? 0),
        buttons: [
          { id: 'confirm', title: t.confirm },
          { id: 'cancel', title: t.cancel },
        ],
      },
    ],
    state: { step: 'confirm', draft },
  };
}

function again(question: string, problem: string, state: State): Turn {
  return { replies: [{ kind: 'text', body: `${problem}\n\n${question}` }], state };
}
