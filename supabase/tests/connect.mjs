// Resolution de la connexion PostgreSQL pour les tests.
//
// La connexion directe (db.<ref>.supabase.co) est en IPv6 seul sur les
// projets recents. Le pooler Supavisor repond en IPv4 : c'est lui qu'on
// utilise, en mode session (port 5432), car les tests ont besoin de
// `set local role` et de transactions longues.
//
// Le mot de passe vient de `supabase/.env`, jamais du code ni des
// arguments de ligne de commande.

import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';

const here = dirname(fileURLToPath(import.meta.url));

export function readEnv(file, key) {
  try {
    const raw = readFileSync(file, 'utf8');
    for (const line of raw.split(/\r?\n/)) {
      const m = line.match(/^([A-Z0-9_]+)=(.*)$/);
      if (m && m[1] === key) return m[2].trim();
    }
  } catch {
    return null;
  }
  return null;
}

/**
 * Reference du projet Supabase.
 *
 * Source privilegiee : le fichier ecrit par `supabase link`. Il appartient
 * a l'outillage de la base et ne bouge pas.
 *
 * Le harnais lisait auparavant `apps/app/.env`, le fichier de
 * configuration de l'application. C'etait un couplage fragile : ce fichier
 * appartient au developpeur de l'application, pas aux tests, et sa
 * disparition rendait toute la suite inutilisable.
 */
function resolveProjectRef() {
  const fromEnv = process.env.SUPABASE_PROJECT_REF;
  if (fromEnv) return fromEnv;

  try {
    const linked = readFileSync(
      join(here, '..', '.temp', 'project-ref'),
      'utf8',
    ).trim();
    if (linked) return linked;
  } catch {
    // Projet non lie : on tente les sources suivantes.
  }

  const url =
    process.env.SUPABASE_URL ??
    readEnv(join(here, '..', '..', 'apps', 'app', '.env'), 'SUPABASE_URL');
  if (url) return new URL(url).hostname.split('.')[0];

  throw new Error(
    'Projet Supabase introuvable. Lancer `supabase link --project-ref <ref>`, ' +
      'ou definir SUPABASE_PROJECT_REF.',
  );
}

export function buildConfig() {
  const password =
    process.env.SUPABASE_DB_PASSWORD ??
    readEnv(join(here, '..', '.env'), 'SUPABASE_DB_PASSWORD');

  if (!password) {
    throw new Error(
      'SUPABASE_DB_PASSWORD introuvable. Le renseigner dans supabase/.env ' +
        "ou dans l'environnement.",
    );
  }

  const ref = resolveProjectRef();

  return {
    ref,
    user: `postgres.${ref}`,
    password,
    database: 'postgres',
    port: 5432,
    ssl: { rejectUnauthorized: false },
    // Les tests ouvrent une transaction et la laissent ouverte le temps de
    // toutes leurs assertions. Une coupure silencieuse les ferait passer
    // pour des succes : on prefere un echec net.
    statement_timeout: 30_000,
    connectionTimeoutMillis: 20_000,
  };
}

/** Hotes pooler candidats, essayes dans l'ordre. */
export const POOLER_HOSTS = [
  'aws-0-eu-central-1.pooler.supabase.com',
  'aws-1-eu-central-1.pooler.supabase.com',
];
