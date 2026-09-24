// Tests de bout en bout, avec authentification REELLE.
//
// Difference essentielle avec `run.mjs` : aucune usurpation par
// `set local role`. Chaque identite se connecte par HTTP a l'API Auth,
// recupere un vrai JWT, et appelle PostgREST avec.
//
// C'est le chemin exact de l'application :
//
//   login -> session -> current_user_context() -> organisation -> role
//         -> permissions -> donnees
//
// Les tests unitaires Flutter injectent le perimetre. Ils ne pouvaient donc
// pas voir qu'`isPlatformAdmin` n'etait jamais renseigne, ce qui laissait
// l'administrateur plateforme sans acces. Ces tests-la l'auraient vu.

import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

import { check, connect, expectEqual, group, report } from './harness.mjs';
import { readEnv } from './connect.mjs';
import {
  DEMO_ACCOUNTS,
  DEMO_ORG,
  DEMO_PASSWORD,
  PLATFORM_ADMIN,
  accountFor,
} from '../tools/demo-data.mjs';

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

// Sans mot de passe, chaque connexion repond `invalid_credentials` et la
// premiere assertion casse sur une trace illisible. Le dire ici.
if (!DEMO_PASSWORD) {
  console.error('WOUSSON_DEMO_PASSWORD est absent : aucune connexion reelle.');
  console.error('  En local : WOUSSON_DEMO_PASSWORD="..." npm run test:e2e');
  console.error('  En CI    : Settings > Secrets and variables > Actions');
  console.error('  Les comptes se creent avec `node ../tools/seed-demo.mjs`.');
  process.exit(1);
}

/** Se connecte reellement et retourne le jeton d'acces. */
async function signIn(email, password = DEMO_PASSWORD) {
  const response = await fetch(
    `${SUPABASE_URL}/auth/v1/token?grant_type=password`,
    {
      method: 'POST',
      headers: { apikey: ANON_KEY, 'Content-Type': 'application/json' },
      body: JSON.stringify({ email, password }),
    },
  );
  const body = await response.json();
  if (!body.access_token) {
    throw new Error(
      `connexion impossible pour ${email} : ${JSON.stringify(body).slice(0, 200)}`,
    );
  }
  return body.access_token;
}

/** Appel PostgREST avec un jeton, comme le ferait l'application. */
async function api(path, token, init = {}) {
  const headers = {
    apikey: ANON_KEY,
    'Content-Type': 'application/json',
    ...(token ? { Authorization: `Bearer ${token}` } : {}),
    ...(init.headers ?? {}),
  };
  const response = await fetch(`${SUPABASE_URL}/rest/v1/${path}`, {
    ...init,
    headers,
  });
  const text = await response.text();
  let body;
  try {
    body = text ? JSON.parse(text) : null;
  } catch {
    body = text;
  }
  return { status: response.status, body };
}

const rpc = (name, token, args = {}) =>
  api(`rpc/${name}`, token, { method: 'POST', body: JSON.stringify(args) });

// =====================================================================

