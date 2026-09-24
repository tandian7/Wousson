// La demonstration est retiree (ADR-031).
//
// Rien ne doit en rester qui s'ouvre a tous les comptes : ni ligne, ni
// policy de lecture, ni fonction, ni tache de nuit.

import { check, expectEqual, group } from './harness.mjs';

const DEMO = 'de300000-0000-4000-8000-000000000001';

async function one(client, sql, params = []) {
  const { rows } = await client.query(sql, params);
  return rows[0].n;
}

export async function run(client) {
  group('Retrait de la démonstration (ADR-031)');

  expectEqual(
    'la marque demonstration a quitte le schema',
    await one(client, `
      select count(*)::int as n from information_schema.columns
      where table_schema = 'public' and table_name = 'organizations'
        and column_name = 'is_demo'`),
    0,
  );

  expectEqual(
    'aucune ligne ne reste sous son identifiant',
    await one(client, `
      select ((select count(*) from public.organizations where id = $1)
            + (select count(*) from public.farms where organization_id = $1)
            + (select count(*) from public.egg_collections where organization_id = $1)
            + (select count(*) from public.livestock_events where organization_id = $1)
            + (select count(*) from public.expenses where organization_id = $1)
            + (select count(*) from public.sales where organization_id = $1)
           )::int as n`, [DEMO]),
    0,
  );

  expectEqual(
    'ses deux comptes fictifs sont supprimes',
    await one(client, `
      select count(*)::int as n from auth.users
      where email like '%@demonstration.wousson.invalid'`),
    0,
  );

  expectEqual(
    'aucune policy de lecture ouverte a tous ne subsiste',
    await one(client, `
      select count(*)::int as n from pg_policies
      where policyname like '%demo_select'`),
    0,
  );

  expectEqual(
    'aucune fonction de demonstration ne subsiste',
    await one(client, `
      select count(*)::int as n
        from pg_proc p join pg_namespace ns on ns.oid = p.pronamespace
       where ns.nspname = 'app'
         and (p.proname like 'demo\\_%' or p.proname like 'is\\_demo\\_%'
              or p.proname in ('guard_demo_mark', 'guard_not_demo'))`),
    0,
  );

  const cron = await one(client, `
    select count(*)::int as n from pg_extension where extname = 'pg_cron'`);
  const job = cron === 0
    ? 0
    : await one(client, `
        select count(*)::int as n from cron.job
        where jobname = 'wousson-demo-daily'`);
  check('la tache de nuit ne tourne plus', job === 0, `${job} tache(s)`);
}
