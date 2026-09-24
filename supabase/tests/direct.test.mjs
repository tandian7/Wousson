// Ponte en direct (ADR-030) : ce que Realtime diffuse, et rien de plus.

import { check, expectEqual, group } from './harness.mjs';

export async function run(client) {
  group('Realtime : seules la collecte et le cheptel sont diffuses');

  const { rows } = await client.query(
    `select tablename from pg_publication_tables
      where pubname = 'supabase_realtime' and schemaname = 'public'
      order by tablename`,
  );
  const tables = rows.map((r) => r.tablename);

  check('la collecte est diffusee', tables.includes('egg_collections'));
  check('le cheptel est diffuse', tables.includes('livestock_events'));

  // Une table de plus dans la publication se decide par une ADR, pas par
  // oubli : ventes, depenses et membres n'ont rien a faire sur ce canal.
  expectEqual(
    'aucune autre table n est diffusee',
    tables.filter((t) => !['egg_collections', 'livestock_events'].includes(t))
      .length,
    0,
  );
}
