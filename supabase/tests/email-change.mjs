// Changement d'adresse de connexion, de bout en bout.
//
// ECRIT REELLEMENT, contrairement a `run.mjs` : GoTrue ne participe pas aux
// transactions de PostgreSQL, et le parcours entier consiste justement a
// regarder ce qu'il ecrit. Le compte d'essai est cree ici et supprime a la
// fin, quoi qu'il arrive.
//
// CE QU'IL PROUVE, ET QUE RIEN D'AUTRE NE PEUT PROUVER :
//
//   1. le jeton range par GoTrue n'est PAS prefixe `pkce_` -- c'est la
//      cause premiere du bogue, et elle ne se voit qu'en base ;
//   2. la confirmation ne rend AUCUNE session -- ni `access_token` ni
//      `refresh_token` dans la reponse ;
//   3. l'adresse bascule sur le MEME compte : meme identifiant, meme
//      profil, meme role ;
//   4. AUCUN compte n'est cree ;
//   5. la session ouverte avant la demande est toujours valable apres.
//
// LE JETON EST LU EN BASE, PAS DANS UNE BOITE AUX LETTRES. C'est la valeur
// exacte que le courriel transporte -- `{{ .TokenHash }}` rend
// `email_change_token_new` tel quel. Passer par un vrai SMTP ferait
// dependre le test du delai de distribution de Brevo, pour la meme preuve.
//
// PREALABLE : les deux fonctions doivent etre deployees.
//
//   supabase functions deploy request-email-change
//   supabase functions deploy confirm-email-change

import { randomUUID } from 'node:crypto';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

import { check, connect, expectEqual, group, report } from './harness.mjs';
import { readEnv } from './connect.mjs';

const here = dirname(fileURLToPath(import.meta.url));
const appEnv = join(here, '..', '..', 'apps', 'app', '.env');

const SUPABASE_URL = process.env.SUPABASE_URL ?? readEnv(appEnv, 'SUPABASE_URL');
const ANON_KEY =
  process.env.SUPABASE_ANON_KEY ?? readEnv(appEnv, 'SUPABASE_ANON_KEY');

if (!SUPABASE_URL || !ANON_KEY) {
  console.error(
    'SUPABASE_URL et SUPABASE_ANON_KEY sont requis. Les renseigner dans ' +
      "apps/app/.env ou dans l'environnement.",
  );
  process.exit(1);
}

const INSTANCE = '00000000-0000-0000-0000-000000000000';
const MOT_DE_PASSE = `Essai-${randomUUID().slice(0, 12)}`;

/// `.invalid` est reserve par le RFC 2606 : aucun message ne peut y partir.
const marque = randomUUID().slice(0, 8);
const ANCIENNE = `essai-${marque}@wousson-essai.invalid`;
const NOUVELLE = `essai-${marque}-bis@wousson-essai.invalid`;

const compteId = randomUUID();

/** Cree un compte utilisable par l'API Auth. Voir `tools/seed-demo.mjs`. */
async function creerCompte(client) {
  await client.query(
    `insert into auth.users (
       id, instance_id, aud, role, email, encrypted_password,
       email_confirmed_at, created_at, updated_at,
       raw_app_meta_data, raw_user_meta_data,
       confirmation_token, recovery_token, email_change_token_new,
       email_change, email_change_token_current, phone_change,
       phone_change_token, reauthentication_token
     ) values (
       $1, $2, 'authenticated', 'authenticated', $3,
       extensions.crypt($4, extensions.gen_salt('bf')),
       now(), now(), now(),
       '{"provider":"email","providers":["email"]}'::jsonb,
       '{"full_name":"Compte d essai"}'::jsonb,
       '', '', '', '', '', '', '', ''
     )`,
    [compteId, INSTANCE, ANCIENNE, MOT_DE_PASSE],
  );

  await client.query(
    `insert into auth.identities (
       provider_id, user_id, identity_data, provider, created_at, updated_at
     ) values ($1::text, $2::uuid, $3::jsonb, 'email', now(), now())`,
    [compteId, compteId, JSON.stringify({ sub: compteId, email: ANCIENNE })],
  );
}

