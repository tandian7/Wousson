// Photos de profil : bucket prive, cloisonne par PERSONNE.
//
// LA DIFFERENCE AVEC LES JUSTIFICATIFS EST TOUT LE SUJET. Ceux-la sont
// cloisonnes par organisation ; un visage appartient a quelqu'un, qui
// l'emporte s'il change d'employeur. Ces controles verifient qu'on ecrit
// sous son seul identifiant, et qu'on ne lit que ce qu'on a le droit de
// reconnaitre : soi, et ceux avec qui on travaille.

import { asUser, check, expectEqual, group } from './harness.mjs';
import { ids } from './fixtures.mjs';

const bucket = 'avatars';
const mine = `${ids.aOperator2}/11111111-1111-4111-8111-111111111111.jpg`;
const colleague = `${ids.aManager}/22222222-2222-4222-8222-222222222222.jpg`;
const stranger = `${ids.bManager}/33333333-3333-4333-8333-333333333333.jpg`;

async function attempt(client, sql, params = []) {
  await client.query('savepoint avatar_attempt');
  try {
    const result = await client.query(sql, params);
    await client.query('rollback to savepoint avatar_attempt');
    return { ok: true, rowCount: result.rowCount };
  } catch (error) {
    await client.query('rollback to savepoint avatar_attempt');
    return { ok: false, rowCount: 0, code: error.code };
  } finally {
    await client.query('release savepoint avatar_attempt');
  }
}

const put = (client, path, owner) =>
  attempt(
    client,
    `insert into storage.objects (bucket_id, name, owner_id)
     values ($1, $2, $3)`,
    [bucket, path, owner],
  );

export async function run(client) {
  group('Avatars : chacun sous son identifiant');

  const config = await client.query(
    'select public, file_size_limit from storage.buckets where id = $1',
    [bucket],
  );
  expectEqual('le bucket existe', config.rowCount, 1);
  expectEqual('il est prive', config.rows[0].public, false);
  check(
    'et borne a deux megaoctets',
    Number(config.rows[0].file_size_limit) === 2097152,
    `${config.rows[0].file_size_limit}`,
  );

  await asUser(client, ids.aOperator2, async () => {
    const sien = await put(client, mine, ids.aOperator2);
    check('on depose sous son propre identifiant', sien.ok, `${sien.code}`);

    // LE PREMIER SEGMENT PORTE L'AUTORISATION. Sans ce refus, n'importe
    // qui remplacerait le portrait de n'importe qui d'autre.
    const usurpation = await put(client, colleague, ids.aOperator2);
    check(
      'on ne depose pas sous celui d un collegue',
      !usurpation.ok,
      `accepte, ${usurpation.rowCount} ligne(s)`,
    );
  });

  // Posees hors usurpation : les lectures ci-dessous n'exercent que leur
  // propre policy.
  await client.query(
    `insert into storage.objects (bucket_id, name, owner_id)
     values ($1, $2, $3), ($1, $4, $5)`,
    [bucket, colleague, ids.aManager, stranger, ids.bManager],
  );

  group('Avatars : qui voit quel visage');

  const visiblePour = async (userId, path) =>
    asUser(client, userId, async () => {
      const r = await client.query(
        'select count(*)::int as n from storage.objects where bucket_id = $1 and name = $2',
        [bucket, path],
      );
      return r.rows[0].n;
    });

  // UNE PHOTO SERT A RECONNAITRE QUELQU'UN DANS UNE LISTE. La reserver a
  // son proprietaire la rendrait inutile : personne ne consulte sa propre
  // photo.
  expectEqual(
    'un collegue de la meme organisation la voit',
    await visiblePour(ids.aOperator2, colleague),
    1,
  );

  // ET LA FRONTIERE TIENT. Un visage n'a pas a devenir lisible par un
  // autre client parce que les deux comptes vivent dans la meme base.
  expectEqual(
    'une autre organisation ne la voit pas',
    await visiblePour(ids.bManager, colleague),
    0,
  );
  expectEqual(
    'et reciproquement',
    await visiblePour(ids.aOperator2, stranger),
    0,
  );

  group('Avatars : retirer son portrait');

  // OUVERT ICI, CONTRAIREMENT AUX JUSTIFICATIFS. Une piece comptable
  // justifie une ecriture et doit survivre ; une photo ne justifie rien,
  // et qui veut retirer son portrait a le droit de le faire disparaitre.
  // `storage.allow_delete_query` est le drapeau que l'API Storage pose
  // elle-meme : un trigger de Supabase refuse toute suppression SQL sans
  // lui, pour eviter les objets orphelins. On le pose donc ici aussi,
  // sinon ce test mesurerait cette garde-la et non notre policy.
  await asUser(client, ids.aManager, async () => {
    await client.query("set local storage.allow_delete_query = 'true'");

    const sien = await attempt(
      client,
      'delete from storage.objects where bucket_id = $1 and name = $2',
      [bucket, colleague],
    );
    check(
      'on retire sa propre photo',
      sien.ok && sien.rowCount === 1,
      `${sien.code ?? sien.rowCount}`,
    );

    const celleDUnAutre = await attempt(
      client,
      'delete from storage.objects where bucket_id = $1 and name = $2',
      [bucket, stranger],
    );
    expectEqual(
      'on ne retire pas celle d un autre',
      celleDUnAutre.rowCount,
      0,
    );
  });
}
