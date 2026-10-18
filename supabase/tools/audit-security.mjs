// Audit de securite de la base, execute contre le schema reellement
// deploye. Lecture seule.
//
// Verifie ce qu'une relecture de migrations ne peut pas garantir : ce qui
// est REELLEMENT en place apres douze migrations successives.

import { connect } from '../tests/harness.mjs';

const client = await connect();
let problems = 0;

const ok = (label, detail = '') =>
  console.log(`  \x1b[32mok\x1b[0m    ${label}${detail ? ` — ${detail}` : ''}`);
const bad = (label, detail = '') => {
  problems += 1;
  console.log(`  \x1b[31mALERTE\x1b[0m ${label}${detail ? ` — ${detail}` : ''}`);
};

try {
  // ------------------------------------------------------------------
  console.log('\n── Fonctions security definer ──────────────────────────');

  const definers = await client.query(
    `select n.nspname as schema, p.proname as name,
            p.proconfig as config,
            pg_get_userbyid(p.proowner) as owner
     from pg_proc p
     join pg_namespace n on n.oid = p.pronamespace
     where p.prosecdef and n.nspname in ('public', 'app')
     order by n.nspname, p.proname`,
  );

  for (const fn of definers.rows) {
    const config = (fn.config ?? []).join(' ');
    const hasEmptySearchPath = config.includes('search_path=');
    if (hasEmptySearchPath) {
      ok(`${fn.schema}.${fn.name}`, `search_path fige, proprietaire ${fn.owner}`);
    } else {
      bad(
        `${fn.schema}.${fn.name}`,
        'search_path NON fige : detournement de resolution de noms possible',
      );
    }
  }

  // ------------------------------------------------------------------
  console.log('\n── Droits d execution des fonctions exposees ───────────');

  // Les fonctions retournant `event_trigger` sont exclues : PostgreSQL ne
  // permet de les invoquer que par le systeme de declencheurs
  // d'evenements, jamais par un appel direct. Un droit EXECUTE dessus
  // n'ouvre donc rien. C'est le cas de `public.rls_auto_enable`, fournie
  // par Supabase, qui active RLS sur toute table nouvellement creee.
  const grants = await client.query(
    `select p.proname as name,
            coalesce(
              array_to_string(array(
                select r.rolname
                from pg_roles r
                where has_function_privilege(r.rolname, p.oid, 'EXECUTE')
                  and r.rolname in ('anon', 'authenticated')
                order by r.rolname
              ), ', '), 'aucun'
            ) as roles
     from pg_proc p
     join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'public' and p.prosecdef
       and p.prorettype <> 'event_trigger'::regtype
     order by p.proname`,
  );

  for (const fn of grants.rows) {
    if (fn.roles.includes('anon')) {
      bad(`public.${fn.name}`, `executable par anon (${fn.roles})`);
    } else {
      ok(`public.${fn.name}`, fn.roles);
    }
  }

  // ------------------------------------------------------------------
  console.log('\n── RLS sur les tables exposees ─────────────────────────');

  const tables = await client.query(
    `select relname, relrowsecurity as rls, relforcerowsecurity as forced,
            (select count(*) from pg_policies pol
             where pol.schemaname = 'public' and pol.tablename = c.relname
            ) as policies
     from pg_class c
     where relnamespace = 'public'::regnamespace and relkind = 'r'
     order by relname`,
  );

  const withoutRls = tables.rows.filter((t) => !t.rls);
  const withoutForce = tables.rows.filter((t) => t.rls && !t.forced);

  if (withoutRls.length === 0) {
    ok(`${tables.rowCount} tables, RLS active partout`);
  } else {
    bad('tables sans RLS', withoutRls.map((t) => t.relname).join(', '));
  }
  if (withoutForce.length === 0) {
    ok('force row level security active partout');
  } else {
    bad('tables sans FORCE', withoutForce.map((t) => t.relname).join(', '));
  }

  // ------------------------------------------------------------------
  console.log('\n── Droits de table dangereux ───────────────────────────');

  const dangerous = await client.query(
    `select grantee, table_name, privilege_type
     from information_schema.role_table_grants
     where table_schema = 'public'
       and grantee in ('anon', 'authenticated')
       and privilege_type in ('TRUNCATE', 'TRIGGER', 'REFERENCES')
     order by grantee, table_name`,
  );

  if (dangerous.rowCount === 0) {
    ok('ni TRUNCATE ni TRIGGER pour anon ou authenticated');
  } else {
    bad(
      `${dangerous.rowCount} droit(s) contournant RLS`,
      dangerous.rows
        .slice(0, 3)
        .map((r) => `${r.grantee}:${r.privilege_type} sur ${r.table_name}`)
        .join(', '),
    );
  }

  const anonGrants = await client.query(
    `select table_name, privilege_type
     from information_schema.role_table_grants
     where table_schema = 'public' and grantee = 'anon'
     order by table_name`,
  );

  // Ce que le site public et l'inscription lisent sans session : les
  // formules et leurs prix, les moyens de paiement affiches, les CGU.
  const anonReadable = new Set([
    'plans',
    'plan_prices',
    'payment_providers',
    'legal_documents',
  ]);

  const anonWrites = anonGrants.rows.filter((r) => r.privilege_type !== 'SELECT');
  if (anonWrites.length === 0) {
    ok('anon n a aucun droit d ecriture', `${anonGrants.rowCount} droit(s) de lecture`);
  } else {
    bad(
      'anon a des droits d ecriture',
      anonWrites.map((r) => `${r.privilege_type} sur ${r.table_name}`).join(', '),
    );
  }

  const unexpected = anonGrants.rows.filter((r) => !anonReadable.has(r.table_name));
  if (unexpected.length === 0) {
    ok('anon ne lit que', [...anonReadable].join(', '));
  } else {
    bad(
      'anon a des droits inattendus',
      [...new Set(unexpected.map((r) => r.table_name))].join(', '),
    );
  }

  // ------------------------------------------------------------------
  console.log('\n── Confidentialite des jetons d invitation ─────────────');

  const tokenColumns = await client.query(
    `select column_name from information_schema.columns
     where table_schema = 'public' and table_name = 'invitations'
       and column_name ilike '%token%'`,
  );
  const columns = tokenColumns.rows.map((r) => r.column_name);
  if (columns.length === 1 && columns[0] === 'token_hash') {
    ok('seule une empreinte est stockee', 'aucune colonne de jeton en clair');
  } else {
    bad('colonnes de jeton', columns.join(', '));
  }

  const plaintext = await client.query(
    `select count(*)::int as n from public.invitations
     where length(token_hash) <> 64`,
  );
  if (plaintext.rows[0].n === 0) {
    ok('toutes les empreintes font 64 caracteres', 'format SHA-256');
  } else {
    bad(
      `${plaintext.rows[0].n} invitation(s) sans empreinte SHA-256`,
      'jeton potentiellement stocke en clair',
    );
  }

  // ------------------------------------------------------------------
  console.log('\n── Schema prive ────────────────────────────────────────');

  const appExposed = await client.query(
    `select count(*)::int as n
     from information_schema.role_table_grants
     where table_schema = 'app' and grantee in ('anon', 'authenticated')`,
  );
  if (appExposed.rows[0].n === 0) {
    ok('aucune table du schema app n est accessible au client');
  } else {
    bad(`${appExposed.rows[0].n} droit(s) sur le schema app`);
  }

  console.log(
    problems === 0
      ? '\n\x1b[32mAucun probleme detecte.\x1b[0m\n'
      : `\n\x1b[31m${problems} probleme(s) a traiter.\x1b[0m\n`,
  );
} catch (error) {
  console.error('Echec de l audit :', error.code ?? '', error.message);
  problems = 1;
} finally {
  await client.end();
}

process.exit(problems === 0 ? 0 : 1);