async function supprimerCompte(client) {
  await client.query('delete from auth.users where id = $1', [compteId]);
}

/** Etat du compte tel que GoTrue le voit. */
async function lireCompte(client) {
  const { rows } = await client.query(
    `select email,
            email_change,
            email_change_token_new     as jeton_new,
            email_change_token_current as jeton_courant,
            coalesce(email_change_confirm_status, 0) as statut
     from auth.users where id = $1`,
    [compteId],
  );
  return rows[0] ?? null;
}

async function compterComptes(client) {
  const { rows } = await client.query(
    'select count(*)::int as n from auth.users',
  );
  return rows[0].n;
}

/** Connexion reelle : rend le jeton d'acces. */
async function seConnecter(email, password) {
  const reponse = await fetch(
    `${SUPABASE_URL}/auth/v1/token?grant_type=password`,
    {
      method: 'POST',
      headers: { apikey: ANON_KEY, 'Content-Type': 'application/json' },
      body: JSON.stringify({ email, password }),
    },
  );
  return { statut: reponse.status, corps: await reponse.json() };
}

/** Appel d'une Edge Function, comme le ferait l'application. */
async function fonction(nom, corps, jeton) {
  const reponse = await fetch(`${SUPABASE_URL}/functions/v1/${nom}`, {
    method: 'POST',
    headers: {
      apikey: ANON_KEY,
      'Content-Type': 'application/json',
      ...(jeton ? { Authorization: `Bearer ${jeton}` } : {}),
    },
    body: JSON.stringify(corps),
  });
  const texte = await reponse.text();
  let parse;
  try {
    parse = texte ? JSON.parse(texte) : null;
  } catch {
    parse = texte;
  }
  return { statut: reponse.status, corps: parse, brut: texte };
}

const client = await connect();
let comptesAvant = 0;

