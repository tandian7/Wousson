// Webhook WhatsApp (ADR-052).
//
// `verify_jwt = false` : Meta n'a pas de session Supabase. La signature
// `X-Hub-Signature-256` est la seule autorisation ; sans secret configuré,
// tout est refusé.
//
// LA FONCTION ÉCRIT AU NOM DU MEMBRE. Une fois le numéro reconnu, elle
// ouvre une transaction, endosse le rôle `authenticated` et l'identité du
// membre, et passe par les mêmes policies que l'application. La clé
// serveur ne sert qu'à savoir qui est derrière le numéro, et à tenir les
// conversations du support (ADR-055), qui n'appartiennent à aucune
// organisation.

import postgres from 'npm:postgres@3.4.5';

import { serviceClient } from '../_shared/service.ts';
import { converse, gesturesOf, type Action, type Context, type State } from '../_shared/whatsapp/conversation.ts';
import {
  describePayload,
  hasValidSignature,
  maskPhone,
  parseInbound,
  toCloudApi,
  type Inbound,
  type Outbound,
} from '../_shared/whatsapp/meta.ts';
import { providerError, safeError } from '../_shared/whatsapp/logs.ts';
import { LINK_CODE, route } from '../_shared/whatsapp/support.ts';
import { texts, type Locale } from '../_shared/whatsapp/texts.ts';
import { dateText } from '../_shared/whatsapp/parse-ponte.ts';
import { audioMessages, type AudioMessage } from '../_shared/whatsapp/voice.ts';
import type { WriteResult } from '../_shared/whatsapp/free-entry.ts';
import { handleSupport, loadSupportConversation, purgeSupport } from './support_desk.ts';
import { handleFreeEntry, loadPending, purgePending } from './voice_entry.ts';

const APP_SECRET = Deno.env.get('WHATSAPP_APP_SECRET');
const VERIFY_TOKEN = Deno.env.get('WHATSAPP_VERIFY_TOKEN');
const ACCESS_TOKEN = Deno.env.get('WHATSAPP_ACCESS_TOKEN');
const PHONE_NUMBER_ID = Deno.env.get('WHATSAPP_PHONE_NUMBER_ID');
const DB_URL = Deno.env.get('SUPABASE_DB_URL');

const CONVERSATION_TTL_MS = 30 * 60 * 1000;

const sql = DB_URL ? postgres(DB_URL, { prepare: false, max: 3 }) : null;

Deno.serve(async (request) => {
  if (!APP_SECRET || !VERIFY_TOKEN || !ACCESS_TOKEN || !PHONE_NUMBER_ID || !sql) {
    console.error('whatsapp-webhook : secrets absents.');
    return new Response('indisponible', { status: 503 });
  }

  // Abonnement du webhook depuis le tableau de bord Meta.
  if (request.method === 'GET') {
    const url = new URL(request.url);
    if (
      url.searchParams.get('hub.mode') === 'subscribe' &&
      url.searchParams.get('hub.verify_token') === VERIFY_TOKEN
    ) {
      return new Response(url.searchParams.get('hub.challenge') ?? '', { status: 200 });
    }
    return new Response('refusé', { status: 403 });
  }

  if (request.method !== 'POST') return new Response('méthode', { status: 405 });

  const raw = await request.text();
  if (!(await hasValidSignature(raw, request.headers.get('x-hub-signature-256'), APP_SECRET))) {
    console.warn('whatsapp-webhook : signature refusée', {
      header: request.headers.has('x-hub-signature-256') ? 'présent' : 'absent',
    });
    return new Response('signature', { status: 401 });
  }

  let payload: unknown;
  try {
    payload = JSON.parse(raw);
  } catch {
    console.warn('whatsapp-webhook : corps illisible');
    return new Response('corps', { status: 400 });
  }

  const inbound = parseInbound(payload);
  const audios = new Map(audioMessages(payload).map((a) => [a.wamid, a]));
  console.log('whatsapp-webhook : reçu', { ...describePayload(payload), lus: inbound.length });

  for (const message of inbound) {
    try {
      await handle(message, audios.get(message.wamid));
    } catch (error) {
      // Meta rejoue un webhook en échec : un 200 évite de traiter dix fois
      // le même message. L'erreur, elle, est journalisée, sans ses détails.
      console.error('whatsapp-webhook :', { de: maskPhone(message.phone), ...safeError(error) });
    }
  }
  return new Response('ok', { status: 200 });
});

