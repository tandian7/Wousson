// Le support WhatsApp (ADR-055).
//
// Ces échanges n'appartiennent à aucune organisation : seule la clé serveur
// écrit, seul l'administrateur plateforme lit, et jamais le numéro complet.

import { asAnon, asUser, check, expectDenied, expectEqual, group } from './harness.mjs';
import { ids } from './fixtures.mjs';

const DENIED = '42501';

const CONV_RECENT = 'd5000000-0000-4000-8000-0000000000c1';
const CONV_OLD = 'd5000000-0000-4000-8000-0000000000c2';
const MSG_NEW = 'd5000000-0000-4000-8000-0000000000e1';
const MSG_OLD_IN_RECENT = 'd5000000-0000-4000-8000-0000000000e2';
const MSG_OLD = 'd5000000-0000-4000-8000-0000000000e3';
const MSG_UNMATCHED = 'd5000000-0000-4000-8000-0000000000e4';
const CONV_LINKED = 'd5000000-0000-4000-8000-0000000000c3';
const CLOSED_USER = 'd5000000-0000-4000-8000-0000000000a1';

const hash = (n) => String(n).repeat(64);

async function essai(client, sql, params = []) {
  await client.query('savepoint support');
  try {
    const result = await client.query(sql, params);
    await client.query('release savepoint support');
    return { ok: true, rows: result.rows };
  } catch (error) {
    await client.query('rollback to savepoint support');
    await client.query('release savepoint support');
    return { ok: false, rows: [], code: error.code, message: error.message };
  }
}

/** Comme la fonction Edge avec la clé serveur. */
async function asService(client, fn) {
  await client.query('savepoint service');
  try {
    await client.query('set local role service_role');
    const value = await fn();
    await client.query('reset role');
    await client.query('release savepoint service');
    return value;
  } catch (error) {
    await client.query('rollback to savepoint service');
    await client.query('reset role');
    await client.query('release savepoint service');
    throw error;
  }
}

