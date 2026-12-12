import { connect } from '../harness.mjs';
const c = await connect();
const q = async (s) => (await c.query(s)).rows[0];
console.log('inbound', await q(`select count(*)::int n from public.whatsapp_inbound`));
console.log('codes', await q(`select count(*)::int n from public.whatsapp_link_codes`));
console.log('echecs', await q(`select count(*)::int n from public.whatsapp_link_failures`));
console.log('liens', await q(`select count(*)::int n from public.whatsapp_links`));
console.log('conversations', await q(`select count(*)::int n from public.whatsapp_conversations`));
await c.end();
