// Un membre ferme son propre compte (ADR-039).
//
// Ce fichier eprouve la moitie PostgreSQL : l'appartenance retiree, le
// profil vide sauf le nom, le dernier responsable refuse. L'autre moitie,
// la suppression douce du compte par GoTrue, ne participe a aucune
// transaction et ne se prouve pas ici.
//
// Tout se passe dans un point de sauvegarde annule a la fin.

import { asAnon, asUser, check, expectEqual, group } from './harness.mjs';
import { ids } from './fixtures.mjs';

const DENIED = '42501';
const REFUSED = '22023';

async function attempt(client, sql, params = []) {
  await client.query('savepoint call');
  try {
    const result = await client.query(sql, params);
    await client.query('release savepoint call');
    return { ok: true, value: result.rows[0] };
  } catch (error) {
    await client.query('rollback to savepoint call');
    await client.query('release savepoint call');
    return { ok: false, code: error.code, message: error.message };
  }
}

/** Ce que fait la fonction Edge, mot de passe verifie. */
function close(client, userId) {
  return attempt(client, 'select public.close_account($1) as v', [userId]);
}

async function count(client, sql, params) {
  return (await client.query(sql, params)).rows[0].n;
}

function memberships(client, userId) {
  return count(
    client,
    'select count(*)::int as n from public.organization_members where user_id = $1',
    [userId],
  );
}

export async function run(client) {
  await client.query('savepoint fermeture_de_compte');
  try {
    await runInside(client);
  } finally {
    await client.query('rollback to savepoint fermeture_de_compte');
    await client.query('release savepoint fermeture_de_compte');
  }
}

