// La relance part du téléphone (ADR-050).
//
// Chaque cas pose ses lignes et les annule. Les ventes sont de type `other`,
// sans règlement : leur prix entier reste dû.

import { asUser, check, expectEqual, group } from './harness.mjs';
import { ids } from './fixtures.mjs';

async function essai(client, sql, params = []) {
  await client.query('savepoint relance');
  try {
    const result = await client.query(sql, params);
    await client.query('release savepoint relance');
    return { ok: true, count: result.rowCount, rows: result.rows };
  } catch (error) {
    await client.query('rollback to savepoint relance');
    await client.query('release savepoint relance');
    return { ok: false, count: 0, code: error.code, message: error.message };
  }
}

async function puisAnnuler(client, fn) {
  await client.query('savepoint parenthese');
  try {
    return await fn();
  } finally {
    await client.query('rollback to savepoint parenthese');
    await client.query('release savepoint parenthese');
  }
}

async function fiche(client, nom, phone = '+224622000101') {
  const { rows } = await client.query(
    `insert into public.contacts (organization_id, name, phone, operation_id)
     values ($1, $2, $3, gen_random_uuid()) returning id`,
    [ids.orgA, nom, phone],
  );
  return rows[0].id;
}

async function vente(client, contact, { ferme = ids.farmA1, prix = 100000 } = {}) {
  await client.query(
    `insert into public.sales
       (organization_id, farm_id, sale_type, quantity, unit, unit_price,
        currency, status, occurred_on, contact_id, operation_id)
     values ($1, $2, 'other', 1, 'unite', $3, 'GNF', 'confirmed',
             date '2026-10-05', $4, gen_random_uuid())`,
    [ids.orgA, ferme, prix, contact],
  );
}

const relancer = (client, contact, { canal = 'whatsapp', operation = null } = {}) =>
  essai(
    client,
    `select * from public.record_receivable_reminder($1, $2, coalesce($3::uuid, gen_random_uuid()))`,
    [contact, canal, operation],
  );

async function retirerBlocs(client, userId, blocs) {
  await client.query(
    `update public.organization_members
        set duties = array(select d from unnest(duties) d
                            where d::text <> all ($3::text[]))
      where organization_id = $1 and user_id = $2`,
    [ids.orgA, userId, blocs],
  );
}

