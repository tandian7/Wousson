// Le carnet des partenaires (ADR-049).
//
// Chaque cas pose ses propres lignes et les annule. Les ventes sont de type
// `other` : ni stock d'oeufs (ADR-046) ni reforme (ADR-044) n'interferent.

import { asUser, check, expectEqual, group } from './harness.mjs';
import { ids } from './fixtures.mjs';

async function essai(client, sql, params = []) {
  await client.query('savepoint carnet');
  try {
    const result = await client.query(sql, params);
    await client.query('release savepoint carnet');
    return { ok: true, count: result.rowCount, rows: result.rows };
  } catch (error) {
    await client.query('rollback to savepoint carnet');
    await client.query('release savepoint carnet');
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

const creerFiche = (client, nom, { phone = null, org = ids.orgA, client_ = true, fournisseur = false } = {}) =>
  essai(
    client,
    `insert into public.contacts
       (organization_id, name, phone, is_customer, is_supplier, operation_id)
     values ($1, $2, $3, $4, $5, gen_random_uuid())
     returning id`,
    [org, nom, phone, client_, fournisseur],
  );

async function fiche(client, nom, options) {
  const r = await creerFiche(client, nom, options);
  if (!r.ok) throw new Error(`fiche ${nom} : ${r.message}`);
  return r.rows[0].id;
}

async function vente(client, { jour = '2026-10-05', nom = null, contact = null, prix = 100000 } = {}) {
  const r = await client.query(
    `insert into public.sales
       (organization_id, farm_id, sale_type, quantity, unit, unit_price,
        currency, status, occurred_on, customer_name, contact_id, operation_id)
     values ($1, $2, 'other', 1, 'unite', $3, 'GNF', 'confirmed', $4, $5, $6,
             gen_random_uuid())
     returning id`,
    [ids.orgA, ids.farmA1, prix, jour, nom, contact],
  );
  return r.rows[0].id;
}

async function depense(client, { jour = '2026-10-05', contact = null } = {}) {
  const r = await client.query(
    `insert into public.expenses
       (organization_id, farm_id, category, amount, currency, status,
        incurred_on, contact_id, operation_id)
     values ($1, $2, 'health', 50000, 'GNF', 'confirmed', $3, $4,
             gen_random_uuid())
     returning id`,
    [ids.orgA, ids.farmA1, jour, contact],
  );
  return r.rows[0].id;
}

const recordSale = (client, { operation, contact = null, nom = null, paye = 0, prix = 100000 }) =>
  essai(
    client,
    `select public.record_sale(
       p_farm_id        => $1,
       p_sale_type      => 'other',
       p_quantity       => 2,
       p_unit           => 'unite',
       p_unit_price     => $2,
       p_occurred_on    => date '2026-10-06',
       p_operation_id   => $3,
       p_contact_id     => $4,
       p_customer_name  => $5,
       p_paid_amount    => $6,
       p_payment_method => 'cash') as r`,
    [ids.farmA1, prix, operation, contact, nom, paye],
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
  group('Carnet : qui cree et qui lit une fiche');
  // ===================================================================

  await puisAnnuler(client, async () => {
    const r = await asUser(client, ids.aOperator, () =>
      creerFiche(client, 'Boutique Kaba', { phone: '+224622000001' }),
    );
    check('le gestionnaire cree une fiche', r.ok, r.message);
    const id = r.rows?.[0]?.id;

    await asUser(client, ids.aManager, async () => {
      const lue = await client.query('select 1 from public.contacts where id = $1', [id]);
      expectEqual('le responsable la lit', lue.rowCount, 1);
      const cree = await creerFiche(client, 'Sans bloc');
      check('sans bloc, le responsable n en cree pas', !cree.ok);
    });

    await asUser(client, ids.bManager, async () => {
      const lue = await client.query('select 1 from public.contacts where id = $1', [id]);
      expectEqual('une autre organisation ne la lit pas', lue.rowCount, 0);
    });

    await retirerBlocs(client, ids.aOperator2, ['sales', 'expenses']);
    const sans = await asUser(client, ids.aOperator2, () => creerFiche(client, 'Rien'));
    check('sans les blocs Ventes et Depenses, pas de fiche', !sans.ok);

    await client.query(
      `update public.organization_members
          set duties = array['expenses']::public.member_duty[]
        where organization_id = $1 and user_id = $2`,
      [ids.orgA, ids.aOperator2],
    );
    const fournisseur = await asUser(client, ids.aOperator2, () =>
      creerFiche(client, 'Provenderie', { client_: false, fournisseur: true }),
    );
    check('le bloc Depenses suffit', fournisseur.ok, fournisseur.message);
  });

  // ===================================================================
  group('Carnet : le telephone est international');
  // ===================================================================

  await puisAnnuler(client, async () => {
    const local = await creerFiche(client, 'Local', { phone: '622 00 00 00' });
    check('un numero sans indicatif est refuse', !local.ok);
    const lettres = await creerFiche(client, 'Lettres', { phone: '+224abc' });
    check('un numero avec des lettres est refuse', !lettres.ok);
    const bon = await creerFiche(client, 'Bon', { phone: '+224622000002' });
    check('un numero international passe', bon.ok, bon.message);
    const sansRole = await essai(
      client,
      `insert into public.contacts
         (organization_id, name, is_customer, is_supplier, operation_id)
       values ($1, 'Ni l un ni l autre', false, false, gen_random_uuid())`,
      [ids.orgA],
    );
    check('une fiche est cliente ou fournisseuse', !sansRole.ok);
  });

  // ===================================================================
  group('Carnet : une vente a credit nomme son client');
  // ===================================================================

  await puisAnnuler(client, async () => {
    const kaba = await fiche(client, 'Boutique Kaba', { phone: '+224622000003' });

    const credit = await asUser(client, ids.aOperator, () =>
      recordSale(client, { operation: 'c0000000-0000-4000-8000-000000000a01', nom: 'Passant' }),
    );
    check('a credit sans fiche, la vente est refusee', !credit.ok);
    check('le refus le dit en francais', /fiche/.test(credit.message ?? ''), credit.message);

    const nomme = await asUser(client, ids.aOperator, () =>
      recordSale(client, {
        operation: 'c0000000-0000-4000-8000-000000000a02',
        contact: kaba,
        nom: 'Autre nom tape',
        paye: 50000,
      }),
    );
    check('a credit avec une fiche, la vente passe', nomme.ok, nomme.message);
    const saleId = nomme.rows?.[0]?.r?.sale_id;
    const ecrite = await client.query(
      `select customer_name, customer_phone, contact_id from public.sales where id = $1`,
      [saleId],
    );
    expectEqual('la vente copie le nom de la fiche', ecrite.rows[0]?.customer_name, 'Boutique Kaba');
    expectEqual('et son telephone', ecrite.rows[0]?.customer_phone, '+224622000003');
    const regle = await client.query(
      `select coalesce(sum(amount), 0)::numeric as n from public.payments where sale_id = $1`,
      [saleId],
    );
    expectEqual('le reglement est ecrit avec elle', Number(regle.rows[0].n), 50000);

    const comptant = await asUser(client, ids.aOperator, () =>
      recordSale(client, {
        operation: 'c0000000-0000-4000-8000-000000000a03',
        nom: 'Passant',
        paye: 200000,
      }),
    );
    check('payee en totalite, la fiche est facultative', comptant.ok, comptant.message);

    const rejeu = await asUser(client, ids.aOperator, () =>
      recordSale(client, {
        operation: 'c0000000-0000-4000-8000-000000000a03',
        nom: 'Passant',
        paye: 200000,
      }),
    );
    expectEqual(
      'un rejeu rend la meme vente',
      rejeu.rows?.[0]?.r?.sale_id,
      comptant.rows?.[0]?.r?.sale_id,
    );
    const combien = await client.query(
      `select count(*)::int as n from public.sales where operation_id = $1`,
      ['c0000000-0000-4000-8000-000000000a03'],
    );
    expectEqual('sans en ecrire une seconde', combien.rows[0].n, 1);

    const trop = await asUser(client, ids.aOperator, () =>
      recordSale(client, {
        operation: 'c0000000-0000-4000-8000-000000000a04',
        contact: kaba,
        paye: 999999,
      }),
    );
    check('un reglement au-dela du total est refuse', !trop.ok);
    const rien = await client.query(
      `select count(*)::int as n from public.sales where operation_id = $1`,
      ['c0000000-0000-4000-8000-000000000a04'],
    );
    expectEqual('et la vente ne reste pas seule', rien.rows[0].n, 0);

    const voisine = await fiche(client, 'Chez Beta', { org: ids.orgB });
    const croisee = await asUser(client, ids.aOperator, () =>
      recordSale(client, {
        operation: 'c0000000-0000-4000-8000-000000000a05',
        contact: voisine,
      }),
    );
    check('une fiche d une autre organisation est refusee', !croisee.ok);

    await retirerBlocs(client, ids.aOperator2, ['sales']);
    const sansBloc = await asUser(client, ids.aOperator2, () =>
      recordSale(client, {
        operation: 'c0000000-0000-4000-8000-000000000a06',
        paye: 200000,
      }),
    );
    check('sans le bloc Ventes, record_sale refuse', !sansBloc.ok);
  });

  // ===================================================================
  group('Carnet : rattacher se fait meme mois clos');
  // ===================================================================

  await puisAnnuler(client, async () => {
    const kaba = await fiche(client, 'Boutique Kaba');
    const s = await vente(client, { jour: '2025-03-10', nom: 'Kaba' });
    const e = await depense(client, { jour: '2025-03-11' });
    await client.query(
      `insert into public.period_closures (organization_id, farm_id, period_month)
       values ($1, $2, date '2025-03-01')`,
      [ids.orgA, ids.farmA1],
    );

    const lien = await asUser(client, ids.aOperator, () =>
      essai(client, 'update public.sales set contact_id = $1 where id = $2', [kaba, s]),
    );
    check('une vente d un mois clos se rattache', lien.ok && lien.count === 1, lien.message);

    const prix = await asUser(client, ids.aOperator, () =>
      essai(client, 'update public.sales set unit_price = 1 where id = $1', [s]),
    );
    check('son montant, lui, reste fige', !prix.ok);

    const mixte = await asUser(client, ids.aOperator, () =>
      essai(
        client,
        'update public.sales set contact_id = null, unit_price = 2 where id = $1',
        [s],
      ),
    );
    check('rattacher ne fait pas passer un autre changement', !mixte.ok);

    const lienDepense = await asUser(client, ids.aOperator, () =>
      essai(client, 'update public.expenses set contact_id = $1 where id = $2', [kaba, e]),
    );
    check('une depense d un mois clos se rattache', lienDepense.ok && lienDepense.count === 1, lienDepense.message);

    const trace = await client.query(
      `select 1 from public.audit_log
        where entity_type = 'sales' and entity_id = $1 and action = 'update'`,
      [s],
    );
    check('le rattachement est au journal', trace.rowCount >= 1);
  });

  // ===================================================================
  group('Carnet : la fiche reprend les ventes de son nom');
  // ===================================================================

  await puisAnnuler(client, async () => {
    const a = await vente(client, { nom: ' Boutique  Kaba ' });
    const b = await vente(client, { nom: 'boutique kaba' });
    const c = await vente(client, { nom: 'Boutique Kaba 2' });
    const kaba = await fiche(client, 'Boutique Kaba');

    const r = await asUser(client, ids.aOperator, () =>
      essai(client, 'select public.attach_sales_by_name($1, $2) as n', [kaba, 'Boutique Kaba']),
    );
    check('le rattachement par nom passe', r.ok, r.message);
    expectEqual('deux ventes de ce nom', r.rows?.[0]?.n, 2);

    const liees = await client.query(
      'select id from public.sales where contact_id = $1 order by id',
      [kaba],
    );
    expectEqual('ce sont bien elles', liees.rows.map((x) => x.id).sort().join(), [a, b].sort().join());
    const autre = await client.query('select contact_id from public.sales where id = $1', [c]);
    expectEqual('un nom approchant ne bouge pas', autre.rows[0].contact_id, null);
  });

  // ===================================================================
  group('Carnet : fusionner deux fiches');
  // ===================================================================

  await puisAnnuler(client, async () => {
    const garde = await fiche(client, 'Mamadou Diallo', { phone: '+224622000004' });
    const absorbe = await fiche(client, 'Mamadou D.', { client_: false, fournisseur: true });
    const v1 = await vente(client, { contact: absorbe, jour: '2025-03-10' });
    const v2 = await vente(client, { contact: absorbe });
    const d1 = await depense(client, { contact: absorbe });
    await client.query(
      `insert into public.period_closures (organization_id, farm_id, period_month)
       values ($1, $2, date '2025-03-01')`,
      [ids.orgA, ids.farmA1],
    );

    const gestionnaire = await asUser(client, ids.aOperator, () =>
      essai(client, 'select public.merge_contacts($1, $2)', [garde, absorbe]),
    );
    check('un gestionnaire ne fusionne pas', !gestionnaire.ok);

    const r = await asUser(client, ids.aManager, () =>
      essai(client, 'select public.merge_contacts($1, $2)', [garde, absorbe]),
    );
    check('le responsable fusionne, mois clos compris', r.ok, r.message);

    const ventes = await client.query(
      'select count(*)::int as n from public.sales where id = any($1) and contact_id = $2',
      [[v1, v2], garde],
    );
    expectEqual('les ventes passent a la fiche conservee', ventes.rows[0].n, 2);
    const dep = await client.query('select contact_id from public.expenses where id = $1', [d1]);
    expectEqual('la depense aussi', dep.rows[0].contact_id, garde);
    const partie = await client.query('select 1 from public.contacts where id = $1', [absorbe]);
    expectEqual('la fiche absorbee disparait', partie.rowCount, 0);
    const roles = await client.query(
      'select is_customer, is_supplier from public.contacts where id = $1',
      [garde],
    );
    check('la fiche conservee reunit les roles', roles.rows[0].is_customer && roles.rows[0].is_supplier);
    const trace = await client.query(
      `select 1 from public.audit_log
        where entity_type = 'contacts' and entity_id = $1 and action = 'delete'`,
      [absorbe],
    );
    expectEqual('la fusion laisse sa trace', trace.rowCount, 1);

    const voisine = await fiche(client, 'Chez Beta', { org: ids.orgB });
    const croisee = await asUser(client, ids.aManager, () =>
      essai(client, 'select public.merge_contacts($1, $2)', [garde, voisine]),
    );
    check('on ne fusionne pas une fiche d une autre organisation', !croisee.ok);
  });

  // ===================================================================
  group('Carnet : effacer ou archiver');
  // ===================================================================

  await puisAnnuler(client, async () => {
    const vide = await fiche(client, 'Jamais servi');
    const servie = await fiche(client, 'A servi');
    await vente(client, { contact: servie });

    const efface = await asUser(client, ids.aManager, () =>
      essai(client, 'delete from public.contacts where id = $1', [vide]),
    );
    check('une fiche jamais rattachee s efface', efface.ok && efface.count === 1, efface.message);

    const refus = await asUser(client, ids.aManager, () =>
      essai(client, 'delete from public.contacts where id = $1', [servie]),
    );
    check('une fiche rattachee ne s efface pas', !refus.ok || refus.count === 0);

    const parGestionnaire = await asUser(client, ids.aOperator, () =>
      essai(client, 'update public.contacts set archived_at = now() where id = $1', [servie]),
    );
    check('un gestionnaire n archive pas', !parGestionnaire.ok || parGestionnaire.count === 0);

    const archive = await asUser(client, ids.aManager, () =>
      essai(client, 'update public.contacts set archived_at = now() where id = $1', [servie]),
    );
    check('le responsable archive', archive.ok && archive.count === 1, archive.message);

    const renomme = await asUser(client, ids.aOperator, () =>
      essai(client, `update public.contacts set name = 'Servie' where id = $1`, [servie]),
    );
    check('le gestionnaire corrige une fiche', renomme.ok && renomme.count === 1, renomme.message);
  });

  // ===================================================================
  group('Carnet : le reste du de la fiche egale Creances');
  // ===================================================================

  await puisAnnuler(client, async () => {
    const kaba = await fiche(client, 'Boutique Kaba');
    const s1 = await vente(client, { contact: kaba, prix: 300000 });
    await vente(client, { contact: kaba, prix: 200000 });
    await client.query(
      `insert into public.payments
         (organization_id, sale_id, amount, currency, method, paid_on, operation_id)
       values ($1, $2, 120000, 'GNF', 'cash', date '2026-10-07', gen_random_uuid())`,
      [ids.orgA, s1],
    );

    await asUser(client, ids.aManager, async () => {
      const fiche_ = await client.query(
        'select farm_id, outstanding, total_bought from public.contact_summary($1)',
        [kaba],
      );
      const creances = await client.query(
        `select coalesce(sum(outstanding_amount), 0)::numeric as n
           from public.sale_balances where contact_id = $1 and farm_id = $2`,
        [kaba, ids.farmA1],
      );
      const ligne = fiche_.rows.find((r) => r.farm_id === ids.farmA1);
      expectEqual('reste du de la ferme : 380 000', Number(ligne?.outstanding), 380000);
      expectEqual('egal a sale_balances', Number(ligne?.outstanding), Number(creances.rows[0].n));
      expectEqual('total achete : 500 000', Number(ligne?.total_bought), 500000);
    });

    await asUser(client, ids.bManager, async () => {
      const r = await client.query('select * from public.contact_summary($1)', [kaba]);
      expectEqual('une autre organisation ne lit aucun chiffre', r.rowCount, 0);
    });
  });
}
