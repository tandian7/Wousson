// Cree un compte administrateur plateforme Wousson.
//
// Ecriture reelle, hors transaction annulee : c'est un compte destine a
// durer. Le mot de passe est genere ici et affiche une seule fois.

import { randomBytes, randomUUID } from 'node:crypto';

import { connect } from '../tests/harness.mjs';

const EMAIL = process.argv[2];
if (!EMAIL) {
  console.error('usage : node create-platform-admin.mjs <adresse> [note]');
  process.exit(1);
}

// La note etait ecrite en dur a 'compte de test', ce que le premier compte
// reel de l'equipe n'est pas.
const NOTE = process.argv[3] ?? 'compte administrateur Wousson';

/** Mot de passe lisible, sans caracteres ambigus. */
function generatePassword() {
  const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789';
  const bytes = randomBytes(24);
  return Array.from(bytes, (b) => alphabet[b % alphabet.length]).join('');
}

const password = generatePassword();
const userId = randomUUID();
const client = await connect();

try {
  await client.query('begin');

  const existing = await client.query(
    'select id from auth.users where email = $1',
    [EMAIL],
  );
  if (existing.rowCount > 0) {
    console.log(`Un compte existe deja pour ${EMAIL}. Rien n'a ete cree.`);
    await client.query('rollback');
    await client.end();
    process.exit(0);
  }

  // `email_confirmed_at` est renseigne : sans lui, GoTrue refuse la
  // connexion tant que le courriel n'est pas confirme, et aucun courriel
  // n'est envoye par une insertion directe.
  await client.query(
    `insert into auth.users (
       id, instance_id, aud, role, email, encrypted_password,
       email_confirmed_at, created_at, updated_at,
       raw_app_meta_data, raw_user_meta_data
     ) values (
       $1, '00000000-0000-0000-0000-000000000000',
       'authenticated', 'authenticated', $2,
       extensions.crypt($3, extensions.gen_salt('bf')),
       now(), now(), now(),
       '{"provider":"email","providers":["email"]}'::jsonb,
       $4::jsonb
     )`,
    [userId, EMAIL, password, JSON.stringify({ full_name: 'Admin Wousson' })],
  );

  // GoTrue exige une identite pour la connexion par mot de passe.
  await client.query(
    // `email` est une colonne generee a partir de `identity_data` : elle
    // ne s'insere pas.
    `insert into auth.identities (
       provider_id, user_id, identity_data, provider,
       last_sign_in_at, created_at, updated_at
     ) values ($1::text, $2::uuid, $3::jsonb, 'email', null, now(), now())`,
    [userId, userId, JSON.stringify({ sub: userId, email: EMAIL })],
  );

  // Equipe plateforme. Table du schema prive `app`, inatteignable par
  // l'API cliente.
  await client.query(
    `insert into app.platform_admins (user_id, note)
     values ($1, $2)`,
    [userId, NOTE],
  );

  const profile = await client.query(
    'select full_name from public.profiles where id = $1',
    [userId],
  );

  await client.query('commit');

  console.log('\nCompte administrateur plateforme cree.\n');
  console.log(`  adresse       ${EMAIL}`);
  console.log(`  mot de passe  ${password}`);
  console.log(`  identifiant   ${userId}`);
  console.log(
    `  profil        ${profile.rowCount === 1 ? 'cree par le trigger' : 'ABSENT'}`,
  );
  console.log('\nCe mot de passe ne sera plus affiche. A changer apres le');
  console.log('premier acces, depuis le tableau de bord Supabase.\n');
} catch (error) {
  await client.query('rollback');
  console.error('Echec :', error.code ?? '', error.message);
  process.exitCode = 1;
} finally {
  await client.end();
}
