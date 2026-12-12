import { connect, report } from '../harness.mjs';
import { seed } from '../fixtures.mjs';
import { run } from '../whatsapp.test.mjs';
const c = await connect();
try { await c.query('begin'); await seed(c); await run(c); report(); }
catch (e) { console.error('ERREUR', e.code, e.message, e.where ?? ''); }
finally { await c.query('rollback'); await c.end(); }
