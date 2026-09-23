// Le responsable qui saisit lui-meme (ADR-024).
//
// Le drapeau `also_operates` donne au responsable les gestes du
// gestionnaire. Trois choses doivent tenir : sans le drapeau, rien ne
// change ; avec lui, les quatre gestes de terrain passent, y compris la
// mise en ponte, qui ne passe pas par une policy ; et personne ne le pose
// pour un autre.

import { asUser, check, expectEqual, group } from './harness.mjs';
import { ids } from './fixtures.mjs';

async function attempt(client, sql, params = []) {
  await client.query('savepoint saisit_try');
  try {
    const result = await client.query(sql, params);
    await client.query('rollback to savepoint saisit_try');
    await client.query('release savepoint saisit_try');
    return { ok: true, rowCount: result.rowCount };
  } catch (error) {
    await client.query('rollback to savepoint saisit_try');
    await client.query('release savepoint saisit_try');
    return { ok: false, rowCount: 0, code: error.code };
  }
}

const GESTES = {
  collecte: [
    `insert into public.egg_collections
       (organization_id, farm_id, collection_date, trays, operation_id)
     values ($1, $2, $3::date, 20, gen_random_uuid())`,
    [ids.orgA, ids.farmA1, null],
  ],
  mortalite: [
    `insert into public.livestock_events
       (organization_id, farm_id, category, event_type, quantity,
        occurred_on, operation_id)
     values ($1, $2, 'layer', 'mortality', 1, current_date,
             gen_random_uuid())`,
    [ids.orgA, ids.farmA1],
  ],
  'sortie d aliment': [
    `insert into public.inventory_movements
       (organization_id, farm_id, item_id, movement_type, quantity,
        occurred_on, operation_id)
     values ($1, $2, $3, 'consumption', 10, current_date,
             gen_random_uuid())`,
    [ids.orgA, ids.farmA1, ids.itemA1],
  ],
  'mise en ponte': [
    `select public.record_laying_start($1, 1, current_date,
                                       gen_random_uuid())`,
    [ids.farmA1],
  ],
};

const drapeauDe = async (client, userId) =>
  (
    await client.query(
      `select also_operates from public.organization_members
        where organization_id = $1 and user_id = $2`,
      [ids.orgA, userId],
    )
  ).rows[0]?.also_operates;