try {
  comptesAvant = await compterComptes(client);
  await creerCompte(client);

  group('Le compte d essai se connecte');

  const connexion = await seConnecter(ANCIENNE, MOT_DE_PASSE);
  expectEqual('la connexion aboutit', connexion.statut, 200);

  const jeton = connexion.corps.access_token;
  check('une session est ouverte', !!jeton);

  if (!jeton) {
    report();
    throw new Error('sans session, la suite ne prouve rien');
  }

  group('La demande passe par le serveur');

  const refus = await fonction(
    'request-email-change',
    { email: NOUVELLE, password: 'ce-n-est-pas-le-bon' },
    jeton,
  );

  // LE MOT DE PASSE EST LA PREMIERE BARRIERE. Sans elle, un poste laisse
  // deverrouille suffirait a deplacer l'adresse de connexion, donc a
  // prendre le compte.
  expectEqual('un mot de passe faux est refuse', refus.statut, 403);
  expectEqual(
    'et il est refuse pour ce qu il est',
    refus.corps?.code,
    'invalid_password',
  );

  const apresRefus = await lireCompte(client);
  expectEqual(
    'un refus ne laisse aucune demande derriere lui',
    apresRefus.email_change,
    '',
  );

  const demande = await fonction(
    'request-email-change',
    { email: NOUVELLE, password: MOT_DE_PASSE },
    jeton,
  );

  expectEqual('la demande aboutit', demande.statut, 200);
  expectEqual(
    'elle nomme l adresse en attente',
    demande.corps?.pending_email,
    NOUVELLE,
  );

  group('Ce que GoTrue a range');

  const enAttente = await lireCompte(client);

  expectEqual(
    'l adresse de connexion n a pas bouge',
    enAttente.email,
    ANCIENNE,
  );
  expectEqual('la nouvelle adresse attend', enAttente.email_change, NOUVELLE);
  check('un jeton a ete emis', enAttente.jeton_new.length > 0);

  // LA CAUSE PREMIERE DU BOGUE, ET ELLE NE SE VOIT QU ICI. Le SDK Dart
  // joignait un `code_challenge` : GoTrue rangeait alors `pkce_...`, un
  // jeton verifiable par le seul navigateur ayant fait la demande. Ni le
  // serveur ni un autre appareil ne pouvaient s'en servir.
  check(
    'le jeton n est pas un jeton PKCE',
    !enAttente.jeton_new.startsWith('pkce_'),
    enAttente.jeton_new.startsWith('pkce_')
      ? 'jeton prefixe pkce_ : la demande est repassee par le SDK'
      : '',
  );

  const doubleConfirmation = enAttente.jeton_courant.length > 0;
  if (doubleConfirmation) {
    console.log(
      '\n  note : « Secure email change » est actif sur ce projet. ' +
        'Les deux moities sont confirmees ci-dessous.',
    );
  }

  group('La confirmation ne rend aucune session');

  // Le jeton lu en base est exactement ce que `{{ .TokenHash }}` met dans
  // le courriel.
  const confirmation = await fonction('confirm-email-change', {
    token_hash: enAttente.jeton_new,
  });

  const attenduSurUneMoitie = doubleConfirmation ? 409 : 200;
  expectEqual(
    'la premiere confirmation repond ce qu on attend',
    confirmation.statut,
    attenduSurUneMoitie,
  );

  if (doubleConfirmation) {
    expectEqual(
      'une moitie sur deux se dit, elle ne se tait pas',
      confirmation.corps?.code,
      'pending_other_confirmation',
    );

    const moitie = await lireCompte(client);
    expectEqual(
      'a mi-chemin, la connexion se fait toujours avec l ancienne',
      moitie.email,
      ANCIENNE,
    );

    const seconde = await fonction('confirm-email-change', {
      token_hash: moitie.jeton_courant,
    });
    expectEqual('la seconde confirmation aboutit', seconde.statut, 200);
    confirmation.brut += seconde.brut;
  }

  // AUCUNE SESSION NE SORT DE LA. C'est toute la difference avec le flux
  // livre par Supabase, ou le navigateur repartait connecte.
  for (const interdit of ['access_token', 'refresh_token', 'provider_token']) {
    check(
      `la reponse ne porte pas « ${interdit} »`,
      !confirmation.brut.includes(interdit),
    );
  }

  group('Le compte a change d adresse, et rien d autre');

  const apres = await lireCompte(client);

  expectEqual('l adresse de connexion est la nouvelle', apres.email, NOUVELLE);
  expectEqual('plus rien n attend', apres.email_change, '');

  expectEqual(
    'aucun compte n a ete cree',
    await compterComptes(client),
    comptesAvant + 1,
  );

  const { rows: profil } = await client.query(
    'select id, email from public.profiles where id = $1',
    [compteId],
  );
  expectEqual('le profil est le meme', profil[0]?.id, compteId);
  expectEqual(
    'et son reflet d adresse a suivi',
    profil[0]?.email,
    NOUVELLE,
  );

  group('L ancienne adresse ne connecte plus, la nouvelle si');

  const ancienne = await seConnecter(ANCIENNE, MOT_DE_PASSE);
  check(
    'l ancienne adresse est refusee',
    ancienne.statut === 400 || ancienne.statut === 401,
    `statut ${ancienne.statut}`,
  );

  const nouvelle = await seConnecter(NOUVELLE, MOT_DE_PASSE);
  expectEqual('la nouvelle adresse connecte', nouvelle.statut, 200);
  expectEqual(
    'et c est le meme compte, avec le meme identifiant',
    nouvelle.corps?.user?.id,
    compteId,
  );

  group('La session ouverte avant la demande a survecu');

  // ELLE NE DOIT PAS AVOIR ETE FERMEE. Changer d'adresse n'est pas une
  // reprise en main : deconnecter les appareils de quelqu'un qui corrige
  // une faute de frappe serait une punition.
  const survivante = await fetch(`${SUPABASE_URL}/auth/v1/user`, {
    headers: { apikey: ANON_KEY, Authorization: `Bearer ${jeton}` },
  });
  expectEqual('le jeton d avant est toujours accepte', survivante.status, 200);
  const porte = await survivante.json();
  expectEqual('et il designe le meme compte', porte?.id, compteId);
} finally {
  await supprimerCompte(client);
  await client.end();
}

report();
