// Change le mot de passe d'un compte, directement en base.
//
// Ecriture reelle. A reserver aux comptes de test : pour un compte reel,
// passer par la reinitialisation par courriel, qui ne fait transiter le
// mot de passe nulle part.

import { connect } from '../tests/harness.mjs';

const [email, password] = process.argv.slice(2);
if (!email || !password) {
  console.error('usage : node set-user-password.mjs <adresse> <mot de passe>');
  process.exit(1);
}

const client = await connect();

try {
  const result = await client.query(
    `update auth.users
     set encrypted_password = extensions.crypt($2, extensions.gen_salt('bf')),
         updated_at = now()
     where email = $1
     returning id`,
    [email, password],
  );

  if (result.rowCount === 0) {
    console.error(`Aucun compte pour ${email}.`);
    process.exitCode = 1;
  } else {
    console.log(`Mot de passe change pour ${email}.`);
    console.log(`  identifiant  ${result.rows[0].id}`);
  }
} catch (error) {
  console.error('Echec :', error.code ?? '', error.message);
  process.exitCode = 1;
} finally {
  await client.end();
}