export async function run(client) {
  group('Le responsable qui saisit lui-meme (ADR-024)');

  // Un jour du mois courant sans collecte : une collecte par jour et par
  // ferme, et un mois revolu peut avoir ete cloture par une suite
  // precedente. Sans cela, un refus pour doublon passerait pour un refus
  // de droit.
  const libre = await client.query(
    `select d::date::text as jour
       from generate_series(date_trunc('month', current_date), current_date,
                            interval '1 day') d
      where not exists (
        select 1 from public.egg_collections c
         where c.farm_id = $1 and c.collection_date = d::date)
      order by d desc limit 1`,
    [ids.farmA1],
  );
  GESTES.collecte[1][2] = libre.rows[0].jour;

  // Des poussins, sans quoi la mise en ponte serait refusee pour la
  // quantite et non pour le droit.
  await client.query(
    `insert into public.livestock_events
       (organization_id, farm_id, category, event_type, quantity,
        occurred_on, operation_id)
     values ($1, $2, 'chick', 'arrival', 5, current_date - 30,
             gen_random_uuid())`,
    [ids.orgA, ids.farmA1],
  );

  expectEqual('le drapeau est baisse par defaut', await drapeauDe(client, ids.aManager), false);

  await asUser(client, ids.aManager, async () => {
    for (const [geste, [sql, params]] of Object.entries(GESTES)) {
      const r = await attempt(client, sql, params);
      expectEqual(`sans le drapeau, le responsable ne fait pas : ${geste}`, r.code, '42501');
    }
  });

  // --- Qui peut poser le drapeau ----------------------------------------
  await asUser(client, ids.aOperator, async () => {
    const r = await attempt(client, 'select public.set_self_operates(true)');
    expectEqual('un gestionnaire ne peut pas se declarer responsable qui saisit', r.code, '42501');
  });

  await asUser(client, ids.platform, async () => {
    const r = await attempt(client, 'select public.set_self_operates(true)');
    expectEqual('l equipe plateforme non plus', r.code, '42501');
  });

  await asUser(client, ids.aManager, async () => {
    await client.query('select public.set_self_operates(true)');
  });
  expectEqual('le responsable pose le drapeau pour lui-meme', await drapeauDe(client, ids.aManager), true);

  const trace = await client.query(
    `select count(*)::int as n from public.audit_log
      where entity_type = 'organization_members'
        and action = 'permission_change'
        and actor_user_id = $1
        and (after_data ->> 'also_operates')::boolean`,
    [ids.aManager],
  );
  check('le changement laisse une trace permission_change', trace.rows[0].n >= 1);

  // --- Avec le drapeau, les quatre gestes passent -------------------------
  await asUser(client, ids.aManager, async () => {
    for (const [geste, [sql, params]] of Object.entries(GESTES)) {
      const r = await attempt(client, sql, params);
      check(`avec le drapeau, le responsable fait : ${geste}`, r.ok, `refuse avec ${r.code}`);
    }

    const ctx = await client.query('select public.current_user_context() as c');
    expectEqual('le contexte le dit', ctx.rows[0].c.also_operates, true);
    expectEqual('le role reste celui de responsable', ctx.rows[0].c.role, 'farm_manager');
  });

  // --- Personne ne le pose pour un autre ----------------------------------
  // Un second responsable, le temps de la verification.
  await client.query('savepoint second_responsable');
  await client.query(
    `update public.organization_members set role = 'farm_manager'
      where organization_id = $1 and user_id = $2`,
    [ids.orgA, ids.aOperator2],
  );
  await asUser(client, ids.aManager, async () => {
    const r = await attempt(
      client,
      `update public.organization_members set also_operates = true
        where organization_id = $1 and user_id = $2`,
      [ids.orgA, ids.aOperator2],
    );
    expectEqual('un responsable ne pose pas le drapeau d un autre', r.code, '42501');
  });

  // Retrograde, il perd le drapeau dans le meme geste.
  await client.query(
    `update public.organization_members set also_operates = true
      where organization_id = $1 and user_id = $2`,
    [ids.orgA, ids.aOperator2],
  );
  await client.query(
    `update public.organization_members set role = 'farm_operator'
      where organization_id = $1 and user_id = $2`,
    [ids.orgA, ids.aOperator2],
  );
  expectEqual(
    'un responsable retrograde perd le drapeau',
    await drapeauDe(client, ids.aOperator2),
    false,
  );
  await client.query(
    `update public.organization_members set also_operates = true
      where organization_id = $1 and user_id = $2`,
    [ids.orgA, ids.aOperator2],
  );
  expectEqual(
    'un gestionnaire ne peut pas porter le drapeau',
    await drapeauDe(client, ids.aOperator2),
    false,
  );
  await client.query('rollback to savepoint second_responsable');
  await client.query('release savepoint second_responsable');

  // --- Les alertes --------------------------------------------------------
  // Les fonctions de notification passent le role d'appartenance, qui
  // reste farm_manager. Elles n'ont pas eu a changer parce que toute
  // alerte adressee au gestionnaire l'est aussi au responsable. Le jour ou
  // une alerte serait reservee au gestionnaire, ce controle echoue et
  // oblige a les faire passer par `app.current_member_roles`.
  const orphelines = await client.query(
    `select k::text as kind
       from unnest(enum_range(null::public.notification_kind)) k
      where 'farm_operator' = any (app.notification_audience(k))
        and not ('farm_manager' = any (app.notification_audience(k)))`,
  );
  expectEqual(
    'toute alerte du gestionnaire parvient au responsable qui saisit',
    orphelines.rows.map((r) => r.kind).join(', ') || 'aucune',
    'aucune',
  );

  // --- Retirer le drapeau rend l'etat d'avant -----------------------------
  await asUser(client, ids.aManager, async () => {
    await client.query('select public.set_self_operates(false)');
    const r = await attempt(client, ...GESTES.collecte);
    expectEqual('le drapeau retire, la collecte redevient refusee', r.code, '42501');
  });
  expectEqual('le drapeau est baisse a la sortie', await drapeauDe(client, ids.aManager), false);
}