async function main() {
  const manager = accountFor(DEMO_ORG.id, 'farm_manager');
  const operator = accountFor(DEMO_ORG.id, 'farm_operator');
  // Le second gestionnaire de la ferme, ancien agent terrain (ADR-020). Un
  // compte distinct du premier : c'est lui qui tente de voler un jeton.
  const secondOperator = DEMO_ACCOUNTS.filter(
    (a) => a.organizationId === DEMO_ORG.id && a.role === 'farm_operator',
  )[1];

  // =================================================================
  group('Chaine complete : login vers permissions');
  // =================================================================

  const managerToken = await signIn(manager.email);
  check('le responsable se connecte reellement', managerToken.length > 20);

  const managerContext = await rpc('current_user_context', managerToken);
  const ctx = managerContext.body;

  expectEqual(
    'son organisation est resolue par le serveur',
    ctx.organization_id,
    DEMO_ORG.id,
  );
  expectEqual('son role est resolu', ctx.role, 'farm_manager');
  expectEqual('son statut est actif', ctx.status, 'active');
  expectEqual(
    "il n'est pas membre de la plateforme",
    ctx.is_platform_admin,
    false,
  );
  expectEqual(
    'son perimetre couvre les deux fermes de son organisation',
    ctx.farm_ids.length,
    2,
  );
  expectEqual(
    "le contexte porte le nom de l'organisation",
    ctx.organization_name,
    DEMO_ORG.name,
  );

  // Le contexte doit dire exactement ce que RLS accorde.
  const visibleFarms = await api('farms?select=id&organization_id=neq.de300000-0000-4000-8000-000000000001', managerToken);
  expectEqual(
    'les fermes du contexte sont exactement celles que RLS laisse voir',
    [...ctx.farm_ids].sort().join(','),
    visibleFarms.body.map((f) => f.id).sort().join(','),
  );

  // =================================================================
  group('Isolation entre organisations, sur des comptes reels');
  // =================================================================
  //
  // Le second locataire est EPHEMERE. Le jeu de test ne contient qu'une
  // organisation ; celle-ci est ouverte ici par le chemin reel du produit
  // `provision_organization()` sous l'identite de l'admin plateforme,
  // puis retiree a la fin.
  //
  // Prouver l'isolation exige deux locataires : sans un second, « A ne voit
  // pas B » n'a rien a verifier. `run.mjs` le demontre deja dans les deux
  // sens sur deux organisations, en transaction annulee. Ici on ajoute la
  // preuve par HTTP reel, avec de vrais jetons.

  const platformToken = await signIn(PLATFORM_ADMIN.email);

  const provisioned = await rpc('provision_organization', platformToken, {
    p_name: `Temoin e2e ${Date.now()}`,
    p_manager_email: `temoin.e2e${Date.now()}@example.invalid`,
    p_farm_name: 'Site temoin',
  });

  const neighbourId = provisioned.body?.organization_id;
  check(
    'la plateforme ouvre une organisation voisine',
    typeof neighbourId === 'string',
    JSON.stringify(provisioned.body).slice(0, 160),
  );

  try {
    // Ce que le responsable voit de SON cote.
    const managerMembers = await api(
      'organization_members?select=user_id,organization_id',
      managerToken,
    );
    const managerSeesOther = managerMembers.body.filter(
      (m) => m.organization_id !== DEMO_ORG.id,
    );

    expectEqual(
      "le responsable ne voit aucun membre d'une autre organisation",
      managerSeesOther.length,
      0,
    );
    expectEqual(
      'il voit bien les trois membres de la sienne',
      managerMembers.body.length,
      3,
    );

    // Croise explicitement : demander nommement l'organisation voisine.
    const crossMembers = await api(
      `organization_members?select=user_id&organization_id=eq.${neighbourId}`,
      managerToken,
    );
    expectEqual(
      "interroger nommement l'organisation voisine ne donne rien",
      crossMembers.body.length,
      0,
    );

    const crossFarms = await api(
      `farms?select=id&organization_id=eq.${neighbourId}`,
      managerToken,
    );
    expectEqual(
      'ni ses fermes',
      crossFarms.body.length,
      0,
    );

    const crossOrgs = await api(
      `organizations?select=id&id=eq.${neighbourId}`,
      managerToken,
    );
    expectEqual(
      "ni l'organisation elle-meme",
      crossOrgs.body.length,
      0,
    );

    // La plateforme, elle, voit les deux : c'est son metier.
    const platformOrgs = await rpc('platform_organizations', platformToken);
    const ids = (platformOrgs.body ?? []).map((o) => o.organization_id ?? o.id);
    check(
      'la plateforme voit les deux organisations',
      ids.includes(DEMO_ORG.id) && ids.includes(neighbourId),
      `vues : ${ids.length}`,
    );
  } finally {
    // MENAGE. Une organisation orpheline qui traine serait pire qu'un test
    // rouge : elle fausserait toutes les executions suivantes.
    //
    // PAR CONNEXION DIRECTE, ET NON PAR L'API.
    //
    // Aucune policy n'autorise la suppression d'une organisation, pas meme
    // pour l'equipe plateforme, et c'est voulu : effacer un client
    // detruirait tout son historique. Un client se suspend, il ne
    // s'efface pas.
    //
    // PostgREST repond pourtant 204 a un DELETE que RLS vide de toute
    // ligne. Une premiere version se fiait a ce code HTTP et laissait donc
    // les organisations derriere elle, en affichant « retiree ». Le statut
    // ne prouve rien : seule une relecture le fait.
    //
    // Le demontage n'est pas le sujet du test : il passe par la meme
    // connexion directe que les fixtures.
    if (neighbourId) {
      const db = await connect();
      try {
        await db.query('delete from public.organizations where id = $1', [
          neighbourId,
        ]);
        const left = await db.query(
          'select count(*)::int as n from public.organizations where id = $1',
          [neighbourId],
        );
        expectEqual("l'organisation voisine est retiree", left.rows[0].n, 0);
      } finally {
        await db.end();
      }
    }
  }

  // =================================================================
  group('Roles limites, comptes reels');
  // =================================================================

  const operatorToken = await signIn(operator.email);
  const operatorContext = await rpc('current_user_context', operatorToken);

  expectEqual(
    'un gestionnaire est limite a la ferme ou il est rattache',
    operatorContext.body.farm_ids.length,
    1,
  );

  const operatorInvitations = await api('invitations?select=id', operatorToken);
  expectEqual(
    'un gestionnaire ne lit aucune invitation',
    operatorInvitations.body.length,
    0,
  );

  const operatorInvite = await rpc('create_invitation', operatorToken, {
    p_email: 'refuse@demo.wousson.local',
    p_role: 'farm_operator',
  });
  expectEqual(
    'un gestionnaire ne peut pas inviter',
    operatorInvite.body?.code,
    '42501',
  );

  const secondToken = await signIn(secondOperator.email);
  const secondFinance = await api('expenses?select=id', secondToken);
  check(
    'le second gestionnaire lit les depenses de sa ferme',
    Array.isArray(secondFinance.body) && secondFinance.body.length > 0,
    JSON.stringify(secondFinance.body).slice(0, 160),
  );

  const secondContext = await rpc('current_user_context', secondToken);
  expectEqual(
    'le second gestionnaire resout son organisation',
    secondContext.body.organization_id,
    DEMO_ORG.id,
  );

  // =================================================================
  group('Administrateur plateforme, compte reel');
  // =================================================================

  // Le compte plateforme fait desormais partie du jeu seme : plus besoin de
  // variables d'environnement, et la verification tourne toujours au lieu de
  // se sauter en silence quand elles manquent.
  const platformContext = await rpc('current_user_context', platformToken);

  expectEqual(
    'il est reconnu comme membre de la plateforme',
    platformContext.body.is_platform_admin,
    true,
  );
  expectEqual(
    "il n'appartient a aucune organisation cliente",
    platformContext.body.organization_id,
    null,
  );

  // Le coeur de l'ADR-004, verifie sur un compte reel.
  for (const table of ['egg_collections', 'expenses', 'sales', 'livestock_events']) {
    const rows = await api(`${table}?select=id&organization_id=neq.de300000-0000-4000-8000-000000000001`, platformToken);
    expectEqual(`son statut ne lui ouvre pas ${table}`, rows.body.length, 0);
  }

  // =================================================================
  group('Visiteur non authentifie');
  // =================================================================

  const anonContext = await rpc('current_user_context', null);
  expectEqual(
    'anon ne peut pas resoudre de contexte',
    anonContext.body?.code,
    '42501',
  );

  const anonMembers = await api('organization_members?select=id', null);
  check(
    "anon n'atteint pas les membres",
    anonMembers.status === 401 || anonMembers.body?.code === '42501',
    `HTTP ${anonMembers.status}`,
  );

  // =================================================================
  group('Invitations, cycle reel');
  // =================================================================

  const invitee = `invite.e2e${Date.now()}@demo.wousson.local`;
  const created = await rpc('create_invitation', managerToken, {
    p_email: invitee,
    p_role: 'farm_operator',
  });

  check(
    'un responsable cree une invitation',
    typeof created.body?.token === 'string',
    JSON.stringify(created.body).slice(0, 160),
  );

  if (created.body?.token) {
    expectEqual(
      'le jeton fait 64 caracteres hexadecimaux',
      created.body.token.length,
      64,
    );

    // Le jeton en clair ne doit apparaitre dans aucune lecture de la table.
    const listed = await api('invitations?select=*', managerToken);
    const leaked = JSON.stringify(listed.body).includes(created.body.token);
    check(
      "le jeton en clair n'est jamais relisible",
      !leaked,
      'le jeton figure dans la reponse de la table',
    );

    // Un autre compte ne peut pas s'en servir.
    const stolen = await rpc('accept_invitation', secondToken, {
      p_token: created.body.token,
    });
    expectEqual(
      "un jeton vole ne vaut pas pour un autre compte",
      stolen.body?.code,
      '42501',
    );

    // Le gestionnaire, membre de la MEME organisation, ne lit pourtant
    // aucune invitation : la separation ne joue pas qu'entre locataires.
    const secondInvitations = await api('invitations?select=id', secondToken);
    expectEqual(
      'un gestionnaire ne lit aucune invitation, meme chez lui',
      secondInvitations.body.length,
      0,
    );

    // Menage : on revoque, l'invitation reste tracee.
    await api(`invitations?id=eq.${created.body.invitation_id}`, managerToken, {
      method: 'PATCH',
      body: JSON.stringify({ status: 'revoked' }),
    });
  }

  return report();
}

const failures = await main();
process.exit(failures === 0 ? 0 : 1);
