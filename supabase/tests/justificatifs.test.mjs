// Le justificatif suit la depense (ADR-048).
//
// Chaque cas pose ses propres lignes et les annule : les suites suivantes
// lisent les fixtures. La depense `expenseA1` porte deja une piece.

import { asUser, check, expectEqual, group } from './harness.mjs';
import { ids } from './fixtures.mjs';

const bucket = 'justificatifs';
const DENIED = '42501';

async function essai(client, sql, params = []) {
  await client.query('savepoint justificatif');
  try {
    const result = await client.query(sql, params);
    await client.query('release savepoint justificatif');
    return { ok: true, count: result.rowCount, rows: result.rows };
  } catch (error) {
    await client.query('rollback to savepoint justificatif');
    await client.query('release savepoint justificatif');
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

let compteur = 0;
const chemin = (expense, org = ids.orgA) =>
  `${org}/expenses/${expense}/${++compteur}-recu.jpg`;

const joindre = (client, expense, path = chemin(expense), org = ids.orgA) =>
  essai(
    client,
    `insert into public.attachments
       (organization_id, expense_id, storage_path, file_name, operation_id)
     values ($1, $2, $3, 'recu.jpg', gen_random_uuid())
     returning id`,
    [org, expense, path],
  );

const retirer = (client, id) =>
  essai(client, 'delete from public.attachments where id = $1', [id]);

const deposer = (client, path, owner) =>
  essai(
    client,
    `insert into storage.objects (bucket_id, name, owner_id)
     values ($1, $2, $3)`,
    [bucket, path, owner],
  );

// L'API Storage pose ce drapeau elle-meme ; sans lui, un trigger de
// Supabase refuse toute suppression SQL, et le test mesurerait cette
// garde-la au lieu de notre policy (voir avatars.test.mjs).
async function effacerFichier(client, path) {
  await client.query("set local storage.allow_delete_query = 'true'");
  return essai(
    client,
    'delete from storage.objects where bucket_id = $1 and name = $2',
    [bucket, path],
  );
}

const existe = async (client, id) =>
  (await client.query('select 1 from public.attachments where id = $1', [id]))
    .rowCount === 1;

async function depense(client, { farm = ids.farmA1, jour = '2026-03-10' } = {}) {
  const r = await client.query(
    `insert into public.expenses
       (organization_id, farm_id, category, amount, currency, status,
        incurred_on, operation_id)
     values ($1, $2, 'health', 150000, 'GNF', 'confirmed', $3,
             gen_random_uuid())
     returning id`,
    [ids.orgA, farm, jour],
  );
  return r.rows[0].id;
}

async function sansBloc(client, userId) {
  await client.query(
    `update public.organization_members
        set duties = array_remove(duties, 'expenses')
      where organization_id = $1 and user_id = $2`,
    [ids.orgA, userId],
  );
}

async function avecBloc(client, userId) {
  await client.query(
    `update public.organization_members
        set duties = array_append(duties, 'expenses')
      where organization_id = $1 and user_id = $2`,
    [ids.orgA, userId],
  );
}

async function cloreMois(client, mois, farm = ids.farmA1) {
  await client.query(
    `insert into public.period_closures
       (organization_id, farm_id, period_month)
     values ($1, $2, $3)`,
    [ids.orgA, farm, mois],
  );
}

async function abonnementEchu(client) {
  await client.query(
    `insert into public.subscriptions
       (organization_id, plan_id, status, current_period_start,
        current_period_end, provider)
     select $1, p.id, 'expired', now() - interval '2 months',
            now() - interval '1 day', 'manual'
       from public.plans p where p.code = 'standard'
     on conflict (organization_id) do update
       set status = excluded.status,
           current_period_end = excluded.current_period_end`,
    [ids.orgA],
  );
}

export async function run(client) {
  // ===================================================================
  group('Justificatifs : le bloc Depenses joint et retire');
  // ===================================================================

  await puisAnnuler(client, async () => {
    const e = await depense(client);
    const path = chemin(e);

    const fichier = await asUser(client, ids.aOperator, () =>
      deposer(client, path, ids.aOperator),
    );
    check('le gestionnaire depose le fichier', fichier.ok, fichier.message);

    const j = await asUser(client, ids.aOperator, () =>
      joindre(client, e, path),
    );
    check('le gestionnaire joint la piece', j.ok, j.message);
    const id = j.rows?.[0]?.id;

    const ajout = await client.query(
      `select actor_user_id, action::text from public.audit_log
        where entity_type = 'attachments' and entity_id = $1`,
      [id],
    );
    expectEqual('l ajout est inscrit au journal', ajout.rowCount, 1);
    expectEqual('par celui qui a joint', ajout.rows[0]?.actor_user_id, ids.aOperator);

    const r = await asUser(client, ids.aOperator, () => retirer(client, id));
    check('le gestionnaire retire la piece', r.ok && r.count === 1, JSON.stringify(r));

    const retrait = await client.query(
      `select before_data from public.audit_log
        where entity_type = 'attachments' and entity_id = $1
          and action = 'delete'`,
      [id],
    );
    expectEqual('le retrait est inscrit au journal', retrait.rowCount, 1);
    expectEqual(
      'le journal garde le chemin du fichier',
      retrait.rows[0]?.before_data?.storage_path,
      path,
    );
  });

  // ===================================================================
  group('Justificatifs : sans le bloc, ni depot ni retrait');
  // ===================================================================

  await puisAnnuler(client, async () => {
    const e = await depense(client);
    const posee = await joindre(client, e);
    await sansBloc(client, ids.aOperator2);

    const fichier = await asUser(client, ids.aOperator2, () =>
      deposer(client, chemin(e), ids.aOperator2),
    );
    check('un gestionnaire sans le bloc ne depose pas de fichier', !fichier.ok);

    const j = await asUser(client, ids.aOperator2, () => joindre(client, e));
    check('il ne joint pas de piece', !j.ok && j.code === DENIED, j.code ?? 'acceptee');

    const r = await asUser(client, ids.aOperator2, () =>
      retirer(client, posee.rows[0].id),
    );
    check(
      'il ne retire pas de piece',
      r.count === 0 && (await existe(client, posee.rows[0].id)),
    );
  });

  // ===================================================================
  group('Justificatifs : le responsable qui porte le bloc depose');
  // ===================================================================

  await puisAnnuler(client, async () => {
    const e = await depense(client);
    const path = chemin(e);

    const sans = await asUser(client, ids.aManager, () =>
      deposer(client, path, ids.aManager),
    );
    check('sans le bloc, le responsable ne depose pas', !sans.ok);

    await avecBloc(client, ids.aManager);
    const fichier = await asUser(client, ids.aManager, () =>
      deposer(client, path, ids.aManager),
    );
    check('avec le bloc, il depose le fichier', fichier.ok, fichier.message);

    const j = await asUser(client, ids.aManager, () => joindre(client, e, path));
    check('et joint la piece', j.ok, j.message);
  });

  // ===================================================================
  group('Justificatifs : la ferme de la depense compte');
  // ===================================================================

  await puisAnnuler(client, async () => {
    // aOperator n'est rattache qu'a la ferme A1.
    const e = await depense(client, { farm: ids.farmA2 });
    const path = chemin(e);
    await deposer(client, path, ids.aManager);
    const posee = await joindre(client, e, path);

    await asUser(client, ids.aOperator, async () => {
      const lignes = await client.query(
        'select count(*)::int as n from public.attachments where expense_id = $1',
        [e],
      );
      expectEqual('un membre de la ferme A1 ne lit pas les pieces de A2', lignes.rows[0].n, 0);

      const fichiers = await client.query(
        `select count(*)::int as n from storage.objects
          where bucket_id = $1 and name = $2`,
        [bucket, path],
      );
      expectEqual('ni leurs fichiers', fichiers.rows[0].n, 0);
    });

    const fichier = await asUser(client, ids.aOperator, () =>
      deposer(client, chemin(e), ids.aOperator),
    );
    check('il ne depose pas de fichier sur une depense de A2', !fichier.ok);

    const j = await asUser(client, ids.aOperator, () => joindre(client, e));
    check('il n y joint pas de piece', !j.ok);

    const r = await asUser(client, ids.aOperator, () =>
      retirer(client, posee.rows[0].id),
    );
    check('il n y retire pas de piece', r.count === 0);

    await asUser(client, ids.aManager, async () => {
      const lignes = await client.query(
        'select count(*)::int as n from public.attachments where expense_id = $1',
        [e],
      );
      expectEqual('le responsable lit les pieces de toutes ses fermes', lignes.rows[0].n, 1);
    });
  });

  // ===================================================================
  group('Justificatifs : le chemin designe sa depense');
  // ===================================================================

  await puisAnnuler(client, async () => {
    const e = await depense(client);

    const inconnue = await asUser(client, ids.aOperator, () =>
      deposer(
        client,
        `${ids.orgA}/expenses/a0000000-0000-4000-8000-000000000999/x.jpg`,
        ids.aOperator,
      ),
    );
    check('un fichier sous une depense inexistante est refuse', !inconnue.ok);

    const voisine = await client.query(
      `select id from public.expenses where organization_id = $1 limit 1`,
      [ids.orgB],
    );
    const croisee = await asUser(client, ids.aOperator, () =>
      deposer(client, `${ids.orgA}/expenses/${voisine.rows[0].id}/x.jpg`, ids.aOperator),
    );
    check('un fichier sous une depense d une autre organisation est refuse', !croisee.ok);

    const illisible = await asUser(client, ids.aOperator, () =>
      deposer(client, `${ids.orgA}/expenses/pas-un-uuid/x.jpg`, ids.aOperator),
    );
    check('un chemin sans identifiant de depense est refuse', !illisible.ok);

    const autre = await depense(client);
    const decale = await asUser(client, ids.aOperator, () =>
      joindre(client, e, chemin(autre)),
    );
    check('une ligne dont le chemin vise une autre depense est refusee', !decale.ok);

    const horsOrg = await asUser(client, ids.aOperator, () =>
      joindre(client, e, `${ids.orgB}/expenses/${e}/x.jpg`),
    );
    check('une ligne dont le chemin vise une autre organisation est refusee', !horsOrg.ok);
  });

  // ===================================================================
  group('Justificatifs : cinq au plus par depense');
  // ===================================================================

  await puisAnnuler(client, async () => {
    const e = await depense(client);
    for (let i = 0; i < 5; i++) {
      const j = await asUser(client, ids.aOperator, () => joindre(client, e));
      check(`la piece ${i + 1} est acceptee`, j.ok, j.message);
    }
    const sixieme = await asUser(client, ids.aOperator, () => joindre(client, e));
    check('la sixieme est refusee', !sixieme.ok);
    check(
      'avec un message en francais',
      /justificatif/i.test(sixieme.message ?? '') && /cinq|5/.test(sixieme.message ?? ''),
      sixieme.message,
    );
  });

  // ===================================================================
  group('Justificatifs : mois clos, abonnement echu');
  // ===================================================================

  await puisAnnuler(client, async () => {
    const e = await depense(client, { jour: '2025-04-12' });
    const posee = await joindre(client, e);
    await cloreMois(client, '2025-04-01');

    const j = await asUser(client, ids.aOperator, () => joindre(client, e));
    check('sur un mois clos, une piece se joint encore', j.ok, j.message);

    const r = await asUser(client, ids.aOperator, () =>
      retirer(client, posee.rows[0].id),
    );
    check(
      'mais ne se retire pas',
      !r.ok && (await existe(client, posee.rows[0].id)),
      r.message ?? 'acceptee',
    );
    check('le refus le dit en francais', /clôtur/i.test(r.message ?? ''), r.message);
  });

  await puisAnnuler(client, async () => {
    const e = await depense(client);
    const posee = await joindre(client, e);
    await abonnementEchu(client);

    const j = await asUser(client, ids.aOperator, () => joindre(client, e));
    check('un abonnement echu empeche de joindre', !j.ok && j.code === DENIED, j.code ?? 'acceptee');

    const r = await asUser(client, ids.aOperator, () =>
      retirer(client, posee.rows[0].id),
    );
    check(
      'et de retirer',
      !r.ok && r.code === DENIED && (await existe(client, posee.rows[0].id)),
      r.code ?? 'acceptee',
    );
  });

  // ===================================================================
  group('Justificatifs : le fichier part apres sa ligne');
  // ===================================================================

  await puisAnnuler(client, async () => {
    const e = await depense(client);
    const path = chemin(e);
    await deposer(client, path, ids.aOperator);
    const posee = await joindre(client, e, path);

    await asUser(client, ids.aOperator, async () => {
      const avant = await effacerFichier(client, path);
      check('un fichier encore rattache ne se retire pas', avant.count === 0);
    });

    await asUser(client, ids.aOperator, () => retirer(client, posee.rows[0].id));

    await asUser(client, ids.aOperator2, async () => {
      // aOperator2 a les memes droits ; c'est la ligne qui manque, pas lui.
      const apres = await effacerFichier(client, path);
      check('une fois sa ligne effacee, il se retire', apres.ok && apres.count === 1, apres.message);
    });

    const orphelin = chemin(e);
    await deposer(client, orphelin, ids.aOperator);
    await sansBloc(client, ids.aOperator2);
    await asUser(client, ids.aOperator2, async () => {
      const r = await effacerFichier(client, orphelin);
      check('sans le bloc, on ne retire meme pas un orphelin', r.count === 0);
    });
  });

  // ===================================================================
  group('Justificatifs : une depense annulee garde ses pieces');
  // ===================================================================

  await puisAnnuler(client, async () => {
    const e = await depense(client);
    const posee = await joindre(client, e);
    await client.query(
      `update public.expenses set status = 'cancelled' where id = $1`,
      [e],
    );
    check('la piece reste jointe', await existe(client, posee.rows[0].id));
  });
}
