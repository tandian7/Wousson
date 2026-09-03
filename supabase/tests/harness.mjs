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

import pg from 'pg';
import {
  buildConfig,
  explicitDatabaseUrl,
  POOLER_HOSTS,
} from './connect.mjs';

export async function connect() {
  // Une base nommee a la main court-circuite la recherche de pooler :
  // c'est le seul cas ou les tests ne visent pas le projet lie.
  const dediee = explicitDatabaseUrl();
  if (dediee) {
    const client = new pg.Client(dediee);
    await client.connect();
    return client;
  }

  let lastError;
  for (const host of POOLER_HOSTS) {
    const client = new pg.Client({ ...buildConfig(), host });
    try {
      await client.connect();
      return client;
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
/// Une mutation NON detectee passerait alors pour detectee -- le
/// controleur cesserait de controler, en silence.
export function reset() {
  results.length = 0;
  currentGroup = 'general';
}
