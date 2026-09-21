// Le francais traverse la base sans perdre un caractere.
//
// POURQUOI CE TEST EXISTE. L'application a longtemps ecrit ses libelles
// sans accent, et l'explication la plus facile etait « la base les mange ».
// Elle ne les mangeait pas : c'etait une habitude d'ecriture. Mais tant
// que personne ne l'avait mesure, l'hypothese restait ouverte, et chaque
// accent nouveau pouvait etre soupconne.
//
// Ce test ferme la question, et il la garde fermee : si un jour un
// encodage change -- serveur, connexion, colonne, pilote -- l'aller-retour
// echoue ici avant que le nom d'un eleveur ne rentre estropie en base.
//
// CE QU'IL VERIFIE VRAIMENT : l'egalite octet pour octet apres un tour
// complet, et la longueur en CARACTERES. Une base qui compterait en octets
// rendrait 33 au lieu de 31 pour une phrase accentuee, et toute limite de
// colonne se declencherait deux caracteres trop tot.

import { check, expectEqual, group } from './harness.mjs';

/** Les phrases a faire voyager. Elles couvrent tout ce que le produit ecrit. */
const PHRASES = [
  'L’utilisateur a créé une nouvelle donnée.',
  'Les paramètres de sécurité ont été modifiés.',
  'Événement créé avec succès.',
  'Êtes-vous sûr de vouloir supprimer cet élément ?',
  'L’adresse e-mail a été modifiée.',
  // Le terrain : des noms guineens, et les alveoles du produit.
  'Aïssatou Condé a livré 12 alvéoles d’œufs.',
  // Les lettres que le latin-1 perd en premier.
  'àâäæçéèêëîïôöœùûüÿ ÀÂÄÆÇÉÈÊËÎÏÔÖŒÙÛÜŸ',
  // Les signes typographiques francais.
  '« Réglé » — l’écart est de 3 %.',
];

export async function run(client) {
  // ===================================================================
  group('Encodage de la base');
  // ===================================================================

  const encodage = await client.query(
    `select pg_encoding_to_char(encoding) as base,
            current_setting('server_encoding')  as serveur,
            current_setting('client_encoding')  as client
       from pg_database where datname = current_database()`,
  );
  const { base, serveur, client: cote } = encodage.rows[0];

  expectEqual('la base est en UTF8', base, 'UTF8');
  expectEqual('le serveur parle UTF8', serveur, 'UTF8');
  expectEqual('la connexion parle UTF8', cote, 'UTF8');

  // ===================================================================
  group('Aller-retour d’une phrase francaise');
  // ===================================================================

  for (const phrase of PHRASES) {
    // Le parametre part en binaire et revient : c'est exactement le chemin
    // d'une saisie de l'application, via PostgREST.
    const retour = await client.query(
      `select $1::text as texte,
              length($1::text) as caracteres,
              octet_length($1::text) as octets`,
      [phrase],
    );
    const { texte, caracteres, octets } = retour.rows[0];

    check(
      `intact : « ${phrase.slice(0, 40)} »`,
      texte === phrase,
      texte === phrase ? '' : `obtenu « ${texte} »`,
    );
    expectEqual(
      `compte en caracteres, pas en octets : « ${phrase.slice(0, 24)} »`,
      Number(caracteres),
      [...phrase].length,
    );
    check(
      'la phrase accentuee pese plus d’octets que de caracteres',
      Number(octets) > Number(caracteres),
      `${octets} octets pour ${caracteres} caracteres`,
    );
  }

  // ===================================================================
  group('Aller-retour par une vraie colonne');
  // ===================================================================

  // UNE COLONNE, PAS SEULEMENT UN PARAMETRE. Un `select $1` ne traverse ni
  // le stockage ni le collationnement ; une ferme nommee en francais, si.
  const nom = 'Ferme d’Aïssatou — Coyah « Œufs »';

  await client.query('savepoint unicode');
  const ecrit = await client.query(
    `insert into public.farms (organization_id, name, is_active)
     select organization_id, $1, true from public.farms limit 1
     returning name, length(name) as caracteres`,
    [nom],
  );
  await client.query('rollback to savepoint unicode');
  await client.query('release savepoint unicode');

  check(
    'une ferme nommee en francais ressort telle quelle',
    ecrit.rows[0].name === nom,
    ecrit.rows[0].name === nom ? '' : `obtenu « ${ecrit.rows[0].name} »`,
  );
  expectEqual(
    'sa longueur se compte en caracteres',
    Number(ecrit.rows[0].caracteres),
    [...nom].length,
  );

  // ===================================================================
  group('Le tri connait l’alphabet francais');
  // ===================================================================

  // « Écart » se range entre « Eau » et « Effectif », pas apres « Zebre ».
  // Un tri qui classerait sur les octets renverrait les accents a la fin,
  // et une liste de fermes deviendrait illisible des le premier « É ».
  const tri = await client.query(
    `select mot from (values ('Zèbre'), ('Écart'), ('Eau'), ('Effectif'))
            as t(mot)
      order by mot`,
  );
  expectEqual(
    'l’ordre alphabetique place les accents a leur rang',
    tri.rows.map((r) => r.mot).join(' '),
    'Eau Écart Effectif Zèbre',
  );
}
