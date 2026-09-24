// L'organisation de demonstration (ADR-025).
//
// Lisible par tout compte authentifie, modifiable par aucun, invisible a
// `anon`. La tache de nuit comble les jours manquants sans jamais doubler
// une ligne.

import { asAnon, asUser, check, expectEqual, group } from './harness.mjs';
import { ids } from './fixtures.mjs';

const DEMO = 'de300000-0000-4000-8000-000000000001';
const FERME = 'de300000-0000-4000-8000-000000000002';
const GESTIONNAIRE = 'de300000-0000-4000-8000-00000000a002';

// Un compte neuf, sans aucune appartenance. Annule a la fin.
const NEUF = 'e0000000-0000-4000-8000-00000000ee0d';

const TABLES = [
  ['egg_collections', 'collection_date'],
  ['livestock_events', 'occurred_on'],
  ['inventory_movements', 'occurred_on'],
  ['expenses', 'incurred_on'],
  ['sales', 'occurred_on'],
  ['payments', 'paid_on'],
];

async function attempt(client, sql, params = []) {
  await client.query('savepoint demo_try');
  try {
    const result = await client.query(sql, params);
    await client.query('release savepoint demo_try');
    return { ok: true, rows: result.rows, count: result.rowCount };
  } catch (error) {
    await client.query('rollback to savepoint demo_try');
    await client.query('release savepoint demo_try');
    return { ok: false, rows: [], code: error.code, message: error.message };
  }
}

async function counts(client) {
  const out = {};
  for (const [table] of TABLES) {
    const r = await client.query(
      `select count(*)::int as n from public.${table} where organization_id = $1`,
      [DEMO],
    );
    out[table] = r.rows[0].n;
  }
  return out;
}

export async function run(client) {
  group('Organisation de démonstration (ADR-025)');
  await client.query('savepoint demonstration');
  try {
    await client.query(
      `insert into auth.users
         (id, instance_id, aud, role, email, email_confirmed_at)
       values ($1, '00000000-0000-0000-0000-000000000000', 'authenticated',
               'authenticated', 'curieux@test.invalid', now())`,
      [NEUF],
    );
    await lecture(client);
    await ecriture(client);
    await marque(client);
    await tache(client);
  } finally {
    await client.query('rollback to savepoint demonstration');
    await client.query('release savepoint demonstration');
  }
}

async function lecture(client) {
  await asUser(client, NEUF, async () => {
    const orgs = await client.query('select id from public.organizations');
    expectEqual(
      'un compte sans appartenance ne voit que la démonstration',
      JSON.stringify(orgs.rows.map((r) => r.id)),
      JSON.stringify([DEMO]),
    );

    const collectes = await client.query(
      'select count(*)::int as n from public.egg_collections where farm_id = $1',
      [FERME],
    );
    check('il lit ses collectes', collectes.rows[0].n > 30);

    const autres = await client.query(
      'select count(*)::int as n from public.egg_collections where organization_id <> $1',
      [DEMO],
    );
    expectEqual('et aucune autre organisation', autres.rows[0].n, 0);

    const ponte = await client.query(
      `select laying_rate_percent from public.production_by_period(
         $1, 'month', (current_date - 60), (current_date - 1))`,
      [FERME],
    );
    check(
      'le taux de ponte se calcule par la même fonction que pour un client',
      ponte.rows.length > 0 && ponte.rows.every((r) => Number(r.laying_rate_percent) > 50),
    );

    const cout = await client.query(
      `select cost_per_tray from public.production_cost_by_period(
         $1, 'month', (current_date - 60), (current_date - 1))
       where cost_per_tray is not null`,
      [FERME],
    );
    check('le coût par alvéole aussi', cout.rows.length > 0);

    const nom = await client.query(
      'select full_name from public.profiles where id = $1',
      [GESTIONNAIRE],
    );
    expectEqual('« saisi par » affiche un nom', nom.rows[0]?.full_name, 'Aïssatou Camara');

    for (const table of ['organization_members', 'invitations', 'audit_log', 'subscriptions']) {
      const r = await attempt(
        client,
        `select count(*)::int as n from public.${table} where organization_id = $1`,
        [DEMO],
      );
      check(`${table} de la démonstration reste illisible`, !r.ok || r.rows[0].n === 0);
    }
  });

  await asAnon(client, async () => {
    const r = await attempt(
      client,
      'select count(*)::int as n from public.egg_collections where organization_id = $1',
      [DEMO],
    );
    check('anon ne lit rien de la démonstration', !r.ok || r.rows[0].n === 0);
  });
}

