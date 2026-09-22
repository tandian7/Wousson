// La langue du compte (ADR-022).
//
// L'application lit `profiles.locale` au demarrage et y ecrit le choix
// fait dans Parametres. Deux choses doivent tenir : une valeur que
// l'application ne connait pas n'entre pas, et personne n'ecrit la langue
// d'un autre.

import { asUser, check, expectDenied, expectEqual, group } from './harness.mjs';
import { ids } from './fixtures.mjs';

const localeOf = async (client, userId) =>
  (
    await client.query('select locale from public.profiles where id = $1', [
      userId,
    ])
  ).rows[0]?.locale;

export async function run(client) {
  group('Langue du compte : francais ou anglais');

  expectEqual(
    'un compte neuf parle francais',
    await localeOf(client, ids.aManager),
    'fr',
  );

  await asUser(client, ids.aManager, async () => {
    const ecrit = await client.query(
      `update public.profiles set locale = 'en' where id = $1`,
      [ids.aManager],
    );
    expectEqual('on choisit l anglais pour soi', ecrit.rowCount, 1);

    // 23514 : check_violation. Sans la contrainte, 'de' entrerait, et
    // l'application retomberait sur le francais sans dire pourquoi.
    for (const inconnue of ['de', 'fr-FR', '', 'EN']) {
      const code = await expectDenied(
        client,
        `update public.profiles set locale = $2 where id = $1`,
        [ids.aManager, inconnue],
      );
      expectEqual(`« ${inconnue} » est refusee`, code, '23514');
    }

    // La policy filtre la ligne : aucune erreur, aucune ligne touchee.
    const autre = await client.query(
      `update public.profiles set locale = 'en' where id = $1`,
      [ids.aOperator],
    );
    expectEqual('on n ecrit pas la langue d un collegue', autre.rowCount, 0);
  });

  expectEqual(
    'le choix est enregistre',
    await localeOf(client, ids.aManager),
    'en',
  );
  expectEqual(
    'le collegue garde la sienne',
    await localeOf(client, ids.aOperator),
    'fr',
  );

  const contrainte = await client.query(
    `select 1 from pg_constraint
      where conrelid = 'public.profiles'::regclass
        and conname = 'profiles_locale_check'`,
  );
  check('la contrainte porte son nom', contrainte.rowCount === 1);
}
