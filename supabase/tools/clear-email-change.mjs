// Annule un changement d'adresse reste en attente dans `auth.users`.
//
// Une demande dont le lien n'est jamais ouvert ne s'efface pas d'elle-meme :
// GoTrue garde `email_change` rempli, et l'ecran Securite affiche
// indefiniment « Changement d adresse en attente » avec une adresse que
// plus personne n'attend (ADR-017). Le jeton, lui, expire en quelques
// heures : passe ce delai la ligne ne sert plus a rien, elle ne fait
// qu'alarmer.
//
// Sans argument : liste, sans rien ecrire.

import { connect } from '../tests/harness.mjs';

const ARG = process.argv[2];
const TOUS = ARG === '--tous';

// GoTrue lit ces colonnes dans des chaines Go non nullables : chaine vide,
// jamais NULL. Voir repair-auth-user.mjs.
const COLONNES = [
  'email_change',
  'email_change_token_new',
  'email_change_token_current',
];

const client = await connect();

try {
  const attente = await client.query(
    `select email, email_change,
            email_change_sent_at,
            extract(day from now() - email_change_sent_at)::int as jours
       from auth.users
      where coalesce(email_change, '') <> ''
      order by email_change_sent_at nulls first`,
  );

  if (attente.rowCount === 0) {
    console.log('Aucun changement d adresse en attente.');
  } else {
    console.log(`\n${attente.rowCount} changement(s) en attente :`);
    for (const row of attente.rows) {
      const age =
        row.email_change_sent_at === null
          ? 'jamais envoye'
          : `envoye il y a ${row.jours} jour(s)`;
      console.log(`  ${row.email} -> ${row.email_change}  (${age})`);
    }
  }

  if (!ARG) {
    console.log('\nPour annuler : node clear-email-change.mjs <adresse>');
    console.log('               node clear-email-change.mjs --tous');
  } else if (attente.rowCount > 0) {
    const remises = COLONNES.map((nom) => `${nom} = ''`).join(', ');
    const result = await client.query(
      `update auth.users
          set ${remises},
              email_change_sent_at = null,
              email_change_confirm_status = 0
        where coalesce(email_change, '') <> ''
          and ($1::boolean or email = $2)`,
      [TOUS, TOUS ? null : ARG],
    );

    console.log(`\n${result.rowCount} demande(s) annulee(s).`);
    if (result.rowCount === 0) {
      console.log(`Aucune demande en attente pour ${ARG}.`);
      process.exitCode = 1;
    }
  }
} catch (error) {
  console.error('Echec :', error.code ?? '', error.message);
  process.exitCode = 1;
} finally {
  await client.end();
}