async function handle(message: Inbound, audio: AudioMessage | undefined): Promise<void> {
  const admin = serviceClient();
  const who = maskPhone(message.phone);

  const { data: fresh, error: claimError } = await admin.rpc('whatsapp_claim_message', {
    p_wamid: message.wamid,
  });
  if (claimError) throw claimError;
  if (!fresh) {
    console.log('whatsapp-webhook : message déjà traité, ignoré', { de: who });
    return;
  }

  const linkCode = message.text.match(LINK_CODE)?.[1];
  console.log('whatsapp-webhook : message', {
    de: who,
    genre: audio ? 'audio' : message.choice ? (message.choice === '__unsupported' ? 'non pris en charge' : 'bouton') : 'texte',
    longueur: message.text.length,
    code: linkCode ? 'détecté' : message.text.trim().toUpperCase().startsWith('WOUSSON') ? 'mal formé' : 'non',
  });
  if (linkCode) {
    const { data: userId, error } = await admin.rpc('whatsapp_link', {
      p_phone: message.phone,
      p_code: linkCode,
    });
    if (error) throw error;
    console.log('whatsapp-webhook : liaison', { de: who, résultat: userId ? 'reliée' : 'code refusé' });
    const locale = userId ? await localeOf(userId) : 'fr';
    await send(message.phone, [{ kind: 'text', body: userId ? texts(locale).linked : texts(locale).linkFailed }]);
    return;
  }

  const { data: userId, error: memberError } = await admin.rpc('whatsapp_member', {
    p_phone: message.phone,
  });
  if (memberError) throw memberError;
  console.log('whatsapp-webhook : membre', { de: who, connu: Boolean(userId) });
  // L'attente se lit avant la purge : une attente expirée doit pouvoir le dire.
  const pending = userId ? await loadPending(admin, message.phone) : null;
  await purgeSupport(admin);
  await purgePending(admin);
  const support = await loadSupportConversation(admin, message.phone);
  if (!userId) {
    await handleSupport(admin, message, null, support, send);
    return;
  }

  const { data: saved } = await admin
    .from('whatsapp_conversations')
    .select('step, draft, expires_at')
    .eq('phone', message.phone)
    .maybeSingle();
  const state: State | null =
    saved && new Date(saved.expires_at).getTime() > Date.now()
      ? { step: saved.step, draft: saved.draft }
      : null;

  const destination = route(message, {
    linked: true,
    entryInProgress: state !== null,
    supportUntil: support?.support_until ? new Date(support.support_until) : null,
    now: new Date(),
  });
  if (destination === 'support') {
    await handleSupport(admin, message, userId, support, send);
    return;
  }

  const ctx = await contextOf(userId);

  const free = await handleFreeEntry(
    { admin, asMember, write: (actions, day) => write(userId, ctx, actions, day), accessToken: ACCESS_TOKEN! },
    message,
    audio,
    state !== null,
    pending,
    {
      userId,
      organizationId: ctx.organizationId,
      locale: ctx.locale,
      gestures: ctx.gestures,
      farms: ctx.farms.map((f) => ({ id: f.id, name: f.name })),
      today: ctx.today,
    },
  );
  if (free.handled) {
    if (free.replacesGuided && state) await admin.from('whatsapp_conversations').delete().eq('phone', message.phone);
    await send(message.phone, free.replies);
    return;
  }

  const turn = converse(message, state, ctx);
  const replies = [...turn.replies];

  if (turn.action) {
    replies.push({ kind: 'text', body: await record(userId, ctx, turn.action) });
  }

  if (turn.state) {
    await admin.from('whatsapp_conversations').upsert({
      phone: message.phone,
      user_id: userId,
      step: turn.state.step,
      draft: turn.state.draft,
      expires_at: new Date(Date.now() + CONVERSATION_TTL_MS).toISOString(),
      updated_at: new Date().toISOString(),
    });
  } else {
    await admin.from('whatsapp_conversations').delete().eq('phone', message.phone);
  }

  await send(message.phone, replies);
}

