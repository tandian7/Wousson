// Repare un compte insere directement dans `auth.users`.
//
// GoTrue lit plusieurs colonnes de jetons dans des chaines Go non
// nullables. Une valeur NULL y provoque une erreur de lecture, qui remonte
// a la connexion sous la forme « Database error querying schema ».
// L'insertion doit donc poser des chaines vides, jamais NULL.

import { connect } from '../tests/harness.mjs';

const EMAIL = process.argv[2];
if (!EMAIL) {
  console.error('usage : node fix_admin.mjs <adresse@exemple.com>');
  process.exit(1);
}

const client = await connect();

const TOKEN_COLUMNS = [
  'confirmation_token',
  'recovery_token',
  'email_change_token_new',
  'email_change',
  'email_change_token_current',
  'phone_change',
  'phone_change_token',
  'reauthentication_token',
];

try {
  // On ne touche qu'aux colonnes qui existent reellement : le schema de
  // GoTrue evolue d'une version a l'autre.
  const present = await client.query(
    `select column_name from information_schema.columns
     where table_schema = 'auth' and table_name = 'users'
       and column_name = any($1::text[])`,
    [TOKEN_COLUMNS],
  );

  const columns = present.rows.map((row) => row.column_name);
  if (columns.length === 0) {
    console.log('Aucune colonne de jeton a reparer.');
  } else {
    const assignments = columns
      .map((name) => `${name} = coalesce(${name}, '')`)
      .join(', ');
    const result = await client.query(
      `update auth.users set ${assignments} where email = $1`,
      [EMAIL],
    );
    console.log(
      `${result.rowCount} compte mis a jour, ${columns.length} colonnes :`,
    );
    console.log(`  ${columns.join(', ')}`);
  }
} catch (error) {
  console.error('Echec :', error.code ?? '', error.message);
  process.exitCode = 1;
} finally {
  await client.end();
}
