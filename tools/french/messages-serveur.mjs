// Reecrit en francais correct les messages que PostgreSQL leve.
//
// POURQUOI CES MESSAGES COMPTENT. `user_message.dart` laisse passer TEL
// QUEL tout message ecrit par le projet : c'est la seule information qui
// permette a l'exploitant de faire quelque chose. « abonnement echu : la
// saisie est suspendue » s'affiche donc mot pour mot sur son ecran, au
// meme titre qu'un libelle de bouton.
//
// POURQUOI L'OUTIL LIT LA BASE, PAS LES MIGRATIONS. Une signature a pu
// etre remplacee, supprimee, recreee : les 47 migrations ne disent pas ce
// qui vit aujourd'hui. `pg_get_functiondef` le dit. La migration produite
// recree donc l'etat reel, accents en plus -- et un depot rejoue depuis
// zero arrive au meme endroit, puisque les migrations anterieures ont deja
// pose ces memes corps.
//
// CE QU'IL NE TOUCHE PAS : le corps des fonctions. Ni les identifiants, ni
// les commentaires SQL, ni le SQL lui-meme. Seules les chaines levees par
// `raise` et celles passees a `using message`.
//
//   node tools/french/messages-serveur.mjs            rapport, n'ecrit rien
//   node tools/french/messages-serveur.mjs --write    ecrit la migration

import { readdirSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

import { franciser } from './vocabulaire.mjs';
// `connect` porte deja la recherche de pooler et la lecture de
// `supabase/.env` ; et `pg` ne se resout que depuis `supabase/tests`.
import { connect } from '../../supabase/tests/harness.mjs';

const WRITE = process.argv.includes('--write');
const ici = dirname(fileURLToPath(import.meta.url));

/** Les chaines qu'un `raise` envoie au client. */
const LEVEES = [
  /(raise\s+(?:exception|invalid_parameter_value|check_violation|insufficient_privilege|no_data_found|unique_violation)\s+)'((?:[^']|'')*)'/gi,
  /(using\s+(?:message|hint|detail)\s*=\s*)'((?:[^']|'')*)'/gi,
];

/**
 * Traduit une chaine SQL, echappement compris.
 *
 * `l''adresse` porte deux apostrophes parce que SQL en exige deux pour en
 * ecrire une. Une fois l'apostrophe typographique posee, l'echappement n'a
 * plus lieu d'etre : `l’adresse` s'ecrit tel quel.
 */
function traduire(brut) {
  const francais = franciser(brut.replaceAll("''", "'"));
  return francais.replaceAll("'", "''");
}

const client = await connect();
const corrigees = [];
const rapport = [];

try {
  const { rows } = await client.query(`
    select n.nspname as schema,
           p.proname  as nom,
           pg_get_function_identity_arguments(p.oid) as args,
           pg_get_functiondef(p.oid) as def
      from pg_proc p
      join pg_namespace n on n.oid = p.pronamespace
     where n.nspname in ('public', 'app')
       and p.prokind = 'f'
     order by n.nspname, p.proname
  `);

  for (const row of rows) {
    let def = row.def;
    let change = false;

    for (const re of LEVEES) {
      def = def.replace(re, (entier, avant, message) => {
        const neuf = traduire(message);
        if (neuf === message) return entier;
        change = true;
        rapport.push(
          `${row.schema}.${row.nom}\n  - ${message}\n  + ${neuf}`,
        );
        return `${avant}'${neuf}'`;
      });
    }

    if (change) corrigees.push({ ...row, def });
  }

  console.log(rapport.join('\n'));
  console.log(
    `\n${rapport.length} message(s) dans ${corrigees.length} fonction(s).`,
  );

  if (!WRITE) {
    console.log('\nRien ecrit. Relancer avec --write pour poser la migration.');
  } else {
    // L'ORDRE PRIME SUR L'HEURE. Une migration se joue dans l'ordre de son
    // nom ; l'heure courante peut tomber AVANT la derniere posee, et la
    // nouvelle s'appliquerait alors trop tot -- sur des fonctions qui
    // n'existent pas encore.
    const dossier = join(ici, '..', '..', 'supabase', 'migrations');
    const existantes = readdirSync(dossier)
      .filter((f) => /^\d{14}_/.test(f))
      .sort();
    const derniere = existantes[existantes.length - 1].slice(0, 14);
    const maintenant = new Date()
      .toISOString()
      .replace(/[-:T]/g, '')
      .slice(0, 14);
    const horodatage =
      maintenant > derniere ? maintenant : String(BigInt(derniere) + 1n);

    const chemin = join(
      dossier,
      `${horodatage}_les_messages_du_serveur_parlent_francais.sql`,
    );

    const entete = [
      '-- Les messages du serveur portent leurs accents.',
      '--',
      "-- CES PHRASES S'AFFICHENT CHEZ LE CLIENT. `user_message.dart` laisse",
      '-- passer tel quel tout message ecrit par le projet : lui seul dit a',
      "-- l'exploitant ce qu'il peut faire. « abonnement echu : la saisie est",
      '-- suspendue » etait donc lu mot pour mot, sans un accent.',
      '--',
      '-- AUCUNE MIGRATION ANTERIEURE N EST MODIFIEE. Chaque fonction est',
      '-- recreee par `create or replace`, dans son etat du jour, message',
      '-- corrige. Le corps ne change pas d une virgule : seules les chaines',
      '-- levees par `raise` sont touchees.',
      '--',
      '-- Produit par `tools/french/messages-serveur.mjs`, qui lit',
      '-- `pg_get_functiondef` plutot que les migrations : une signature a pu',
      '-- etre remplacee ou supprimee en chemin, et seule la base le sait.',
      '',
    ].join('\n');

    const corps = corrigees
      .map((f) => `-- ${f.schema}.${f.nom}\n${f.def};\n`)
      .join('\n');

    writeFileSync(chemin, entete + '\n' + corps, 'utf8');
    console.log(`\nMigration ecrite : ${chemin}`);
  }
} finally {
  await client.end();
}