async function runInside(client) {
  // ===================================================================
  group('Fermeture de compte : le passage par le serveur est obligatoire');
  // ===================================================================

  const direct = await asUser(client, ids.aOperator, () =>
    close(client, ids.aOperator),
  );
  check(
    'un membre ne ferme pas son compte par un appel direct',
    !direct.ok &&
      direct.code === DENIED &&
      (direct.message ?? '').includes(
        'permission denied for function close_account',
      ),
    direct.ok ? 'ACCEPTE' : `${direct.code} ${direct.message ?? ''}`,
  );

  // Le pire cas : fermer le compte d'un autre.
  const voisin = await asUser(client, ids.bManager, () =>
    close(client, ids.aOperator),
  );
  check(
    'ni celui d’un autre',
    !voisin.ok && voisin.code === DENIED,
    voisin.code ?? 'ACCEPTE',
  );

  const anonyme = await asAnon(client, () => close(client, ids.aOperator));
  check(
    'un appel anonyme non plus',
    !anonyme.ok && anonyme.code === DENIED,
    anonyme.code ?? 'ACCEPTE',
  );
  expectEqual(
    'aucun refus ne retire l’appartenance',
    await memberships(client, ids.aOperator),
    1,
  );

  // ===================================================================
  group('Fermeture de compte : qui ne peut pas');
  // ===================================================================

  const equipe = await close(client, ids.platform);
  check(
    'un compte de l’équipe ne se ferme pas par ce chemin',
    !equipe.ok && equipe.code === DENIED,
    equipe.code ?? 'accepte',
  );

  // `aDisabled` est responsable, mais desactive : il ne compte pas.
  const dernier = await close(client, ids.aManager);
  check(
    'le dernier responsable actif est refusé',
    !dernier.ok && dernier.code === REFUSED,
    dernier.code ?? 'accepte',
  );
  expectEqual(
    'le refus dit quoi faire',
    dernier.message,
    'dernier responsable actif : demandez la suppression de l’organisation, ou nommez d’abord un autre responsable',
  );
  expectEqual(
    'il reste membre',
    await memberships(client, ids.aManager),
    1,
  );

  // ===================================================================
  group('Fermeture de compte : un gestionnaire s’en va');
  // ===================================================================

  await client.query(
    `insert into public.profiles (id, full_name, phone, avatar_path, email)
     values ($1, 'Mamadou Sonde', '+224620000000', $2, 'operator.a@test.invalid')
     on conflict (id) do update
       set full_name = excluded.full_name, phone = excluded.phone,
           avatar_path = excluded.avatar_path, email = excluded.email`,
    [ids.aOperator, `${ids.aOperator}/photo.jpg`],
  );
  const signe = await attempt(
    client,
    'update public.expenses set created_by = $1 where id = $2',
    [ids.aOperator, ids.expenseA1],
  );
  check('une dépense porte son nom', signe.ok, signe.message ?? '');

  const ferme = await close(client, ids.aOperator);
  check('le gestionnaire ferme son compte', ferme.ok, ferme.message ?? '');
  expectEqual(
    'le chemin de la photo repart, pour qu’elle soit effacée',
    ferme.value?.v.avatar_path,
    `${ids.aOperator}/photo.jpg`,
  );

  expectEqual(
    'il n’est plus membre',
    await memberships(client, ids.aOperator),
    0,
  );
  expectEqual(
    'ni rattaché à une ferme',
    await count(
      client,
      'select count(*)::int as n from public.farm_members where user_id = $1',
      [ids.aOperator],
    ),
    0,
  );

  const profil = (
    await client.query(
      'select full_name, phone, avatar_path, email from public.profiles where id = $1',
      [ids.aOperator],
    )
  ).rows[0];
  expectEqual('son nom reste', profil?.full_name, 'Mamadou Sonde');
  expectEqual('son téléphone est effacé', profil?.phone, null);
  expectEqual('sa photo aussi', profil?.avatar_path, null);
  expectEqual('et son adresse', profil?.email, null);

  expectEqual(
    'sa dépense lui reste attribuée',
    (
      await client.query('select created_by from public.expenses where id = $1', [
        ids.expenseA1,
      ])
    ).rows[0]?.created_by,
    ids.aOperator,
  );
  expectEqual(
    'la ligne du compte reste, pour que cette référence tienne',
    await count(client, 'select count(*)::int as n from auth.users where id = $1', [
      ids.aOperator,
    ]),
    1,
  );

  const trace = await client.query(
    `select actor_user_id, before_data->>'full_name' as name,
            before_data->>'account_closed' as closed
       from public.audit_log
      where entity_type = 'organization_member' and entity_id = $1
        and action = 'delete' and organization_id = $2
      order by id desc limit 1`,
    [ids.aOperator, ids.orgA],
  );
  expectEqual('le départ est journalisé, par lui', trace.rows[0]?.actor_user_id, ids.aOperator);
  expectEqual('avec son nom', trace.rows[0]?.name, 'Mamadou Sonde');
  expectEqual('et comme une fermeture', trace.rows[0]?.closed, 'true');

  expectEqual(
    'ses collègues restent membres',
    await memberships(client, ids.aOperator2),
    1,
  );

  // La fonction Edge rappelle apres un echec de GoTrue.
  const encore = await close(client, ids.aOperator);
  check('une seconde fermeture ne casse rien', encore.ok, encore.message ?? '');

  // ===================================================================
  group('Fermeture de compte : un responsable part s’il en reste un');
  // ===================================================================

  await client.query(
    `update public.organization_members
        set role = 'farm_manager', duties = array[]::public.member_duty[]
      where user_id = $1 and organization_id = $2`,
    [ids.aOperator2, ids.orgA],
  );

  const part = await close(client, ids.aManager);
  check('avec un second responsable, le premier peut partir', part.ok, part.message ?? '');
  expectEqual('il n’est plus membre', await memberships(client, ids.aManager), 0);

  const seul = await close(client, ids.aOperator2);
  check(
    'celui qui reste devient le dernier, et ne part pas',
    !seul.ok && seul.code === REFUSED,
    seul.code ?? 'accepte',
  );
}
