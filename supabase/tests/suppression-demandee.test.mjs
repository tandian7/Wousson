// La suppression se demande (ADR-026).
//
// Le responsable demande, a trente jours pour se raviser, et l'equipe ne
// peut rien effacer qui n'ait ete demande. Tout se passe dans un point de
// sauvegarde annule a la fin : les suites suivantes retrouvent les deux
// organisations sans demande.
//
// `now()` EST FIGE dans une transaction : le temps qui passe se simule en
// reculant la date de la demande, pas en attendant.

import { asAnon, asUser, check, expectEqual, group } from './harness.mjs';
import { ids } from './fixtures.mjs';

const DENIED = '42501';
const REFUSED = '22023';

const orgC = 'f1000000-0000-4000-8000-000000000001';
const cManager = 'f1000000-0000-4000-8000-00000000cc01';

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
function requestFor(client, userId) {
  return attempt(
    client,
    'select public.request_organization_deletion($1) as v',
    [userId],
  );
}

async function requestedAt(client, orgId) {
  const { rows } = await client.query(
    `select deletion_requested_at as at, deletion_requested_by as by
       from public.organizations where id = $1`,
    [orgId],
  );
  return rows[0];
}

/** Recule la demande, comme si `days` jours avaient passe. */
async function age(client, orgId, days) {
  await client.query(`select set_config('wousson.deletion_request', 'on', true)`);
  await client.query(
    `update public.organizations
        set deletion_requested_at = now() - make_interval(days => $2)
      where id = $1`,
    [orgId, days],
  );
  await client.query(`select set_config('wousson.deletion_request', 'off', true)`);
}

function deleteOrg(client, orgId, name) {
  return asUser(client, ids.platform, () =>
    attempt(client, 'select public.delete_organization($1, $2) as v', [
      orgId,
      name,
    ]),
  );
}

export async function run(client) {
  await client.query('savepoint suppression_demandee');
  try {
    await runInside(client);
  } finally {
    await client.query('rollback to savepoint suppression_demandee');
    await client.query('release savepoint suppression_demandee');
  }
}