async function ecriture(client) {
  for (const [qui, user] of [
    ['un compte sans appartenance', NEUF],
    ['le responsable d’une autre organisation', ids.aManager],
  ]) {
    await asUser(client, user, async () => {
      const insert = await attempt(
        client,
        `insert into public.egg_collections
           (organization_id, farm_id, collection_date, trays, units, operation_id)
         values ($1, $2, current_date, 10, 0, gen_random_uuid())`,
        [DEMO, FERME],
      );
      check(`${qui} n’insère pas dans la démonstration`, !insert.ok);

      for (const [table] of TABLES) {
        const update = await attempt(
          client,
          `update public.${table} set operation_id = operation_id
           where organization_id = $1`,
          [DEMO],
        );
        check(
          `${qui} ne modifie rien dans ${table}`,
          !update.ok || update.count === 0,
        );
      }

      const suppression = await attempt(
        client,
        'delete from public.farms where organization_id = $1',
        [DEMO],
      );
      check(`${qui} ne supprime rien`, !suppression.ok || suppression.count === 0);
    });
  }

  await asUser(client, ids.platform, async () => {
    const invitation = await attempt(
      client,
      `select public.create_invitation(
         'intrus@test.invalid', 'farm_manager', null, '7 days', $1)`,
      [DEMO],
    );
    check('l’équipe Wousson n’y invite personne', !invitation.ok);
  });
}

async function marque(client) {
  await asUser(client, ids.aManager, async () => {
    const r = await attempt(
      client,
      'update public.organizations set is_demo = true where id = $1',
      [ids.orgA],
    );
    const marquee = await client.query(
      'select is_demo from public.organizations where id = $1',
      [ids.orgA],
    );
    check(
      'un responsable ne transforme pas son organisation en démo',
      (!r.ok || r.count === 0) && marquee.rows[0]?.is_demo === false,
      r.ok ? `${r.count} ligne(s) modifiée(s)` : r.code,
    );
  });

  // LA GARDE, ET NON LA POLICY. Meme `postgres` n'y parvient pas hors
  // migration : c'est le trigger qui tient la marque.
  const directe = await attempt(
    client,
    'update public.organizations set is_demo = true where id = $1',
    [ids.orgA],
  );
  expectEqual('hors migration, la marque ne se pose pas', directe.code, '42501');

  await client.query(`select set_config('wousson.demo_marking', 'on', true)`);
  const seconde = await attempt(
    client,
    `insert into public.organizations (name, slug, is_demo)
     values ('Seconde démo', 'seconde-demo', true)`,
  );
  expectEqual('une seconde démonstration est refusée par l’index', seconde.code, '23505');
  await client.query(`select set_config('wousson.demo_marking', 'off', true)`);
}

async function tache(client) {
  const avant = await counts(client);

  const rejeu = await client.query('select app.demo_fill() as n');
  expectEqual('une nuit déjà faite ne refait rien', rejeu.rows[0].n, 0);

  const start = await client.query(
    `select min(occurred_on) as d from public.livestock_events
     where farm_id = $1 and is_initial`,
    [FERME],
  );
  await client.query('select app.demo_day(current_date - 1, $1)', [start.rows[0].d]);
  expectEqual('la même journée rejouée ne double aucune ligne', JSON.stringify(await counts(client)), JSON.stringify(avant));

  // Une semaine perdue : on l'efface, la tache la recree a l'identique.
  // Pas plus loin que le debut du mois : un mois clos ne se reecrit pas.
  const borne = await client.query(
    `select greatest(current_date - 7, date_trunc('month', current_date)::date) as d,
            current_date - greatest(current_date - 7, date_trunc('month', current_date)::date) as n`,
  );
  const cutoff = borne.rows[0].d;
  await client.query(
    `delete from public.payments where organization_id = $1 and paid_on >= $2`,
    [DEMO, cutoff],
  );
  await client.query(
    `delete from public.expenses where organization_id = $1 and incurred_on >= $2`,
    [DEMO, cutoff],
  );
  for (const [table, day] of TABLES.filter(([t]) => !['payments', 'expenses'].includes(t))) {
    await client.query(
      `delete from public.${table} where organization_id = $1 and ${day} >= $2`,
      [DEMO, cutoff],
    );
  }

  const comble = await client.query('select app.demo_fill() as n');
  expectEqual('une semaine manquée se comble en une exécution', comble.rows[0].n, borne.rows[0].n);
  expectEqual('et à l’identique', JSON.stringify(await counts(client)), JSON.stringify(avant));
}
