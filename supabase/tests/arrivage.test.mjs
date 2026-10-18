// Un arrivage se corrige, s'annule ou s'efface, sans que l'effectif
// passe sous zero (ADR-037).
//
// Des poussins sur la ferme A1 : les fixtures n'y ont que des pondeuses,
// la categorie reste a ce fichier. Tout est annule a la fin.

import { asUser, check, expectEqual, group } from './harness.mjs';
import { ids } from './fixtures.mjs';

const NEGATIVE = '23514';

async function essai(client, sql, params = []) {
  await client.query('savepoint arrivage');
  try {
    const result = await client.query(sql, params);
    await client.query('release savepoint arrivage');
    return { ok: true, count: result.rowCount };
  } catch (error) {
    await client.query('rollback to savepoint arrivage');
    await client.query('release savepoint arrivage');
    return { ok: false, code: error.code, message: error.message };
  }
}

async function evenement(client, type, jour, quantite, { initial = false } = {}) {
  const r = await client.query(
    `insert into public.livestock_events
       (organization_id, farm_id, category, event_type, quantity,
        occurred_on, is_initial, operation_id)
     values ($1, $2, 'chick', $3::public.flock_event_type, $4, $5, $6,
             gen_random_uuid())
     returning id`,
    [ids.orgA, ids.farmA1, type, quantite, jour, initial],
  );
  return r.rows[0].id;
}

const poussins = async (client) =>
  Number(
    (
      await client.query(
        `select current_count from public.farm_populations
          where farm_id = $1 and category = 'chick'`,
        [ids.farmA1],
      )
    ).rows[0]?.current_count ?? 0,
  );

const corriger = (client, id, quantite, jour, note = null) =>
  essai(
    client,
    `select public.correct_livestock_arrival($1, $2, $3, null, $4)`,
    [id, quantite, jour, note],
  );

const annuler = (client, id) =>
  essai(client, `select public.cancel_livestock_arrival($1)`, [id]);

const effacer = (client, id) =>
  essai(client, `delete from public.livestock_events where id = $1`, [id]);

export async function run(client) {
  await client.query('savepoint arrivages');
  try {
    await scenarios(client);
  } finally {
    await client.query('rollback to savepoint arrivages');
    await client.query('release savepoint arrivages');
  }
}

