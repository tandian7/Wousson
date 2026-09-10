// Justificatifs : bucket prive et cloisonne par organisation.
//
// La table `attachments` ne contient que le chemin. La vraie fuite serait
// dans `storage.objects`, hors des tables metier classiques : ces controles
// exercent donc les policies du bucket avec les memes claims que PostgREST.

import { asUser, check, expectEqual, group } from './harness.mjs';
import { ids } from './fixtures.mjs';

const bucket = 'justificatifs';
const ownPath = `${ids.orgA}/expenses/${ids.expenseA1}/recu.jpg`;
const foreignPath = `${ids.orgB}/expenses/${ids.expenseA1}/intrusion.jpg`;

async function attempt(client, sql, params = []) {
  await client.query('savepoint storage_attempt');
  try {
    const result = await client.query(sql, params);
    await client.query('rollback to savepoint storage_attempt');
    return { ok: true, rowCount: result.rowCount };
  } catch (error) {
    await client.query('rollback to savepoint storage_attempt');
    return { ok: false, rowCount: 0, code: error.code };
  } finally {
    await client.query('release savepoint storage_attempt');
  }
}

export async function run(client) {
  group('Justificatifs Storage : bucket prive et cloisonne');

  // Le gestionnaire tient les comptes : il est le seul qui depose une
  // piece. Le chemin commence par l'UUID de l'organisation, que la policy
  // controle ; le nom du fichier n'a donc aucun pouvoir d'autorisation.
  await asUser(client, ids.aOperator, async () => {
    const upload = await attempt(
      client,
      `insert into storage.objects (bucket_id, name, owner_id)
       values ($1, $2, $3)`,
      [bucket, ownPath, ids.aOperator],
    );
    check(
      'le gestionnaire depose un justificatif sous son organisation',
      upload.ok,
      `refuse avec ${upload.code}`,
    );

    const intrusion = await attempt(
      client,
      `insert into storage.objects (bucket_id, name, owner_id)
       values ($1, $2, $3)`,
      [bucket, foreignPath, ids.aOperator],
    );
    check(
      'le gestionnaire ne depose pas dans l organisation voisine',
      !intrusion.ok,
      `insertion acceptee, ${intrusion.rowCount} ligne(s)`,
    );
  });

  // La ligne est posee hors usurpation pour que les lectures testent
  // seulement leur policy. Le fichier ne quitte jamais la transaction de
  // test, comme toutes les fixtures.
  await client.query(
    `insert into storage.objects (bucket_id, name, owner_id)
     values ($1, $2, $3)`,
    [bucket, ownPath, ids.aOperator],
  );

  await asUser(client, ids.aManager, async () => {
    const result = await client.query(
      `select count(*)::int as n from storage.objects
       where bucket_id = $1 and name = $2`,
      [bucket, ownPath],
    );
    expectEqual(
      'le responsable lit le justificatif de son organisation',
      result.rows[0].n,
      1,
    );
  });

  // L'agent terrain etait le temoin de refus : aucun acces aux finances.
  // Il n'existe plus (ADR-020) ; ce qui ferme encore la porte a un membre
  // de l'organisation est son statut, pas son role.
  await asUser(client, ids.aSuspended, async () => {
    const result = await client.query(
      `select count(*)::int as n from storage.objects
       where bucket_id = $1 and name = $2`,
      [bucket, ownPath],
    );
    expectEqual(
      'un membre suspendu ne lit aucun justificatif financier',
      result.rows[0].n,
      0,
    );
  });

  await asUser(client, ids.bManager, async () => {
    const result = await client.query(
      `select count(*)::int as n from storage.objects
       where bucket_id = $1 and name = $2`,
      [bucket, ownPath],
    );
    expectEqual(
      'un autre client ne lit aucun justificatif voisin',
      result.rows[0].n,
      0,
    );
  });
}
