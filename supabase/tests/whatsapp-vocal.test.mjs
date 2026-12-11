// Saisir par message vocal (ADR-056).
//
// Les attentes et les comptages de vocaux n'appartiennent qu'à la fonction
// Edge : aucun droit pour anon ni authenticated, RLS activée et forcée.

import { asAnon, asUser, check, expectDenied, expectEqual, group } from './harness.mjs';
import { ids } from './fixtures.mjs';

const DENIED = '42501';

const PENDING_EXPIRED = 'd6000000-0000-4000-8000-0000000000e1';
const PENDING_ALIVE = 'd6000000-0000-4000-8000-0000000000e2';

const hash = (n) => String(n).repeat(64);
const QUOTA_HASH = hash('1');
const OTHER_HASH = hash('2');
const STALE_HASH = hash('3');
const PURGE_HASH = hash('4');

const TABLES = ['whatsapp_pending_entries', 'whatsapp_voice_usage'];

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

async function takeQuota(client, phoneHash) {
  const r = await client.query('select public.whatsapp_take_voice_quota($1) as ok', [phoneHash]);
  return r.rows[0]?.ok;
}

export async function run(client) {
  // ===================================================================
  group('Vocal WhatsApp : tables fermées aux clients');
  // ===================================================================

  const rls = await client.query(
    `select c.relname, c.relrowsecurity, c.relforcerowsecurity
       from pg_class c join pg_namespace n on n.oid = c.relnamespace
      where n.nspname = 'public' and c.relname = any($1::text[])
      order by c.relname`,
    [TABLES],
  );
  expectEqual('les deux tables existent', rls.rows.length, 2);
  for (const row of rls.rows) {
    check(`${row.relname} : RLS activée`, row.relrowsecurity === true);
    check(`${row.relname} : RLS forcée`, row.relforcerowsecurity === true);
  }

  for (const table of TABLES) {
    for (const role of ['anon', 'authenticated']) {
      const priv = await client.query(
        `select has_table_privilege($1, $2, 'select') as s,
                has_table_privilege($1, $2, 'insert') as i,
                has_table_privilege($1, $2, 'update') as u,
                has_table_privilege($1, $2, 'delete') as d`,
        [role, `public.${table}`],
      );
      const p = priv.rows[0];
      check(`${role} : aucun privilège sur ${table}`, !p.s && !p.i && !p.u && !p.d, JSON.stringify(p));
    }
  }

  const attempts = (table) => [
    `select * from public.${table}`,
    table === 'whatsapp_pending_entries'
      ? `insert into public.${table} (phone_hash, user_id, organization_id, payload, transcript, source, expires_at)
         values ('${QUOTA_HASH}', '${ids.aManager}', '${ids.orgA}', '{}'::jsonb, 'x', 'text', now() + interval '30 minutes')`
      : `insert into public.${table} (phone_hash) values ('${QUOTA_HASH}')`,
    `update public.${table} set phone_hash = phone_hash`,
    `delete from public.${table}`,
  ];

  for (const [nom, userId] of [
    ['un responsable', ids.aManager],
    ['un gestionnaire', ids.aOperator],
    ['un compte sans appartenance', ids.orphan],
  ]) {
    await asUser(client, userId, async () => {
      for (const table of TABLES) {
        for (const sql of attempts(table)) {
          const code = await expectDenied(client, sql);
          expectEqual(`${nom} : ${sql.trim().split(/\s+/)[0]} sur ${table} refusé`, code, DENIED);
        }
      }
    });
  }

  await asAnon(client, async () => {
    for (const table of TABLES) {
      for (const sql of attempts(table)) {
        const code = await expectDenied(client, sql);
        expectEqual(`anon : ${sql.trim().split(/\s+/)[0]} sur ${table} refusé`, code, DENIED);
      }
    }
  });

  // ===================================================================
  group('Vocal WhatsApp : vingt vocaux par numéro et par 24 heures');
  // ===================================================================

  for (const fn of ['whatsapp_take_voice_quota(text)', 'whatsapp_purge_pending()']) {
    const priv = await client.query(
      `select has_function_privilege('anon', $1, 'execute') as anon,
              has_function_privilege('authenticated', $1, 'execute') as auth,
              has_function_privilege('service_role', $1, 'execute') as service`,
      [`public.${fn}`],
    );
    const p = priv.rows[0];
    check(`${fn} : ni anon ni authenticated`, !p.anon && !p.auth, JSON.stringify(p));
    check(`${fn} : exécutable par service_role`, p.service === true);
  }

  await asUser(client, ids.aManager, async () => {
    const code = await expectDenied(client, 'select public.whatsapp_take_voice_quota($1)', [QUOTA_HASH]);
    expectEqual('un membre ne prend pas de quota', code, DENIED);
  });
  await asAnon(client, async () => {
    const code = await expectDenied(client, 'select public.whatsapp_take_voice_quota($1)', [QUOTA_HASH]);
    expectEqual('anon ne prend pas de quota', code, DENIED);
  });

  await asService(client, async () => {
    let accepted = 0;
    for (let i = 0; i < 20; i++) {
      if ((await takeQuota(client, QUOTA_HASH)) === true) accepted++;
    }
    expectEqual('les vingt premiers vocaux passent', accepted, 20);
    expectEqual('le vingt-et-unième est refusé', await takeQuota(client, QUOTA_HASH), false);
    expectEqual('le refus ne se compte pas', await takeQuota(client, QUOTA_HASH), false);
    expectEqual('un autre numéro n’est pas touché', await takeQuota(client, OTHER_HASH), true);
  });

  const counted = await client.query(
    'select count(*)::int as n from public.whatsapp_voice_usage where phone_hash = $1',
    [QUOTA_HASH],
  );
  expectEqual('vingt lignes comptées, pas plus', counted.rows[0]?.n, 20);

  // Vingt vocaux d'il y a plus de 24 heures ne comptent plus.
  await client.query(
    `insert into public.whatsapp_voice_usage (phone_hash, used_at)
     select $1, now() - interval '25 hours' from generate_series(1, 20)`,
    [STALE_HASH],
  );
  await asService(client, async () => {
    expectEqual('au-delà de 24 heures, le quota repart', await takeQuota(client, STALE_HASH), true);
  });

  // ===================================================================
  group('Vocal WhatsApp : la purge n’efface que ce qui a expiré');
  // ===================================================================

  await asService(client, async () => {
    await client.query(
      `insert into public.whatsapp_pending_entries
         (id, phone_hash, user_id, organization_id, farm_id, payload, transcript, source, expires_at)
       values
         ($1, $3, $5, $6, $7, '{"eggs": 240}'::jsonb, '240 œufs', 'voice', now() - interval '1 minute'),
         ($2, $4, $5, $6, null, '{"eggs": 120}'::jsonb, '120 œufs', 'text', now() + interval '29 minutes')`,
      [PENDING_EXPIRED, PENDING_ALIVE, hash('5'), hash('6'), ids.aManager, ids.orgA, ids.farmA1],
    );
  });
  await client.query(
    `insert into public.whatsapp_voice_usage (phone_hash, used_at)
     values ($1, now() - interval '25 hours'), ($1, now() - interval '23 hours')`,
    [PURGE_HASH],
  );

  await asService(client, async () => {
    const r = await client.query('select public.whatsapp_purge_pending() as n');
    check('la purge rend le nombre d’attentes effacées', r.rows[0]?.n >= 1, JSON.stringify(r.rows[0]));

    const pending = await client.query(
      'select id from public.whatsapp_pending_entries where id = any($1::uuid[])',
      [[PENDING_EXPIRED, PENDING_ALIVE]],
    );
    const kept = pending.rows.map((x) => x.id);
    check('l’attente expirée est effacée', !kept.includes(PENDING_EXPIRED));
    check('l’attente en cours reste', kept.includes(PENDING_ALIVE));
  });

  const usage = await client.query(
    `select count(*) filter (where used_at <= now() - interval '24 hours')::int as old,
            count(*) filter (where used_at > now() - interval '24 hours')::int as recent
       from public.whatsapp_voice_usage where phone_hash = $1`,
    [PURGE_HASH],
  );
  expectEqual('le comptage de plus de 24 heures est effacé', usage.rows[0]?.old, 0);
  expectEqual('le comptage récent reste', usage.rows[0]?.recent, 1);
  const quotaKept = await client.query(
    'select count(*)::int as n from public.whatsapp_voice_usage where phone_hash = $1',
    [QUOTA_HASH],
  );
  expectEqual('les vocaux du jour d’un autre numéro restent', quotaKept.rows[0]?.n, 20);

  await asUser(client, ids.aManager, async () => {
    const code = await expectDenied(client, 'select public.whatsapp_purge_pending()');
    expectEqual('l’application ne purge pas', code, DENIED);
  });
  await asAnon(client, async () => {
    const code = await expectDenied(client, 'select public.whatsapp_purge_pending()');
    expectEqual('anon ne purge pas', code, DENIED);
  });
}
