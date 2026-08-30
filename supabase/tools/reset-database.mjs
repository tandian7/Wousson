// Table rase : supprime TOUTES les donnees metier et TOUS les comptes.
//
// ECRITURE REELLE ET DEFINITIVE. Contrairement a `supabase/tests/`, rien
// n'est annule ici. Ce script ne se relance pas : ce qu'il supprime est
// perdu.
//
// Trois garde-fous, dans cet ordre :
//
//   1. sans `--confirm`, il montre ce qu'il ferait et s'arrete ;
//   2. tout se joue dans UNE transaction : un echec en cours de route ne
//      laisse pas la base a moitie videe ;
//   3. il rend compte ligne par ligne de ce qui est parti.
//
// Il ne touche pas au schema : ni migration, ni policy, ni fonction. Apres
// son passage, la base a exactement la forme que les migrations decrivent,
// et pas une ligne dedans.

import { connect } from '../tests/harness.mjs';

const CONFIRMED = process.argv.includes('--confirm');

/**
 * Ordre de suppression, impose par les cles etrangeres.
 *
 * Une dizaine de contraintes sont en `on delete restrict` --
 * `livestock_events_farm_fkey`, `egg_collections_farm_fkey`, et les
 * autres -- precisement pour qu'une suppression de ferme ne fasse pas
 * disparaitre son historique en silence. On descend donc des enfants vers
 * les parents.
 *
 * Changer cet ordre ne produit pas une suppression partielle mais une
 * erreur : la transaction protege le reste.
 */
const TABLES = [
  // Finances : les paiements pendent aux ventes.
  'public.payments',
  'public.attachments',
  'public.sales',
  'public.expenses',

  // Production et stocks, avant les fermes.
  'public.egg_collections',
  'public.inventory_movements',
  'public.inventory_items',

  // Cheptel. La ferme le porte directement : ni lot ni batiment (ADR-009).
  'public.livestock_events',
  'public.mortality_causes',

  // Abonnements. `plans` n'est PAS supprime : c'est un catalogue, pas une
  // donnee de client.
  'public.subscription_events',
  'public.subscriptions',

  // Identite et rattachements. Ceux-ci cascadent depuis `organizations`,
  // mais on les nomme : un compte-rendu qui montre zero la ou il y avait
  // des lignes cacherait une cascade qu'on n'avait pas prevue.
  'public.invitations',
  'public.farm_members',
  'public.organization_members',
  'public.farms',
  'public.organizations',

  // L'equipe plateforme, puis les comptes eux-memes. `auth.users` cascade
  // vers `profiles` et `auth.identities`.
  'app.platform_admins',
  'auth.users',

  // LE JOURNAL D'AUDIT EN DERNIER, et ce n'est pas un detail d'ordre.
  //
  // Les declencheurs d'audit se declenchent AUSSI sur les suppressions
  // ci-dessus : vider les organisations ecrit une ligne de journal par
  // organisation retiree. Le placer plus haut le laissait se remplir
  // derriere son propre effacement.
  //
  // A noter : le journal est concu comme inalterable -- aucune policy ne
  // permet d'y ecrire ni d'y effacer. Ce script passe outre parce qu'il se
  // connecte directement a PostgreSQL, hors de RLS. C'est le propre d'un
  // outil de remise a zero, et la raison pour laquelle il exige
  // `--confirm`.
  'public.audit_log',
];

const client = await connect();

try {
  // --- Inventaire avant ---------------------------------------------------
  const before = [];
  for (const table of TABLES) {
    const result = await client.query(`select count(*)::int as n from ${table}`);
    before.push({ table, rows: result.rows[0].n });
  }

  const total = before.reduce((sum, entry) => sum + entry.rows, 0);

  console.log('\nContenu actuel de la base :\n');
  for (const { table, rows } of before) {
    if (rows > 0) console.log(`  ${table.padEnd(32)} ${rows}`);
  }
  if (total === 0) console.log('  (deja vide)');
  console.log(`\n  ${total} ligne(s) au total.\n`);

  if (!CONFIRMED) {
    console.log('Rien n a ete supprime.');
    console.log('Pour executer reellement :\n');
    console.log('  node supabase/tools/reset-database.mjs --confirm\n');
    console.log('Cette suppression est DEFINITIVE. Aucune sauvegarde n est');
    console.log('prise par ce script.\n');
    await client.end();
    process.exit(0);
  }

  // --- Suppression --------------------------------------------------------
  await client.query('begin');

  const removed = [];
  for (const table of TABLES) {
    const result = await client.query(`delete from ${table}`);
    removed.push({ table, rows: result.rowCount });
  }

  await client.query('commit');

  console.log('Supprime :\n');
  for (const { table, rows } of removed) {
    if (rows > 0) console.log(`  ${table.padEnd(32)} ${rows}`);
  }

  // --- Verification apres -------------------------------------------------
  const leftovers = [];
  for (const table of TABLES) {
    const result = await client.query(`select count(*)::int as n from ${table}`);
    if (result.rows[0].n > 0) {
      leftovers.push(`${table} : ${result.rows[0].n}`);
    }
  }

  if (leftovers.length > 0) {
    // Ne devrait pas arriver. Si cela arrive, c'est qu'une cascade a
    // recree des lignes, ou qu'une table manque a la liste.
    console.error('\nDes lignes subsistent :');
    for (const line of leftovers) console.error(`  ${line}`);
    process.exitCode = 1;
  } else {
    console.log('\nLa base est vide. Le schema est intact.');
    console.log('Semer les comptes de test :\n');
    console.log('  node supabase/tools/seed-demo.mjs\n');
  }
} catch (error) {
  await client.query('rollback');
  console.error('\nEchec :', error.code ?? '', error.message);
  console.error("Rien n'a ete supprime : la transaction a ete annulee.");
  process.exitCode = 1;
} finally {
  await client.end();
}
