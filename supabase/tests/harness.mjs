// Harnais des tests de base de donnees.
//
// Propriete centrale : TOUT se deroule dans une seule transaction, qui est
// annulee a la fin, y compris en cas d'echec. Les tests peuvent donc
// s'executer contre la base reelle sans y laisser la moindre ligne :
// ni organisation de test, ni utilisateur, ni ecriture financiere.
//
// L'usurpation d'identite reproduit exactement ce que fait PostgREST :
// role `authenticated` et claims JWT dans `request.jwt.claims`. Les
// politiques RLS sont donc evaluees dans les memes conditions qu'un appel
// reel de l'application.

import { readFileSync, readdirSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

import pg from 'pg';
import {
  buildConfig,
  explicitDatabaseUrl,
  POOLER_HOSTS,
} from './connect.mjs';

// Un client qui se fige en pleine transaction garde ses verrous jusqu'a ce
// que PostgreSQL le coupe. Le 12 decembre 2026, une passe figee a tenu
// `egg_collections` quarante minutes : plus aucune collecte en production.
const IDLE_IN_TRANSACTION_TIMEOUT = '2min';

async function opened(client) {
  await client.connect();
  await client.query(
    `set idle_in_transaction_session_timeout = '${IDLE_IN_TRANSACTION_TIMEOUT}'`,
  );
  return client;
}

export async function connect() {
  // Une base nommee a la main court-circuite la recherche de pooler :
  // c'est le seul cas ou les tests ne visent pas le projet lie.
  const dediee = explicitDatabaseUrl();
  if (dediee) {
    return opened(new pg.Client(dediee));
  }

  let lastError;
  for (const host of POOLER_HOSTS) {
    const client = new pg.Client({ ...buildConfig(), host });
    try {
      return await opened(client);
    } catch (error) {
      lastError = error;
      try {
        await client.end();
      } catch {
        // Le client n'a jamais ete ouvert : rien a fermer.
      }
    }
  }
  throw lastError;
}

const migrationsDir = join(
  dirname(fileURLToPath(import.meta.url)),
  '..',
  'migrations',
);

// Modes qui bloquent les ecritures (RowExclusive) ou les lectures
// (AccessShare) des autres sessions.
const BLOCKING_MODES = [
  'ShareLock',
  'ShareRowExclusiveLock',
  'ExclusiveLock',
  'AccessExclusiveLock',
];

// Seule une base locale echappe au refus : une SUPABASE_DB_URL qui viserait
// la production ne doit pas le desarmer.
function isLocalDatabase() {
  const named = explicitDatabaseUrl();
  return (
    named !== null &&
    ['localhost', '127.0.0.1', '::1', 'host.docker.internal'].includes(
      named.host,
    )
  );
}

export async function pendingMigrations(client) {
  const applied = await client.query(
    'select version from supabase_migrations.schema_migrations',
  );
  const known = new Set(applied.rows.map((r) => r.version));
  return readdirSync(migrationsDir)
    .filter((name) => name.endsWith('.sql'))
    .sort()
    .filter((name) => !known.has(name.split('_')[0]));
}

/**
 * Joue les migrations en attente dans la transaction ouverte de `client`.
 *
 * Un verrou pris ici tient jusqu'au rollback, donc toute la passe. Sur la
 * production, une table verrouillee cesse de repondre aux clients pendant
 * des minutes : la fonction refuse, sauf base nommee (`SUPABASE_DB_URL`) ou
 * `allowProductionLocks`.
 */
export async function applyPendingMigrations(
  client,
  { allowProductionLocks = false, log = () => {} } = {},
) {
  const pending = await pendingMigrations(client);
  if (pending.length === 0) return pending;

  const existing = await client.query(
    `select c.oid
       from pg_class c
       join pg_namespace n on n.oid = c.relnamespace
      where c.relkind in ('r', 'p', 'v', 'm')
        and n.nspname not in ('pg_catalog', 'information_schema', 'pg_toast')`,
  );

  // Une migration qui attend un verrou fait attendre derriere elle toutes
  // les lectures de la table : mieux vaut echouer vite.
  await client.query(`set local lock_timeout = '5s'`);
  for (const name of pending) {
    log(name);
    await client.query(readFileSync(join(migrationsDir, name), 'utf8'));
  }
  await client.query('reset lock_timeout');

  const locked = await client.query(
    `select distinct l.relation::regclass::text as relation, l.mode
       from pg_locks l
      where l.pid = pg_backend_pid()
        and l.granted
        and l.mode = any($1)
        and l.relation = any($2::oid[])
      order by 1, 2`,
    [BLOCKING_MODES, existing.rows.map((r) => r.oid)],
  );

  if (locked.rowCount > 0 && !isLocalDatabase()) {
    const list = locked.rows
      .map((r) => `  ${r.relation} (${r.mode})`)
      .join('\n');
    if (!allowProductionLocks) {
      const error = new Error(
        'Les migrations en attente verrouillent des tables de PRODUCTION ' +
          'pour toute la duree de la passe :\n' +
          list +
          '\nLancer la passe contre la pile locale (SUPABASE_DB_URL), ou ' +
          'ajouter --verrouiller-la-production en sachant que ces tables ' +
          'ne repondront plus aux clients jusqu a la fin.',
      );
      error.code = 'VERROU';
      throw error;
    }
    console.warn(
      `\nATTENTION : tables de production verrouillees jusqu a la fin de la passe :\n${list}\n`,
    );
  }
  return pending;
}

/**
 * Execute `fn` avec l'identite de l'utilisateur donne, exactement comme
 * PostgREST le ferait, puis revient au role de session.
 */
export async function asUser(client, userId, fn) {
  await client.query('savepoint impersonation');
  try {
    await client.query(
      `select set_config('request.jwt.claims',
                         json_build_object('sub', $1::text,
                                           'role', 'authenticated')::text,
                         true)`,
      [userId],
    );
    await client.query('set local role authenticated');
    return await fn();
  } catch (error) {
    // Sans ce retour au point de sauvegarde, la transaction reste avortee
    // et le `finally` echoue a son tour : l'erreur d'origine disparait
    // derriere un 25P02 qui ne dit rien de la cause.
    await client.query('rollback to savepoint impersonation');
    throw error;
  } finally {
    await client.query('reset role');
    await client.query(`select set_config('request.jwt.claims', null, true)`);
    await client.query('release savepoint impersonation');
  }
}

/** Comme `asUser`, mais pour un visiteur non authentifie. */
export async function asAnon(client, fn) {
  await client.query('savepoint impersonation');
  try {
    await client.query(
      `select set_config('request.jwt.claims',
                         json_build_object('role', 'anon')::text, true)`,
    );
    await client.query('set local role anon');
    return await fn();
  } catch (error) {
    await client.query('rollback to savepoint impersonation');
    throw error;
  } finally {
    await client.query('reset role');
    await client.query(`select set_config('request.jwt.claims', null, true)`);
    await client.query('release savepoint impersonation');
  }
}

/**
 * Execute une requete dont on ATTEND le rejet.
 *
 * Retourne le SQLSTATE. Un succes est une erreur de test : c'est le cas
 * le plus dangereux, celui ou une donnee est atteinte alors qu'elle
 * devrait etre inaccessible.
 */
export async function expectDenied(client, sql, params = []) {
  await client.query('savepoint attempt');
  try {
    await client.query(sql, params);
    await client.query('rollback to savepoint attempt');
    return null;
  } catch (error) {
    await client.query('rollback to savepoint attempt');
    return error.code;
  } finally {
    await client.query('release savepoint attempt');
  }
}

/** Nombre de lignes visibles par la requete donnee. */
export async function countRows(client, sql, params = []) {
  const result = await client.query(sql, params);
  return result.rowCount;
}

// ---------------------------------------------------------------------
// Comptabilite des tests
// ---------------------------------------------------------------------

const results = [];
let currentGroup = 'general';

export function group(name) {
  currentGroup = name;
  results.push({ group: name, heading: true });
}

export function check(description, passed, detail = '') {
  results.push({ group: currentGroup, description, passed, detail });
}

export function expectEqual(description, actual, expected) {
  check(
    description,
    actual === expected,
    actual === expected ? '' : `attendu ${expected}, obtenu ${actual}`,
  );
}

export function report() {
  const RED = '\x1b[31m';
  const GREEN = '\x1b[32m';
  const DIM = '\x1b[2m';
  const RESET = '\x1b[0m';

  let passed = 0;
  let failed = 0;

  for (const row of results) {
    if (row.heading) {
      console.log(`\n${DIM}── ${row.group} ${'─'.repeat(Math.max(0, 62 - row.group.length))}${RESET}`);
      continue;
    }
    if (row.passed) {
      passed += 1;
      console.log(`  ${GREEN}ok${RESET}   ${row.description}`);
    } else {
      failed += 1;
      console.log(`  ${RED}ECHEC${RESET} ${row.description}`);
      if (row.detail) console.log(`         ${RED}${row.detail}${RESET}`);
    }
  }

  console.log(
    `\n${passed} verifications reussies, ${failed} echouees, ` +
      `${passed + failed} au total.`,
  );
  return failed;
}

/// Repart de zero.
///
/// POUR LE CONTROLE DE MUTATION, et pour lui seul. Il rejoue la suite une
/// fois par faille injectee ; sans remise a zero, les echecs s'accumulent
/// et la faille numero deux herite du decompte de la faille numero un.
/// Une mutation NON detectee passerait alors pour detectee, le
/// controleur cesserait de controler, en silence.
export function reset() {
  results.length = 0;
  currentGroup = 'general';
}
