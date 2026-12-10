// Webhook WhatsApp (ADR-052).
//
// `verify_jwt = false` : Meta n'a pas de session Supabase. La signature
// `X-Hub-Signature-256` est la seule autorisation ; sans secret configuré,
// tout est refusé.
//
// LA FONCTION ÉCRIT AU NOM DU MEMBRE. Une fois le numéro reconnu, elle
// ouvre une transaction, endosse le rôle `authenticated` et l'identité du
// membre, et passe par les mêmes policies que l'application. La clé
// serveur ne sert qu'à savoir qui est derrière le numéro.

import postgres from 'npm:postgres@3.4.5';

import { serviceClient } from '../_shared/service.ts';
import { converse, type Context, type State } from '../_shared/whatsapp/conversation.ts';
import {
  describePayload,
  hasValidSignature,
  maskPhone,
  parseInbound,
  toCloudApi,
  type Inbound,
  type Outbound,
} from '../_shared/whatsapp/meta.ts';
import { texts, type Locale } from '../_shared/whatsapp/texts.ts';

const APP_SECRET = Deno.env.get('WHATSAPP_APP_SECRET');
const VERIFY_TOKEN = Deno.env.get('WHATSAPP_VERIFY_TOKEN');
const ACCESS_TOKEN = Deno.env.get('WHATSAPP_ACCESS_TOKEN');
const PHONE_NUMBER_ID = Deno.env.get('WHATSAPP_PHONE_NUMBER_ID');
const DB_URL = Deno.env.get('SUPABASE_DB_URL');

const CONVERSATION_TTL_MS = 30 * 60 * 1000;
const LINK_CODE = /^\s*WOUSSON\s+([A-Za-z2-9]{8})\s*$/i;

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
  console.log('whatsapp-webhook : reçu', { ...describePayload(payload), lus: inbound.length });

  for (const message of inbound) {
    try {
      await handle(message);
    } catch (error) {
      // Meta rejoue un webhook en échec : un 200 évite de traiter dix fois
      // le même message. L'erreur, elle, est journalisée.
      console.error('whatsapp-webhook :', error);
    }
  }
  return new Response('ok', { status: 200 });
});

async function handle(message: Inbound): Promise<void> {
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
    genre: message.choice ? (message.choice === '__unsupported' ? 'non pris en charge' : 'bouton') : 'texte',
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
  if (!userId) {
    await send(message.phone, [{ kind: 'text', body: texts('fr').unknownNumber }]);
    return;
  }

  const ctx = await contextOf(userId);
  const { data: saved } = await admin
    .from('whatsapp_conversations')
    .select('step, draft, expires_at')
    .eq('phone', message.phone)
    .maybeSingle();
  const state: State | null =
    saved && new Date(saved.expires_at).getTime() > Date.now()
      ? { step: saved.step, draft: saved.draft }
      : null;

  const turn = converse(message, state, ctx);
  const replies = [...turn.replies];

  if (turn.action) {
    replies.push({ kind: 'text', body: await recordCollection(userId, ctx, turn.action) });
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
      select f.id::text as id, f.name
      from public.farms f
      where f.is_active and f.organization_id = ${member.organization_id}
      order by f.name`;
    const [y, m, d] = String(member.today).split('-');
    return {
      organizationId: member.organization_id,
      today: member.today,
      locale: member.locale === 'en' ? 'en' : 'fr',
      // Le responsable ne saisit pas la collecte (ADR-020) ; la base le
      // refuserait de toute façon.
      canCollect: member.role === 'farm_operator' && member.duties.includes('collection'),
      farms: farms.map((f) => ({ id: f.id, name: f.name })),
      todayLabel: member.locale === 'en' ? `${y}-${m}-${d}` : `${d}/${m}/${y}`,
      newId: () => crypto.randomUUID(),
    };
  });
}

/** Écrit la collecte au nom du membre ; rend la phrase à renvoyer. */
async function recordCollection(
  userId: string,
  ctx: Awaited<ReturnType<typeof contextOf>>,
  a: { farmId: string; farmName: string; trays: number; units: number; broken: number; dirty: number; operationId: string },
): Promise<string> {
  const t = texts(ctx.locale);
  try {
    await asMember(userId, (tx) => tx`
      insert into public.egg_collections
        (organization_id, farm_id, collection_date, trays, units, broken, dirty, operation_id)
      values
        (${ctx.organizationId}, ${a.farmId}, ${ctx.today}::date,
         ${a.trays}, ${a.units}, ${a.broken}, ${a.dirty}, ${a.operationId})
      on conflict (organization_id, operation_id) do nothing`);
    return t.saved(a.farmName, ctx.todayLabel);
  } catch (error) {
    const e = error as { code?: string; message?: string };
    if (e.code === '23505') return t.alreadySaved(a.farmName, ctx.todayLabel);
    // Un refus levé par une fonction PostgreSQL est écrit pour l'utilisateur ;
    // celui de la RLS ne l'est pas.
    if (e.code === '42501') {
      return t.refused(e.message?.startsWith('new row violates') ? t.roleRefused : e.message ?? t.roleRefused);
    }
    if (e.code === 'P0001' && e.message) return t.refused(e.message);
    console.error('whatsapp-webhook : collecte refusée', error);
    return t.failed;
  }
}

async function send(phone: string, messages: Outbound[]): Promise<void> {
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
      // Le corps d'erreur de Meta décrit le refus (code, message, fbtrace_id) ;
      // il ne contient ni le jeton ni le texte envoyé.
      console.error('whatsapp-webhook : envoi refusé', response.status, await response.text());
    }
  }
}