export async function run(client) {
  // ===================================================================
  group('Relance : qui relance');
  // ===================================================================

  await puisAnnuler(client, async () => {
    const id = await fiche(client, 'Boutique Kaba');
    await vente(client, id);

    const gestionnaire = await asUser(client, ids.aOperator, () => relancer(client, id));
    check('le gestionnaire au bloc Ventes relance', gestionnaire.ok, gestionnaire.message);

    const responsable = await asUser(client, ids.aManager, () => relancer(client, id));
    check('le responsable relance sans bloc', responsable.ok, responsable.message);

    await retirerBlocs(client, ids.aOperator2, ['sales']);
    const sansBloc = await asUser(client, ids.aOperator2, () => relancer(client, id));
    expectEqual('un gestionnaire sans bloc Ventes est refusé', sansBloc.code, '42501');

    const etranger = await asUser(client, ids.bManager, () => relancer(client, id));
    expectEqual('un membre d’une autre organisation est refusé', etranger.code, '42501');

    const lu = await asUser(client, ids.bManager, () =>
      essai(client, 'select 1 from public.receivable_reminders where contact_id = $1', [id]),
    );
    expectEqual('il ne lit pas les relances', lu.count, 0);

    const luA = await asUser(client, ids.aOperator2, () =>
      essai(client, 'select 1 from public.receivable_reminders where contact_id = $1', [id]),
    );
    expectEqual('un membre de l’organisation les lit, bloc ou non', luA.count, 2);
  });

  // ===================================================================
  group('Relance : le montant vient du serveur');
  // ===================================================================

  await puisAnnuler(client, async () => {
    const id = await fiche(client, 'Mamadou Diallo');
    await vente(client, id, { prix: 100000 });
    await vente(client, id, { prix: 40000 });
    await vente(client, id, { ferme: ids.farmA2, prix: 50000 });

    const gestionnaire = await asUser(client, ids.aOperator, () => relancer(client, id));
    expectEqual(
      'le gestionnaire ne réclame que ses fermes',
      Number(gestionnaire.rows?.[0]?.outstanding_amount),
      140000,
    );

    const responsable = await asUser(client, ids.aManager, () => relancer(client, id));
    expectEqual(
      'le responsable réclame toute l’organisation',
      Number(responsable.rows?.[0]?.outstanding_amount),
      190000,
    );

    const { rows: [{ attendu }] } = await client.query(
      `select sum(outstanding_amount) as attendu from public.sale_balances
       where contact_id = $1`,
      [id],
    );
    expectEqual('le total égale celui de sale_balances', Number(attendu), 190000);
  });

  await puisAnnuler(client, async () => {
    const quitte = await fiche(client, 'Client à jour');
    const r = await asUser(client, ids.aOperator, () => relancer(client, quitte));
    expectEqual('un client qui ne doit rien ne se relance pas', r.code, '22023');

    const sansNumero = await fiche(client, 'Sans numéro', null);
    await vente(client, sansNumero);
    const s = await asUser(client, ids.aOperator, () => relancer(client, sansNumero));
    expectEqual('une fiche sans téléphone ne se relance pas', s.code, '22023');

    const id = await fiche(client, 'Canal inconnu');
    await vente(client, id);
    const c = await asUser(client, ids.aOperator, () => relancer(client, id, { canal: 'email' }));
    expectEqual('un canal inconnu est refusé', c.code, '23514');
  });

  // ===================================================================
  group('Relance : rejeu et immuabilité');
  // ===================================================================

  await puisAnnuler(client, async () => {
    const id = await fiche(client, 'Aïssatou Condé');
    await vente(client, id);
    const { rows: [{ op }] } = await client.query('select gen_random_uuid() as op');

    const premier = await asUser(client, ids.aOperator, () => relancer(client, id, { operation: op }));
    const second = await asUser(client, ids.aOperator, () => relancer(client, id, { operation: op }));
    check('le rejeu aboutit', second.ok, second.message);
    expectEqual('le rejeu rend la même relance', second.rows?.[0]?.id, premier.rows?.[0]?.id);

    const { rows: [{ n }] } = await client.query(
      'select count(*)::int as n from public.receivable_reminders where contact_id = $1',
      [id],
    );
    expectEqual('une seule ligne est écrite', n, 1);

    const direct = await asUser(client, ids.aManager, () =>
      essai(
        client,
        `insert into public.receivable_reminders
           (organization_id, contact_id, channel, outstanding_amount, currency, operation_id)
         values ($1, $2, 'sms', 1, 'GNF', gen_random_uuid())`,
        [ids.orgA, id],
      ),
    );
    expectEqual('personne n’insère un montant à la main', direct.code, '42501');

    const modifiee = await asUser(client, ids.aManager, () =>
      essai(client, 'update public.receivable_reminders set outstanding_amount = 1 where contact_id = $1', [id]),
    );
    expectEqual('une relance ne se modifie pas', modifiee.code, '42501');

    const effacee = await asUser(client, ids.aManager, () =>
      essai(client, 'delete from public.receivable_reminders where contact_id = $1', [id]),
    );
    expectEqual('une relance ne s’efface pas', effacee.code, '42501');
  });

  // ===================================================================
  group('Relance : la fusion emporte les relances');
  // ===================================================================

  await puisAnnuler(client, async () => {
    const garde = await fiche(client, 'Mamadou D.');
    const absorbe = await fiche(client, 'Mamadou Diallo', '+224622000102');
    await vente(client, absorbe);
    await asUser(client, ids.aOperator, () => relancer(client, absorbe));

    const fusion = await asUser(client, ids.aManager, () =>
      essai(client, 'select public.merge_contacts($1, $2)', [garde, absorbe]),
    );
    check('la fusion d’un client relancé aboutit', fusion.ok, fusion.message);

    const { rows: [{ n }] } = await client.query(
      'select count(*)::int as n from public.receivable_reminders where contact_id = $1',
      [garde],
    );
    expectEqual('la relance suit la fiche conservée', n, 1);
  });
}