/** Une transaction au nom du membre : RLS, blocs, fermes s'appliquent. */
function asMember<T>(userId: string, fn: (tx: postgres.TransactionSql) => Promise<T>): Promise<T> {
  return sql!.begin(async (tx) => {
    const claims = JSON.stringify({ sub: userId, role: 'authenticated' });
    await tx`select set_config('request.jwt.claims', ${claims}, true)`;
    await tx`set local role authenticated`;
    return fn(tx);
  }) as Promise<T>;
}

async function localeOf(userId: string): Promise<Locale> {
  const rows = await asMember(userId, (tx) =>
    tx`select locale from public.profiles where id = ${userId}`,
  );
  return rows[0]?.locale === 'en' ? 'en' : 'fr';
}

async function contextOf(userId: string): Promise<Context & { organizationId: string; today: string }> {
  return asMember(userId, async (tx) => {
    const [member] = await tx`
      select m.organization_id, m.role::text as role, m.duties::text[] as duties,
             coalesce(p.locale, 'fr') as locale,
             (now() at time zone o.timezone)::date::text as today
      from public.organization_members m
      join public.organizations o on o.id = m.organization_id
      left join public.profiles p on p.id = m.user_id
      where m.user_id = ${userId} and m.status = 'active'
      limit 1`;
    // `farms_select` ne laisse voir au membre que ses fermes : la RLS fait le
    // tri. Toute fonction `app` appelée ici doit être exécutable par
    // `authenticated` : whatsapp.test.mjs le vérifie.
    const farms = await tx`
      select f.id::text as id, f.name,
             public.farm_population_at(f.id, ${member.today}::date, 'layer') as layers,
             public.farm_population_at(f.id, ${member.today}::date, 'chick') as chicks
      from public.farms f
      where f.is_active and f.organization_id = ${member.organization_id}
      order by f.name`;
    // Les causes actives, les plus déclarées sur l'année d'abord.
    const causes = await tx`
      select c.label
      from public.mortality_causes c
      left join lateral (
        select count(*) as n from public.livestock_events e
         where e.organization_id = c.organization_id
           and e.event_type = 'mortality'
           and e.notes = c.label
           and e.occurred_on > ${member.today}::date - 365
      ) u on true
      where c.organization_id = ${member.organization_id} and c.is_active
      order by u.n desc, c.position, c.label`;
    // Les aliments des fermes du membre, avec leur stock, les plus sortis
    // sur trois mois d'abord. `inventory_levels` est en security_invoker.
    const feedItems = await tx`
      select i.id::text as id, i.farm_id::text as farm_id, i.name, i.unit,
             coalesce(l.current_quantity, 0)::float8 as available,
             coalesce(i.livestock_category::text, 'shared') as destination
      from public.inventory_items i
      left join public.inventory_levels l on l.item_id = i.id
      left join lateral (
        select count(*) as n from public.inventory_movements mv
         where mv.item_id = i.id
           and mv.movement_type = 'consumption'
           and mv.occurred_on > ${member.today}::date - 90
      ) u on true
      where i.organization_id = ${member.organization_id}
        and i.is_active and i.category = 'feed'
      order by u.n desc, i.name`;
    const [y, m, d] = String(member.today).split('-');
    return {
      organizationId: member.organization_id,
      today: member.today,
      locale: member.locale === 'en' ? 'en' : 'fr',
      gestures: gesturesOf(member.role, member.duties),
      farms: farms.map((f) => ({ id: f.id, name: f.name, headcount: { layer: f.layers, chick: f.chicks } })),
      causes: causes.map((c) => c.label as string),
      feedItems: feedItems.map((i) => ({
        id: i.id,
        farmId: i.farm_id,
        name: i.name,
        unit: i.unit,
        available: Number(i.available),
        destination: i.destination,
      })),
      todayLabel: member.locale === 'en' ? `${y}-${m}-${d}` : `${d}/${m}/${y}`,
      newId: () => crypto.randomUUID(),
    };
  });
}

type MemberContext = Awaited<ReturnType<typeof contextOf>>;

/** Écrit la saisie au nom du membre ; rend la phrase à renvoyer. */
async function record(userId: string, ctx: MemberContext, a: Action): Promise<string> {
  const written = await write(userId, ctx, [a], ctx.today);
  if (!written.ok) return written.text;
  const t = texts(ctx.locale);
  switch (a.kind) {
    case 'mortality':
      return t.savedMortality(a.farmName, ctx.todayLabel);
    case 'feed':
      return t.savedFeed(a.farmName, ctx.todayLabel);
    case 'collection':
      return t.saved(a.farmName, ctx.todayLabel);
  }
}

