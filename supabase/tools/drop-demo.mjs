// Supprime le jeu de demonstration.
//
// Supprime PAR IDENTIFIANT EXPLICITE, depuis `demo-data.mjs`, et rien
// d'autre. Les comptes nes d'une invitation pendant l'exploration ne sont
// pas connus de ce script : les deviner par leur adresse serait dangereux
// depuis que le jeu de test emploie `@gmail.com`. Pour une table rase
// reelle, voir `reset-database.mjs`.
//
// Tout se joue dans une transaction : un echec partiel ne supprime rien.
//
// L'ordre suit les cles etrangeres : invitations, membres, fermes,
// organisation, puis comptes.

import { connect } from '../tests/harness.mjs';
import { DEMO_ACCOUNTS, DEMO_ORGS } from './demo-data.mjs';

const client = await connect();

try {
  await client.query('begin');

  const orgIds = DEMO_ORGS.map((o) => o.id);
  const userIds = DEMO_ACCOUNTS.map((a) => a.id);

  // Ce qui pourrait avoir ete cree pendant l'exploration.
  await client.query(
    'delete from public.invitations where organization_id = any($1::uuid[])',
    [orgIds],
  );
  await client.query(
    'delete from public.farm_members where organization_id = any($1::uuid[])',
    [orgIds],
  );
  await client.query(
    'delete from public.organization_members where organization_id = any($1::uuid[])',
    [orgIds],
  );
  // Tout ce qui pend a la ferme avant la ferme : les cles etrangeres sont
  // en `on delete restrict`, une ferme portant des ecritures refuserait de
  // partir.
  //
  // Les encaissements avant les ventes, les pieces avant les depenses.
  await client.query(
    `delete from public.payments where organization_id = any($1::uuid[])`,
    [orgIds],
  );
  await client.query(
    `delete from public.attachments where organization_id = any($1::uuid[])`,
    [orgIds],
  );
  for (const table of [
    'sales',
    'expenses',
    'inventory_movements',
    'inventory_items',
    'egg_collections',
    'livestock_events',
    'mortality_causes',
  ]) {
    await client.query(
      `delete from public.${table} where organization_id = any($1::uuid[])`,
      [orgIds],
    );
  }

  await client.query(
    'delete from public.farms where organization_id = any($1::uuid[])',
    [orgIds],
  );
  await client.query(
    'delete from public.organizations where id = any($1::uuid[])',
    [orgIds],
  );

  // L'inscription a l'equipe plateforme, avant le compte lui-meme.
  await client.query(
    'delete from app.platform_admins where user_id = any($1::uuid[])',
    [userIds],
  );

  // `auth.users` cascade vers `profiles` et `auth.identities`.
  //
  // PAR IDENTIFIANT EXPLICITE, ET RIEN D'AUTRE.
  //
  // Ce script supprimait aussi tout compte dont l'adresse finissait par le
  // domaine du jeu de test. C'etait sans danger tant que ce domaine etait
  // `@demo.wousson.local`, qui n'existe pas. Il est aujourd'hui
  // `@gmail.com` : le meme filtre effacerait n'importe quel compte Gmail de
  // la base, client reel compris.
  //
  // Une suppression par motif n'est acceptable que sur un motif qui ne peut
  // designer que du jetable. Ce n'est plus le cas, donc elle disparait.
  const removed = await client.query(
    'delete from auth.users where id = any($1::uuid[])',
    [userIds],
  );

  await client.query('commit');

  console.log(
    `\nJeu de test supprime : ${orgIds.length} organisation(s), ` +
      `${removed.rowCount} compte(s).\n`,
  );

  console.log('  Les comptes crees par une invitation pendant l exploration');
  console.log('  ne sont PAS supprimes : ce script ne les connait pas, et');
  console.log('  les deviner par leur adresse serait dangereux. Pour une');
  console.log('  table rase reelle :\n');
  console.log('    node supabase/tools/reset-database.mjs --confirm\n');
} catch (error) {
  await client.query('rollback');
  console.error('Echec :', error.code ?? '', error.message);
  console.error(
    "Rien n'a ete supprime : la transaction a ete annulee en entier.",
  );
  process.exitCode = 1;
} finally {
  await client.end();
}
