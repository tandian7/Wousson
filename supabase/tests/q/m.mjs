import { connect, asUser } from '../harness.mjs';
import { seed, ids } from '../fixtures.mjs';
const c = await connect();
try { await c.query('begin'); await seed(c);
  const r = await asUser(c, ids.aOperator, () => c.query(`insert into public.livestock_events (organization_id, farm_id, category, event_type, quantity, occurred_on, is_initial, operation_id) values ($1,$2,'layer','mortality',100000,date '2026-11-28',false,gen_random_uuid())`, [ids.orgA, ids.farmA1]).then(x=>'accepté '+x.rowCount, e=>`${e.code} ${e.message}`));
  console.log(r);
} finally { await c.query('rollback'); await c.end(); }