async function runInside(client) {
  const names = (
    await client.query(
      'select id, name from public.organizations where id = any($1)',
      [[ids.orgA, ids.orgB]],
    )
  ).rows;
  const nameA = names.find((r) => r.id === ids.orgA).name;
  const nameB = names.find((r) => r.id === ids.orgB).name;

  // ===================================================================
  group('Suppression demandée : la demande exige le passage par le serveur');
  // ===================================================================

  // Le mot de passe n'est verifie que par la fonction Edge. Si le client
  // pouvait appeler la fonction SQL, une session volee suffirait.
  const direct = await asUser(client, ids.aManager, () =>
    requestFor(client, ids.aManager),
  );
  check(
    'le responsable ne pose pas la demande par un appel direct',
    !direct.ok &&
      direct.code === DENIED &&
      (direct.message ?? '').includes(
        'permission denied for function request_organization_deletion',
      ),
    direct.ok ? 'ACCEPTE' : `${direct.code} ${direct.message ?? ''}`,
  );

  const anonyme = await asAnon(client, () => requestFor(client, ids.aManager));
  check(
    'un appel anonyme non plus',
    !anonyme.ok && anonyme.code === DENIED,
    anonyme.code ?? 'ACCEPTE',
  );

  for (const [libelle, userId] of [
    ['un gestionnaire', ids.aOperator],
    ['l’équipe plateforme', ids.platform],
    ['un membre suspendu', ids.aSuspended],
    ['un responsable désactivé', ids.aDisabled],
  ]) {
    const refus = await requestFor(client, userId);
    check(
      `${libelle} ne demande pas la suppression`,
      !refus.ok && refus.code === DENIED,
      refus.code ?? 'accepte',
    );
  }
  expectEqual(
    'aucun refus ne pose de demande',
    (await requestedAt(client, ids.orgA)).at,
    null,
  );

  // ===================================================================
  group('Suppression demandée : le responsable demande');
  // ===================================================================

  const demande = await requestFor(client, ids.aManager);
  check('la demande du responsable est posée', demande.ok, demande.message ?? '');

  const posee = await requestedAt(client, ids.orgA);
  check('l’organisation porte la date de la demande', posee.at !== null);
  expectEqual('et celui qui l’a faite', posee.by, ids.aManager);

  const delai = await client.query(
    `select (($1::jsonb->>'effective_at')::timestamptz
             - ($1::jsonb->>'requested_at')::timestamptz) = interval '30 days' as ok`,
    [JSON.stringify(demande.value?.v ?? {})],
  );
  expectEqual('l’échéance est à trente jours', delai.rows[0].ok, true);

  expectEqual(
    'l’organisation voisine n’est pas touchée',
    (await requestedAt(client, ids.orgB)).at,
    null,
  );

  const trace = await client.query(
    `select count(*)::int as n from public.audit_log
      where organization_id = $1
        and action = 'update'
        and after_data->>'deletion_requested_by' = $2`,
    [ids.orgA, ids.aManager],
  );
  check('la demande est journalisée', trace.rows[0].n >= 1, `${trace.rows[0].n} ligne`);

  // Deux appareils, ou un double appui : la premiere date tient.
  await age(client, ids.orgA, 5);
  const avant = (await requestedAt(client, ids.orgA)).at;
  const seconde = await requestFor(client, ids.aManager);
  check('une seconde demande passe', seconde.ok, seconde.message ?? '');
  expectEqual(
    'elle ne repousse pas l’échéance',
    (await requestedAt(client, ids.orgA)).at?.getTime(),
    avant?.getTime(),
  );

  // ===================================================================
  group('Suppression demandée : tous les membres la voient');
  // ===================================================================

  for (const [libelle, userId] of [
    ['le responsable', ids.aManager],
    ['un gestionnaire', ids.aOperator],
  ]) {
    const etat = await asUser(client, userId, () =>
      attempt(client, 'select public.organization_deletion_status() as v'),
    );
    check(
      `${libelle} lit la demande et son échéance`,
      etat.ok &&
        etat.value.v.requested_at !== null &&
        etat.value.v.effective_at !== null,
      etat.message ?? JSON.stringify(etat.value),
    );
  }

  const voisin = await asUser(client, ids.bManager, () =>
    attempt(client, 'select public.organization_deletion_status() as v'),
  );
  expectEqual(
    'le responsable voisin ne voit aucune demande',
    voisin.value?.v.requested_at,
    null,
  );

  // `ids.orphan` a rejoint l'organisation A dans une suite precedente :
  // il ne prouverait rien ici.
  for (const [libelle, userId] of [
    ['un membre suspendu', ids.aSuspended],
    ['l’équipe plateforme', ids.platform],
  ]) {
    const sansOrg = await asUser(client, userId, () =>
      attempt(client, 'select public.organization_deletion_status() as v'),
    );
    check(
      `${libelle} n’a rien à lire`,
      !sansOrg.ok && sansOrg.code === DENIED,
      sansOrg.code ?? 'accepte',
    );
  }

  // ===================================================================
  group('Suppression demandée : l’équipe ne décide pas à la place du client');
  // ===================================================================

  const forcee = await asUser(client, ids.platform, () =>
    attempt(
      client,
      `update public.organizations
          set deletion_requested_at = now() - interval '40 days'
        where id = $1`,
      [ids.orgB],
    ),
  );
  check(
    'l’équipe ne pose pas la date à la main',
    !forcee.ok && forcee.code === DENIED,
    forcee.ok ? 'ACCEPTE' : forcee.code,
  );

  const vieillie = await asUser(client, ids.platform, () =>
    attempt(
      client,
      `update public.organizations
          set deletion_requested_at = now() - interval '40 days'
        where id = $1`,
      [ids.orgA],
    ),
  );
  check(
    'ni ne vieillit une demande en cours',
    !vieillie.ok && vieillie.code === DENIED,
    vieillie.ok ? 'ACCEPTE' : vieillie.code,
  );

  // Le garde ne gene pas les autres colonnes.
  const autre = await asUser(client, ids.platform, () =>
    attempt(
      client,
      'update public.organizations set timezone = timezone where id = $1',
      [ids.orgA],
    ),
  );
  check('l’équipe modifie toujours le reste', autre.ok, autre.message ?? '');

  const sansDemande = await deleteOrg(client, ids.orgB, nameB);
  check(
    'une organisation qui n’a rien demandé ne s’efface pas',
    !sansDemande.ok && sansDemande.code === REFUSED,
    sansDemande.ok ? 'EFFACEE' : sansDemande.code,
  );
  expectEqual(
    'le refus dit pourquoi',
    sansDemande.message,
    'le responsable de cette organisation n’a pas demandé sa suppression',
  );

  const tropTot = await deleteOrg(client, ids.orgA, nameA);
  check(
    'pendant le délai, l’organisation ne s’efface pas',
    !tropTot.ok && tropTot.code === REFUSED,
    tropTot.ok ? 'EFFACEE' : tropTot.code,
  );
  check(
    'le refus donne la date',
    /^le délai d’annulation court encore : suppression possible à partir du \d{2}\/\d{2}\/\d{4}$/.test(
      tropTot.message ?? '',
    ),
    tropTot.message ?? '',
  );

  await age(client, ids.orgA, 29);
  const veille = await deleteOrg(client, ids.orgA, nameA);
  check(
    'au vingt-neuvième jour, toujours pas',
    !veille.ok && veille.code === REFUSED,
    veille.ok ? 'EFFACEE' : veille.code,
  );

  // ===================================================================
  group('Suppression demandée : le responsable se ravise');
  // ===================================================================

  for (const [libelle, userId] of [
    ['un gestionnaire', ids.aOperator],
    ['l’équipe plateforme', ids.platform],
    ['un membre suspendu', ids.aSuspended],
  ]) {
    const refus = await asUser(client, userId, () =>
      attempt(client, 'select public.cancel_organization_deletion()'),
    );
    check(
      `${libelle} n’annule pas la demande`,
      !refus.ok && refus.code === DENIED,
      refus.code ?? 'accepte',
    );
  }
  check(
    'la demande tient après ces refus',
    (await requestedAt(client, ids.orgA)).at !== null,
  );

  const annule = await asUser(client, ids.aManager, () =>
    attempt(client, 'select public.cancel_organization_deletion() as v'),
  );
  check('le responsable annule', annule.ok, annule.message ?? '');
  const retiree = await requestedAt(client, ids.orgA);
  expectEqual('la date est retirée', retiree.at, null);
  expectEqual('et son auteur aussi', retiree.by, null);

  const encore = await asUser(client, ids.aManager, () =>
    attempt(client, 'select public.cancel_organization_deletion() as v'),
  );
  check('annuler une seconde fois ne casse rien', encore.ok, encore.message ?? '');

  // Une demande annulee ne laisse aucun droit derriere elle, meme vieille.
  const apresAnnulation = await deleteOrg(client, ids.orgA, nameA);
  check(
    'une demande annulée n’autorise plus la suppression',
    !apresAnnulation.ok && apresAnnulation.code === REFUSED,
    apresAnnulation.ok ? 'EFFACEE' : apresAnnulation.code,
  );

  // ===================================================================
  group('Suppression demandée : délai échu, l’équipe exécute');
  // ===================================================================

  await requestFor(client, ids.aManager);
  await age(client, ids.orgA, 31);

  const mauvaisNom = await deleteOrg(client, ids.orgA, 'un autre nom');
  check(
    'le nom reste exigé',
    !mauvaisNom.ok && mauvaisNom.code === REFUSED,
    mauvaisNom.ok ? 'EFFACEE' : mauvaisNom.code,
  );

  const faite = await deleteOrg(client, ids.orgA, nameA);
  check('passé trente jours, l’organisation est supprimée', faite.ok, faite.message ?? '');
  const reste = await client.query(
    'select count(*)::int as n from public.organizations where id = $1',
    [ids.orgA],
  );
  expectEqual('elle n’existe plus', reste.rows[0].n, 0);
  expectEqual('elle dit combien de comptes sont partis', faite.value?.v.accounts_deleted > 0, true);

  const comptes = async (liste) =>
    (
      await client.query(
        'select count(*)::int as n from auth.users where id = any($1)',
        [liste],
      )
    ).rows[0].n;
  expectEqual(
    'les comptes de ses membres partent avec elle',
    await comptes([ids.aManager, ids.aOperator, ids.aSuspended]),
    0,
  );
  expectEqual(
    'ceux de l’organisation voisine et de l’équipe restent',
    await comptes([ids.bManager, ids.platform]),
    2,
  );

  // ===================================================================
  group('Suppression demandée : une coquille vide s’efface sans demande');
  // ===================================================================

  await client.query(
    `insert into public.organizations (id, name, slug)
     values ($1, 'Inscription abandonnée', 'test-coquille')`,
    [orgC],
  );
  await client.query(
    `insert into auth.users
       (id, instance_id, aud, role, email, email_confirmed_at)
     values ($1, '00000000-0000-0000-0000-000000000000', 'authenticated',
             'authenticated', 'coquille@test.invalid', now())`,
    [cManager],
  );
  await client.query(
    `insert into public.organization_members
       (organization_id, user_id, role, status, duties)
     values ($1, $2, 'farm_manager', 'active', array[]::public.member_duty[])`,
    [orgC, cManager],
  );
  const coquille = await deleteOrg(client, orgC, 'Inscription abandonnée');
  check(
    'une organisation qui n’a rien saisi est supprimée',
    coquille.ok,
    coquille.message ?? '',
  );
  // Personne n'a demande que ce compte disparaisse.
  expectEqual(
    'son compte reste, et peut créer une autre organisation',
    (
      await client.query(
        'select count(*)::int as n from auth.users where id = $1',
        [cManager],
      )
    ).rows[0].n,
    1,
  );
}
