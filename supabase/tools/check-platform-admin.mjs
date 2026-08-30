// Verifie l'etat complet d'un compte administrateur plateforme.
//
// Lecture seule : n'ecrit rien.

import { connect } from '../tests/harness.mjs';

const EMAIL = process.argv[2];
if (!EMAIL) {
  console.error('usage : node check-platform-admin.mjs <adresse>');
  process.exit(1);
}

const client = await connect();

try {
  const result = await client.query(
    `select
       u.id,
       u.email,
       u.email_confirmed_at is not null            as courriel_confirme,
       u.encrypted_password is not null            as mot_de_passe_defini,
       exists (select 1 from auth.identities i
               where i.user_id = u.id and i.provider = 'email')
                                                   as identite_email,
       exists (select 1 from public.profiles p where p.id = u.id)
                                                   as profil,
       exists (select 1 from app.platform_admins a where a.user_id = u.id)
                                                   as admin_plateforme,
       (u.confirmation_token is null
        or u.recovery_token is null
        or u.email_change is null)                 as jetons_null,
       (select count(*)::int from public.organization_members m
        where m.user_id = u.id)                    as appartenances
     from auth.users u
     where u.email = $1`,
    [EMAIL],
  );

  if (result.rowCount === 0) {
    console.log(`Aucun compte pour ${EMAIL}.`);
    process.exitCode = 1;
  } else {
    const row = result.rows[0];
    const mark = (ok) => (ok ? 'oui' : 'NON');

    console.log(`\nCompte ${row.email}`);
    console.log(`  identifiant .................. ${row.id}`);
    console.log(`  courriel confirme ............ ${mark(row.courriel_confirme)}`);
    console.log(`  mot de passe defini .......... ${mark(row.mot_de_passe_defini)}`);
    console.log(`  identite email ............... ${mark(row.identite_email)}`);
    console.log(`  profil public ................ ${mark(row.profil)}`);
    console.log(`  admin plateforme ............. ${mark(row.admin_plateforme)}`);
    console.log(`  appartenances client ......... ${row.appartenances}`);
    console.log(
      `  jetons a NULL ................ ${row.jetons_null ? 'OUI, a reparer' : 'non'}`,
    );

    if (row.jetons_null) {
      console.log('\n  GoTrue echouera a la connexion. Lancer :');
      console.log(`  node repair-auth-user.mjs ${EMAIL}`);
    }
  }
} catch (error) {
  console.error('Echec :', error.code ?? '', error.message);
  process.exitCode = 1;
} finally {
  await client.end();
}
