// Controle de parite entre la couche permissions Flutter et les
// politiques RLS de PostgreSQL.
//
// Le probleme qu'il resout : la matrice Dart decide de ce que l'interface
// affiche, les policies decident de ce qui est reellement permis. Si les
// deux divergent, on obtient soit un bouton qui mene a une erreur, soit,
// bien pire, un bouton masque sur une operation en realite autorisee.
//
// Ici, pour chaque permission ayant une contrepartie en base, on interroge
// PostgreSQL role par role et on compare a ce que dit la matrice Dart. La
// matrice provient de `supabase/tests/generated/permission_matrix.json`,
// ecrite par `flutter test`.

import { readFileSync, existsSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

import { asUser, check, expectEqual, group } from './harness.mjs';
import { ids } from './fixtures.mjs';

const here = dirname(fileURLToPath(import.meta.url));
const MATRIX_PATH = join(here, 'generated', 'permission_matrix.json');

/**
 * Permissions sans contrepartie directe en base, avec la raison.
 *
 * Toute permission absente a la fois des sondes et de cette liste fait
 * echouer le controle : on ne veut pas qu'une permission passe entre les
 * mailles par simple oubli.
 */
const WITHOUT_PROBE = {
  'dashboard.read':
    "agregation cote interface, construite a partir de tables deja sondees",
  'reports.read':
    "agregation cote interface, construite a partir de tables deja sondees",
  'billing.manage':
    "operation serveur : subscriptions n'a aucune policy d'ecriture, par conception",
};

/**
 * Sonde SQL par permission.
 *
 *   read   : autorise si la requete retourne au moins une ligne
 *   write  : autorise si l'insertion aboutit
 *   update : autorise si la mise a jour touche au moins une ligne
 */
function buildProbes() {
  return {
    'organizations.read': {
      kind: 'read',
      sql: 'select 1 from public.organizations where id = $1',
      params: [ids.orgA],
    },
    'organizations.manage': {
      kind: 'update',
      sql: 'update public.organizations set timezone = timezone where id = $1',
      params: [ids.orgA],
    },
    // La fonction EST la sonde : il n'y a pas de policy a interroger,
    // puisque `organizations_update` reste reservee a la plateforme. Ce
    // qui compte est qu'elle refuse exactement les roles que la matrice
    // Dart refuse.
    'organizations.settings': {
      kind: 'write',
      sql: 'select public.set_operational_settings(30)',
      params: [],
    },
    'farms.read': {
      kind: 'read',
      sql: 'select 1 from public.farms where organization_id = $1',
      params: [ids.orgA],
    },
    'farms.create': {
      kind: 'write',
      sql: `insert into public.farms (organization_id, name)
            values ($1, 'sonde-parite')`,
      params: [ids.orgA],
    },
    'farms.update': {
      kind: 'update',
      sql: `update public.farms set location = 'sonde' where id = $1`,
      params: [ids.farmA1],
    },
    'users.read': {
      kind: 'read',
      sql: 'select 1 from public.organization_members where organization_id = $1',
      params: [ids.orgA],
    },
    'users.manage': {
      kind: 'update',
      sql: `update public.organization_members set status = 'active'
            where user_id = $1`,
      params: [ids.aInvited],
    },
    'invitations.read': {
      kind: 'read',
      sql: 'select 1 from public.invitations where organization_id = $1',
      params: [ids.orgA],
    },
    'invitations.manage': {
      kind: 'write',
      // La ferme est obligatoire pour un gestionnaire : le role decide du
      // rattachement, et le trigger `invitations_scope_guard` le tient.
      sql: `insert into public.invitations
              (organization_id, farm_id, email, role, token_hash, expires_at)
            values ($1, $2, 'sonde@test.invalid', 'farm_operator',
                    'sonde-' || gen_random_uuid(), now() + interval '7 days')`,
      params: [ids.orgA, ids.farmA1],
    },
    // La fonction est la sonde. Elle repose la valeur deja en place : le
    // droit est verifie sans changer le profil sonde (ADR-024).
    'users.self_operate': {
      kind: 'write',
      sql: `select public.set_self_operates(coalesce(
              (select om.also_operates from public.organization_members om
                where om.user_id = auth.uid() and om.status = 'active'
                limit 1), false))`,
      params: [],
    },
    // `houses.*` et `flocks.*` ont disparu : la ferme porte le cheptel,
    // il n'y a plus ni batiment ni lot (ADR-009).
    'livestock.read': {
      kind: 'read',
      sql: 'select 1 from public.livestock_events where organization_id = $1',
      params: [ids.orgA],
    },
    'livestock.mortality.create': {
      kind: 'write',
      sql: `insert into public.livestock_events
              (organization_id, farm_id, category, event_type, quantity,
               occurred_on, operation_id)
            values ($1, $2, 'layer', 'mortality', 1, date '2026-04-01',
                    gen_random_uuid())`,
      params: [ids.orgA, ids.farmA1],
    },
    'livestock.movement.create': {
      kind: 'write',
      sql: `insert into public.livestock_events
              (organization_id, farm_id, category, event_type, quantity,
               occurred_on, operation_id)
            values ($1, $2, 'layer', 'culling', 5, date '2026-04-01',
                    gen_random_uuid())`,
      params: [ids.orgA, ids.farmA1],
    },
    // La fonction est la sonde. `run` pose les poussins dont elle a besoin.
    'livestock.laying_start.create': {
      kind: 'write',
      sql: `select public.record_laying_start(
              $1, 1, date '2026-04-01', gen_random_uuid())`,
      params: [ids.farmA1],
    },
    'production.read': {
      kind: 'read',
      sql: 'select 1 from public.egg_collections where organization_id = $1',
      params: [ids.orgA],
    },
    'production.create': {
      kind: 'write',
      sql: `insert into public.egg_collections
              (organization_id, farm_id, collection_date, trays,
               operation_id)
            values ($1, $2, date '2026-04-01', 20, gen_random_uuid())`,
      params: [ids.orgA, ids.farmA1],
    },
    'production.update': {
      kind: 'update',
      sql: `update public.egg_collections set notes = 'sonde' where id = $1`,
      params: [ids.collectionA1],
    },
    'inventory.read': {
      kind: 'read',
      sql: 'select 1 from public.inventory_items where organization_id = $1',
      params: [ids.orgA],
    },
    'inventory.create': {
      kind: 'write',
      sql: `insert into public.inventory_movements
              (organization_id, farm_id, item_id, movement_type, quantity,
               occurred_on, operation_id)
            values ($1, $2, $3, 'purchase', 10, date '2026-04-01',
                    gen_random_uuid())`,
      params: [ids.orgA, ids.farmA1, ids.itemA1],
    },
    'inventory.consume': {
      kind: 'write',
      sql: `insert into public.inventory_movements
              (organization_id, farm_id, item_id, movement_type, quantity,
               occurred_on, operation_id)
            values ($1, $2, $3, 'consumption', 10, date '2026-04-01',
                    gen_random_uuid())`,
      params: [ids.orgA, ids.farmA1, ids.itemA1],
    },
    'inventory.update': {
      kind: 'update',
      sql: `update public.inventory_items set unit = 'kg' where id = $1`,
      params: [ids.itemA1],
    },
    'finance.read': {
      kind: 'read',
      sql: 'select 1 from public.expenses where organization_id = $1',
      params: [ids.orgA],
    },
    'finance.create': {
      kind: 'write',
      sql: `insert into public.expenses
              (organization_id, farm_id, category, amount, currency,
               incurred_on, operation_id)
            values ($1, $2, 'other', 1000, 'GNF', date '2026-04-01',
                    gen_random_uuid())`,
      params: [ids.orgA, ids.farmA1],
    },
    'finance.approve': {
      kind: 'update',
      sql: `update public.expenses set status = 'confirmed' where id = $1`,
      params: [ids.expenseA1],
    },
    // La fonction EST la sonde : `period_closures` n'a aucune policy
    // d'ecriture, `close_period` est le seul chemin. Un mois de 2019 est
    // choisi a dessein, il precede toute donnee des fixtures, donc la
    // regle d'ordre ne s'y oppose pas, et la sonde ne mesure que le role.
    'finance.close': {
      kind: 'write',
      sql: `select public.close_period($1, date '2019-01-01')`,
      params: [ids.farmA1],
    },
    'billing.read': {
      kind: 'read',
      sql: 'select 1 from public.subscriptions where organization_id = $1',
      params: [ids.orgA],
    },
    // LA FONCTION EST LA SONDE, comme pour `organizations.settings` :
    // `subscription_payments` n'a aucune policy d'ecriture, donc il n'y a
    // pas de policy a interroger. Ce qui compte est qu'elle refuse
    // exactement les roles que la matrice Dart refuse, le gestionnaire
    // compris, qui tient les comptes de la ferme mais pas l'abonnement de
    // l'organisation.
    'billing.pay': {
      kind: 'write',
      sql: `select public.start_subscription_checkout('standard', 'orange_money')`,
      params: [],
    },
    'audit.read': {
      kind: 'read',
      sql: 'select 1 from public.audit_log where organization_id = $1',
      params: [ids.orgA],
    },
    // `sync.read` n'est plus sonde : la file de synchronisation et sa
    // table ont ete retirees (ADR-008).
    //
    // Chacun lit son propre profil, y compris l'equipe plateforme qui
    // n'appartient a aucune organisation. C'est ce que verifie cette
    // sonde : elle ne porte que sur la ligne de l'appelant.
    'profile.read': {
      kind: 'read',
      sql: 'select 1 from public.profiles where id = (select auth.uid())',
      params: [],
    },
  };
}

/** Les utilisateurs de test, par nom de role de la matrice. */
const USER_FOR_ROLE = {
  farm_manager: () => ids.aManager,
  farm_operator: () => ids.aOperator,
  // Le meme responsable, drapeau leve le temps de la sonde (ADR-024).
  farm_manager_also_operates: () => ids.aManager,
  platform_admin: () => ids.platform,
};

/** Profils qui ne sont pas un role : le drapeau a lever avant de sonder. */
const PROFILE_FLAG = {
  farm_manager_also_operates: ids.aManager,
};

async function setFlag(client, userId, value) {
  await client.query(
    `update public.organization_members set also_operates = $2
      where user_id = $1`,
    [userId, value],
  );
}

/** La base autorise-t-elle reellement cette operation pour ce role ? */
async function databaseAllows(client, probe) {
  await client.query('savepoint parity');
  try {
    const result = await client.query(probe.sql, probe.params);
    if (probe.kind === 'read' || probe.kind === 'update') {
      return result.rowCount > 0;
    }
    return true;
  } catch (error) {
    // 42501 : refus par RLS ou absence de droit. Toute autre erreur est un
    // defaut de la sonde elle-meme, qu'il faut voir plutot que masquer.
    if (error.code === '42501') return false;
    throw new Error(
      `sonde invalide (${error.code}) : ${error.message.split('\n')[0]}`,
    );
  } finally {
    await client.query('rollback to savepoint parity');
    await client.query('release savepoint parity');
  }
}

export async function run(client) {
  group('Parite interface / base de donnees');

  if (!existsSync(MATRIX_PATH)) {
    check(
      'la matrice des permissions Flutter est disponible',
      false,
      'fichier absent. Lancer d\'abord : cd apps/app && flutter test',
    );
    return;
  }

  const matrix = JSON.parse(readFileSync(MATRIX_PATH, 'utf8'));
  const probes = buildProbes();

  // LA SONDE `billing.pay` A BESOIN D'UN FOURNISSEUR PROPOSE. Le paiement en
  // ligne est suspendu en production (20260921100000) ; la permission, elle,
  // reste a verifier. Remis en l'etat apres les sondes : les suites
  // suivantes partagent la transaction et verifient l'etat de production.
  const {
    rows: [{ is_client_selectable: proposeAvant }],
  } = await client.query(
    `select is_client_selectable from public.payment_providers
     where code = 'orange_money'`,
  );
  await client.query(
    `update public.payment_providers set is_client_selectable = true
     where code = 'orange_money'`,
  );

  // Sans poussins, la mise en ponte serait refusee pour la quantite, pas
  // pour le droit. Retires apres les sondes.
  const {
    rows: [{ id: poussinsDeSonde }],
  } = await client.query(
    `insert into public.livestock_events
       (organization_id, farm_id, category, event_type, quantity,
        occurred_on, operation_id)
     values ($1, $2, 'chick', 'arrival', 5, date '2026-03-15',
             gen_random_uuid())
     returning id`,
    [ids.orgA, ids.farmA1],
  );

  // Aucune permission ne doit echapper au controle.
  const covered = new Set([
    ...Object.keys(probes),
    ...Object.keys(WITHOUT_PROBE),
  ]);
  const uncovered = matrix.permissions.filter((p) => !covered.has(p));
  expectEqual(
    'toute permission est sondee ou explicitement exemptee',
    uncovered.join(', ') || 'aucune',
    'aucune',
  );

  // Aucune sonde ne doit viser une permission disparue.
  const known = new Set(matrix.permissions);
  const stale = Object.keys(probes).filter((p) => !known.has(p));
  expectEqual(
    'aucune sonde ne vise une permission inexistante',
    stale.join(', ') || 'aucune',
    'aucune',
  );

  let divergences = 0;

  for (const [roleName, getUserId] of Object.entries(USER_FOR_ROLE)) {
    const declared = new Set(matrix.roles[roleName] ?? []);
    const flagged = PROFILE_FLAG[roleName];
    if (flagged) await setFlag(client, flagged, true);

    await asUser(client, getUserId(), async () => {
      for (const [permission, probe] of Object.entries(probes)) {
        const flutterSays = declared.has(permission);
        const databaseSays = await databaseAllows(client, probe);

        if (flutterSays !== databaseSays) {
          divergences += 1;
          check(
            `${roleName} / ${permission}`,
            false,
            flutterSays
              ? "l'interface l'autorise, la base le refuse : bouton menant a une erreur"
              : "l'interface le masque, la base l'autorise : fonction inaccessible sans raison",
          );
        }
      }
    });

    if (flagged) await setFlag(client, flagged, false);
  }

  await client.query(
    `update public.payment_providers set is_client_selectable = $1
     where code = 'orange_money'`,
    [proposeAvant],
  );
  await client.query('delete from public.livestock_events where id = $1', [
    poussinsDeSonde,
  ]);

  check(
    `les ${Object.keys(USER_FOR_ROLE).length} profils concordent sur les ${Object.keys(probes).length} permissions sondees`,
    divergences === 0,
    divergences === 0 ? '' : `${divergences} divergence(s)`,
  );

  for (const [permission, reason] of Object.entries(WITHOUT_PROBE)) {
    check(`${permission} : sans sonde, ${reason}`, known.has(permission));
  }
}