export async function run(client) {
  // ===================================================================
  group('Support WhatsApp : écriture par la clé serveur');
  // ===================================================================

  await asService(client, async () => {
    await client.query(
      `insert into public.support_conversations
         (id, phone, phone_hash, phone_masked, user_id, status, last_inbound_at, created_at)
       values
         ($1, '+224620000001', $3, '+22••••••••01', null, 'a_traiter', now() - interval '1 hour', now() - interval '120 days'),
         ($2, '+224620000002', $4, '+22••••••••02', $5, 'auto', now() - interval '100 days', now() - interval '100 days')`,
      [CONV_RECENT, CONV_OLD, hash('a'), hash('b'), ids.aManager],
    );
    await client.query(
      `insert into public.support_messages
         (id, conversation_id, direction, body, source, matched_topic, created_at)
       values
         ($1, $5, 'in', 'prix ?', 'user', 'pricing', now() - interval '1 hour'),
         ($2, $5, 'in', 'ancien message', 'user', 'menu', now() - interval '91 days'),
         ($3, $6, 'in', 'très ancien', 'user', null, now() - interval '100 days'),
         ($4, $5, 'in', 'question hors menu', 'user', null, now() - interval '30 minutes')`,
      [MSG_NEW, MSG_OLD_IN_RECENT, MSG_OLD, MSG_UNMATCHED, CONV_RECENT, CONV_OLD],
    );
  });
  check('la clé serveur écrit conversations et messages', true);

  // ===================================================================
  group('Support WhatsApp : un membre client ne voit rien');
  // ===================================================================

  for (const [nom, userId] of [
    ['un responsable', ids.aManager],
    ['un gestionnaire', ids.aOperator],
    ['un compte sans appartenance', ids.orphan],
  ]) {
    await asUser(client, userId, async () => {
      const conv = await essai(client, 'select id from public.support_conversations');
      expectEqual(`${nom} : aucune conversation`, conv.ok ? conv.rows.length : -1, 0);
      const msgs = await essai(client, 'select id from public.support_messages');
      expectEqual(`${nom} : aucun message`, msgs.ok ? msgs.rows.length : -1, 0);
      const list = await essai(client, 'select id from public.support_conversation_list');
      expectEqual(`${nom} : liste vide`, list.ok ? list.rows.length : -1, 0);
      const phone = await expectDenied(client, 'select phone from public.support_conversations');
      expectEqual(`${nom} : le numéro complet est refusé`, phone, DENIED);
      const insert = await expectDenied(
        client,
        `insert into public.support_messages (conversation_id, direction, body, source)
         values ($1, 'out', 'x', 'admin')`,
        [CONV_RECENT],
      );
      expectEqual(`${nom} : n’écrit pas de message`, insert, DENIED);
    });
  }

  // ===================================================================
  group('Support WhatsApp : l’administrateur plateforme lit, sans le numéro');
  // ===================================================================

  await asUser(client, ids.platform, async () => {
    const conv = await essai(
      client,
      `select id, phone_masked, status from public.support_conversations
        where id = any($1::uuid[]) order by id`,
      [[CONV_RECENT, CONV_OLD]],
    );
    expectEqual('il lit les conversations', conv.rows.length, 2);
    check('le numéro masqué est lisible', conv.rows[0]?.phone_masked === '+22••••••••01', JSON.stringify(conv.rows[0]));

    const msgs = await essai(
      client,
      'select id from public.support_messages where conversation_id = $1',
      [CONV_RECENT],
    );
    expectEqual('il lit les messages', msgs.rows.length, 3);

    const phone = await expectDenied(
      client,
      'select phone from public.support_conversations where id = $1',
      [CONV_RECENT],
    );
    expectEqual('select phone est refusé', phone, DENIED);
    const star = await expectDenied(client, 'select * from public.support_conversations');
    expectEqual('select * aussi, puisqu’il contient le numéro', star, DENIED);
    const hashed = await expectDenied(client, 'select phone_hash from public.support_conversations');
    expectEqual('l’empreinte non plus', hashed, DENIED);

    const list = await essai(
      client,
      'select message_count, unmatched_count, last_body from public.support_conversation_list where id = $1',
      [CONV_RECENT],
    );
    expectEqual('la liste compte les messages', list.rows[0]?.message_count, 3);
    expectEqual('et ceux que le robot n’a pas compris', list.rows[0]?.unmatched_count, 1);
    expectEqual('avec le dernier message', list.rows[0]?.last_body, 'question hors menu');

    const write = await expectDenied(
      client,
      `update public.support_conversations set status = 'clos' where id = $1`,
      [CONV_RECENT],
    );
    expectEqual('il n’écrit pas directement', write, DENIED);
  });

  // ===================================================================
  group('Support WhatsApp : clore une conversation');
  // ===================================================================

  await asUser(client, ids.aManager, async () => {
    const r = await essai(client, 'select public.close_support_conversation($1)', [CONV_RECENT]);
    expectEqual('un client ne clôt pas', r.code, DENIED);
  });

  await asUser(client, ids.platform, async () => {
    const r = await essai(client, 'select public.close_support_conversation($1)', [CONV_RECENT]);
    check('l’administrateur plateforme clôt', r.ok, r.message);
    const after = await essai(client, 'select status from public.support_conversations where id = $1', [CONV_RECENT]);
    expectEqual('la conversation est close', after.rows[0]?.status, 'clos');
    const missing = await essai(client, 'select public.close_support_conversation($1)', [
      'd5000000-0000-4000-8000-0000000000ff',
    ]);
    expectEqual('une conversation inconnue est signalée', missing.code, 'P0002');
  });

  // ===================================================================
  group('Support WhatsApp : purge à 90 jours');
  // ===================================================================

  await asUser(client, ids.platform, async () => {
    const r = await expectDenied(client, 'select public.support_purge()');
    expectEqual('l’application ne purge pas', r, DENIED);
  });

  await asService(client, async () => {
    await client.query('select public.support_purge()');
    const convs = await client.query(
      'select id from public.support_conversations where id = any($1::uuid[])',
      [[CONV_RECENT, CONV_OLD]],
    );
    const kept = convs.rows.map((x) => x.id);
    check('la conversation récente reste', kept.includes(CONV_RECENT));
    check('celle de plus de 90 jours est effacée', !kept.includes(CONV_OLD));

    const msgs = await client.query(
      'select id from public.support_messages where id = any($1::uuid[])',
      [[MSG_NEW, MSG_OLD_IN_RECENT, MSG_OLD, MSG_UNMATCHED]],
    );
    const left = msgs.rows.map((x) => x.id);
    check('les messages récents restent', left.includes(MSG_NEW) && left.includes(MSG_UNMATCHED));
    check('un message de plus de 90 jours est effacé', !left.includes(MSG_OLD_IN_RECENT));
    check('ceux de la conversation effacée aussi', !left.includes(MSG_OLD));

    // La personne revient après 90 jours : le webhook purge, puis recrée.
    const again = await client.query(
      `insert into public.support_conversations (phone, phone_hash, phone_masked)
       values ('+224620000002', $1, '+22••••••••02')
       on conflict (phone) do nothing
       returning id`,
      [hash('b')],
    );
    expectEqual('le même numéro se recrée après la purge', again.rows.length, 1);
    const msg = await essai(
      client,
      `insert into public.support_messages (conversation_id, direction, body, source)
       values ($1, 'in', 'me revoilà', 'user')`,
      [again.rows[0]?.id],
    );
    check('et reçoit son message', msg.ok, msg.message);
  });

  // ===================================================================
  group('Support WhatsApp : la fermeture du compte emporte ses échanges');
  // ===================================================================

  await client.query(
    `insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at)
     values ($1, '00000000-0000-0000-0000-000000000000', 'authenticated',
             'authenticated', 'support-ferme@test.invalid', now())`,
    [CLOSED_USER],
  );
  await asService(client, async () => {
    await client.query(
      `insert into public.support_conversations (id, phone, phone_hash, phone_masked, user_id)
       values ($1, '+224620000003', $2, '+22••••••••03', $3)`,
      [CONV_LINKED, hash('c'), CLOSED_USER],
    );
    await client.query(
      `insert into public.support_messages (conversation_id, direction, body, source)
       values ($1, 'in', 'aide', 'user')`,
      [CONV_LINKED],
    );
  });
  await client.query('delete from auth.users where id = $1', [CLOSED_USER]);
  const gone = await client.query(
    `select (select count(*) from public.support_conversations where id = $1)::int as convs,
            (select count(*) from public.support_messages where conversation_id = $1)::int as msgs`,
    [CONV_LINKED],
  );
  expectEqual('la conversation part avec le compte', gone.rows[0]?.convs, 0);
  expectEqual('ses messages aussi', gone.rows[0]?.msgs, 0);

  // ===================================================================
  group('Support WhatsApp : anon ne voit rien');
  // ===================================================================

  await asAnon(client, async () => {
    for (const sql of [
      'select id from public.support_conversations',
      'select id from public.support_messages',
      'select id from public.support_conversation_list',
      `select public.close_support_conversation('${CONV_RECENT}')`,
      'select public.support_purge()',
    ]) {
      const code = await expectDenied(client, sql);
      expectEqual(`anon : ${sql.slice(0, 50)}`, code, DENIED);
    }
  });
}
