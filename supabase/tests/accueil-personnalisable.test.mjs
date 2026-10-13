// L'accueil se compose, et le choix suit le compte (ADR-035).
//
// Une preference d'affichage, mais rangee dans une table : elle doit rester
// a son proprietaire, et ne rien accepter d'autre qu'une liste de cartes.

import { asUser, check, expectEqual, group } from './harness.mjs';
import { ids } from './fixtures.mjs';

async function tenter(client, sql, params = []) {
  await client.query('savepoint h');
  try {
    const r = await client.query(sql, params);
    await client.query('release savepoint h');
    return { ok: true, rows: r.rows };
  } catch (error) {
    await client.query('rollback to savepoint h');
    await client.query('release savepoint h');
    return { ok: false, code: error.code, message: error.message };
  }
}

const enregistrer = (client, order, hidden) =>
  tenter(client, 'select public.set_home_layout($1::text[], $2::text[])', [
    order,
    hidden,
  ]);

export async function run(client) {
  // ===================================================================
  group('Le responsable enregistre son accueil');
  // ===================================================================

  await asUser(client, ids.aManager, async () => {
    const premier = await enregistrer(
      client,
      ['margin', 'eggs', 'laying'],
      ['activity'],
    );
    check('une disposition s enregistre', premier.ok, premier.code ?? '');

    // REJOUER NE DOUBLE RIEN : la cle est l'utilisateur et l'organisation.
    const second = await enregistrer(client, ['eggs', 'margin'], []);
    check('une seconde disposition remplace la premiere', second.ok, second.code ?? '');

    const lignes = await client.query(
      'select card_order, hidden_cards, organization_id from public.home_layouts',
    );
    expectEqual('une seule ligne', lignes.rows.length, 1);
    expectEqual('dans son organisation', lignes.rows[0]?.organization_id, ids.orgA);
    expectEqual(
      'avec le dernier ordre choisi',
      JSON.stringify(lignes.rows[0]?.card_order),
      JSON.stringify(['eggs', 'margin']),
    );

    const inconnue = await enregistrer(client, ['eggs', 'DROP TABLE'], []);
    check(
      'un nom de carte qui n en est pas un : refuse',
      !inconnue.ok && inconnue.code === '22023',
      inconnue.code ?? 'ACCEPTE',
    );

    const double = await enregistrer(client, ['eggs', 'eggs'], []);
    check(
      'une carte repetee : refusee',
      !double.ok && double.code === '22023',
      double.code ?? 'ACCEPTE',
    );

    const direct = await tenter(
      client,
      `insert into public.home_layouts (user_id, organization_id, card_order)
       values ($1, $2, '{eggs}')`,
      [ids.aManager, ids.orgA],
    );
    check(
      'l ecriture directe dans la table : refusee',
      !direct.ok && direct.code === '42501',
      direct.code ?? 'ACCEPTE',
    );
  });

  // ===================================================================
  group('Chacun ne lit que son accueil');
  // ===================================================================

  await asUser(client, ids.aOperator2, async () => {
    const r = await client.query('select count(*)::int n from public.home_layouts');
    expectEqual('un autre membre ne lit pas la disposition du responsable', r.rows[0].n, 0);
  });

  await asUser(client, ids.bManager, async () => {
    const r = await client.query('select count(*)::int n from public.home_layouts');
    expectEqual('une autre organisation non plus', r.rows[0].n, 0);
  });
}
