import { connect } from '../harness.mjs';
const c = await connect();
console.table((await c.query(`select a.pid, a.state, extract(epoch from now()-a.xact_start)::int xact_s, a.wait_event_type, left(a.query,50) q, (select count(*) from pg_locks l where l.pid=a.pid and l.mode='AccessExclusiveLock') excl from pg_stat_activity a where a.datname='postgres' and a.pid<>pg_backend_pid() and a.state<>'idle' order by xact_s desc nulls last limit 8`)).rows);
console.table((await c.query(`select count(*) filter (where wait_event_type='Lock') bloquees from pg_stat_activity`)).rows);
await c.end();