async function scenarios(client) {
  // D'autres suites laissent des poussins sur cette ferme.
  const base = await poussins(client);

  const initial = await evenement(client, 'arrival', '2026-03-01', 100, {
    initial: true,
  });
  const second = await evenement(client, 'arrival', '2026-03-02', 200);
  await evenement(client, 'mortality', '2026-03-05', 250);

  // ===================================================================
  group('Arrivage : modifier');
  // ===================================================================

  expectEqual('au depart, 50 poussins', await poussins(client), base + 50);

  const r1 = await asUser(client, ids.aOperator, () =>
    corriger(client, second, 220, '2026-03-02', 'recompte'),
  );
  check('le bloc Collecte corrige un arrivage', r1.ok, r1.message);
  expectEqual('l effectif suit', await poussins(client), base + 70);

  const trace = await client.query(
    `select action::text, before_data, after_data from public.audit_log
      where entity_type = 'livestock_events' and entity_id = $1`,
    [second],
  );
  expectEqual('une ligne d audit', trace.rowCount, 1);
  expectEqual('l ancien nombre est garde', trace.rows[0]?.before_data?.quantity, 200);
  expectEqual('la note est ecrite', trace.rows[0]?.after_data?.notes, 'recompte');

  const r2 = await asUser(client, ids.aOperator, () =>
    corriger(client, initial, 100, '2026-03-01'),
  );
  check('la mise en place se corrige', r2.ok, r2.message);

  const r3 = await asUser(client, ids.aManager, () =>
    corriger(client, second, 230, '2026-03-03'),
  );
  check('le responsable corrige sans le bloc', r3.ok, r3.message);

  // ===================================================================
  group('Arrivage : jamais sous zero');
  // ===================================================================

  // 100 + 230 - 250 : baisser l arrivage a 100 laisserait -50 au 05/03.
  const r4 = await asUser(client, ids.aOperator, () =>
    corriger(client, second, 100, '2026-03-03'),
  );
  check(
    'une baisse qui rend l effectif negatif est refusee',
    !r4.ok && r4.code === NEGATIVE,
    r4.message ?? 'acceptee',
  );
  check('le message dit la categorie', /poussins/.test(r4.message ?? ''), r4.message);

  const r5 = await asUser(client, ids.aOperator, () =>
    corriger(client, second, 230, '2026-03-10'),
  );
  check(
    'deplacer l arrivage apres les sorties est refuse',
    !r5.ok && r5.code === NEGATIVE,
    r5.message ?? 'acceptee',
  );

  // Un historique deja negatif : seul ce qui l'aggrave est refuse.
  await evenement(client, 'mortality', '2026-03-07', 200);
  expectEqual('l historique est deja negatif', await poussins(client), base - 120);
  const r6 = await asUser(client, ids.aOperator, () =>
    corriger(client, second, 240, '2026-03-03'),
  );
  check('une hausse passe quand meme', r6.ok, r6.message);
  const r7 = await asUser(client, ids.aOperator, () =>
    corriger(client, second, 240, '2026-03-03', 'note seule'),
  );
  check('une note seule passe quand meme', r7.ok, r7.message);
  const r8 = await asUser(client, ids.aOperator, () =>
    corriger(client, second, 230, '2026-03-03'),
  );
  check('une baisse qui l aggrave est refusee', !r8.ok && r8.code === NEGATIVE);

  // ===================================================================
  group('Arrivage : annuler et effacer');
  // ===================================================================

  await client.query(
    `delete from public.livestock_events
      where farm_id = $1 and category = 'chick' and event_type = 'mortality'`,
    [ids.farmA1],
  );
  expectEqual('340 poussins sans les sorties', await poussins(client), base + 340);

  const r9 = await asUser(client, ids.aOperator, () => annuler(client, second));
  check('le bloc Collecte annule un arrivage', r9.ok, r9.message);
  expectEqual('l annule ne compte plus', await poussins(client), base + 100);

  const ligne = await client.query(
    `select cancelled_at is not null as annule, cancelled_by
       from public.livestock_events where id = $1`,
    [second],
  );
  check('la ligne reste, marquee annulee', ligne.rows[0]?.annule === true);
  expectEqual('qui a annule', ligne.rows[0]?.cancelled_by, ids.aOperator);

  const r10 = await asUser(client, ids.aOperator, () => annuler(client, second));
  check('annuler deux fois ne fait rien de plus', r10.ok, r10.message);

  const periode = await client.query(
    `select arrivals from public.livestock_by_period($1, 'month', '2026-03-01', '2026-03-31', 'chick')`,
    [ids.farmA1],
  );
  expectEqual('le cheptel par periode l ignore', Number(periode.rows[0]?.arrivals), 100);

  const r11 = await asUser(client, ids.aOperator, () =>
    corriger(client, second, 300, '2026-03-03'),
  );
  check('un arrivage annule ne se corrige plus', !r11.ok, r11.message ?? 'acceptee');

  const r12 = await asUser(client, ids.aOperator, () => annuler(client, initial));
  check('la mise en place ne s annule pas', !r12.ok, r12.message ?? 'acceptee');

  const r13 = await asUser(client, ids.aOperator, () => effacer(client, initial));
  check('la mise en place ne s efface pas', r13.ok && r13.count === 0);

  const troisieme = await evenement(client, 'arrival', '2026-03-04', 80);
  await evenement(client, 'mortality', '2026-03-08', 150);
  const r14 = await asUser(client, ids.aOperator, () => effacer(client, troisieme));
  check(
    'effacer un arrivage deja consomme est refuse',
    !r14.ok && r14.code === NEGATIVE,
    r14.message ?? 'acceptee',
  );
  const r15 = await asUser(client, ids.aOperator, () => annuler(client, troisieme));
  check(
    'l annuler aussi',
    !r15.ok && r15.code === NEGATIVE,
    r15.message ?? 'acceptee',
  );

  const quatrieme = await evenement(client, 'arrival', '2026-03-09', 40);
  const r16 = await asUser(client, ids.aOperator, () => effacer(client, quatrieme));
  check('un arrivage s efface', r16.ok && r16.count === 1, JSON.stringify(r16));
  const efface = await client.query(
    `select before_data from public.audit_log
      where entity_type = 'livestock_events' and entity_id = $1 and action = 'delete'`,
    [quatrieme],
  );
  expectEqual('le journal garde l arrivage efface', efface.rows[0]?.before_data?.quantity, 40);

  // ===================================================================
  group('Arrivage : qui peut');
  // ===================================================================

  const r17 = await asUser(client, ids.bManager, () =>
    corriger(client, troisieme, 90, '2026-03-04'),
  );
  check('une autre organisation ne corrige pas', !r17.ok, r17.message ?? 'acceptee');

  await client.query(
    `update public.organization_members
        set duties = array_remove(duties, 'collection')
      where organization_id = $1 and user_id = $2`,
    [ids.orgA, ids.aOperator2],
  );
  const r18 = await asUser(client, ids.aOperator2, () =>
    corriger(client, troisieme, 90, '2026-03-04'),
  );
  check(
    'un gestionnaire sans le bloc Collecte ne corrige pas',
    !r18.ok && r18.code === '42501',
    r18.code ?? 'acceptee',
  );

  const mortalite = await evenement(client, 'mortality', '2026-03-09', 1);
  const r19 = await asUser(client, ids.aOperator, () =>
    corriger(client, mortalite, 2, '2026-03-09'),
  );
  check('une mortalite ne passe pas par cette porte', !r19.ok, r19.message ?? 'acceptee');

  const direct = await asUser(client, ids.aOperator, () =>
    essai(client, `update public.livestock_events set quantity = 1 where id = $1`, [troisieme]),
  );
  check('aucune ecriture directe : la table n a pas de policy update', direct.ok && direct.count === 0);
}