/**
 * Le seul chemin d'écriture de WhatsApp, menu guidé et saisie libre : une
 * transaction au nom du membre, idempotente par `operation_id`.
 */
async function write(userId: string, ctx: MemberContext, actions: Action[], day: string): Promise<WriteResult> {
  const t = texts(ctx.locale);
  try {
    await asMember(userId, async (tx) => {
      for (const a of actions) {
        switch (a.kind) {
          case 'mortality':
            await tx`
              insert into public.livestock_events
                (organization_id, farm_id, category, event_type, quantity,
                 occurred_on, is_initial, operation_id, notes)
              values
                (${ctx.organizationId}, ${a.farmId}, ${a.category}::public.livestock_category,
                 'mortality', ${a.quantity}, ${day}::date, false, ${a.operationId}, ${a.cause})
              on conflict (organization_id, operation_id) do nothing`;
            break;
          case 'feed':
            await tx`
              insert into public.inventory_movements
                (organization_id, farm_id, item_id, movement_type, quantity,
                 occurred_on, destination, operation_id)
              values
                (${ctx.organizationId}, ${a.farmId}, ${a.itemId}, 'consumption', ${a.quantity},
                 ${day}::date, ${a.destination}, ${a.operationId})
              on conflict (organization_id, operation_id) do nothing`;
            break;
          case 'collection':
            await tx`
              insert into public.egg_collections
                (organization_id, farm_id, collection_date, trays, units, broken, operation_id)
              values
                (${ctx.organizationId}, ${a.farmId}, ${day}::date,
                 ${a.trays}, ${a.units}, ${a.broken}, ${a.operationId})
              on conflict (organization_id, operation_id) do nothing`;
            break;
        }
      }
    });
    return { ok: true };
  } catch (error) {
    const e = error as { code?: string; message?: string };
    const collection = actions.find((a) => a.kind === 'collection');
    const dayLabel = day === ctx.today ? ctx.todayLabel : dateText(day);
    if (collection && e.code === '23505') {
      return { ok: false, text: t.alreadySaved(collection.farmName, dayLabel), alreadySaved: true };
    }
    // Un refus levé par une fonction PostgreSQL est écrit pour l'utilisateur
    // (stock insuffisant, effectif sous zéro, mois clos, abonnement échu) ;
    // celui de PostgreSQL lui-même ne l'est pas. Même règle que l'application
    // (`user_message.dart`).
    if (e.message && writtenForUser(e.message)) return { ok: false, text: t.refused(e.message) };
    if (e.code === '42501') return { ok: false, text: t.refused(t.roleRefused) };
    console.error('whatsapp-webhook : saisie refusée', actions.map((a) => a.kind).join('+'), safeError(error));
    return { ok: false, text: t.failed };
  }
}

/** Un message levé par une fonction du projet, pas par PostgreSQL. */
function writtenForUser(message: string): boolean {
  if (message.includes('"')) return false;
  const low = message.toLowerCase();
  return ![
    'permission denied', 'must be owner', 'does not exist', 'already exists', 'violates',
    'invalid input syntax', 'value too long', 'out of range', 'overflow', 'division by zero',
    'could not', 'no rows', 'json object requested', 'stack depth', 'canceling statement',
    'deadlock detected',
  ].some((p) => low.includes(p));
}

/** `true` si Meta a accepté chaque message. */
async function send(phone: string, messages: Outbound[]): Promise<boolean> {
  let all = true;
  for (const message of messages) {
    const response = await fetch(`https://graph.facebook.com/v23.0/${PHONE_NUMBER_ID}/messages`, {
      method: 'POST',
      headers: {
        authorization: `Bearer ${ACCESS_TOKEN}`,
        'content-type': 'application/json',
      },
      body: JSON.stringify(toCloudApi(phone, message)),
    });
    if (response.ok) {
      console.log('whatsapp-webhook : envoi accepté par Meta', { à: maskPhone(phone), genre: message.kind, http: response.status });
    } else {
      console.error('whatsapp-webhook : envoi refusé', { à: maskPhone(phone), ...providerError(response.status, await response.text()) });
      all = false;
    }
  }
  return all;
}
