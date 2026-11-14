// Suppression definitive d'une ferme ou d'une organisation.
//
// LE PLUS DESTRUCTIF DU PRODUIT. Ces deux fonctions effacent des annees de
// saisies sans retour possible. Ce fichier verifie les trois choses qui
// empechent une catastrophe :
//
//   1. aucun role client ne peut les appeler ;
//   2. le nom doit etre confirme exactement ;
//   3. la trace d'audit survit a la suppression.
//
// Plus une quatrieme, moins spectaculaire mais tout aussi couteuse : que
// la suppression ABOUTISSE quand elle est legitime. Les enfants d'une
// ferme sont en `on delete restrict` ; un ordre de purge incomplet
// laisserait l'administrateur devant une erreur PostgreSQL illisible.

import {
  asAnon,
  asUser,
  check,
  expectEqual,
  group,
} from './harness.mjs';
import { ids } from './fixtures.mjs';

const DENIED = '42501';
const REFUSED = '22023';

async function callOrCode(client, sql, params = []) {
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

export async function run(client) {
  // ===================================================================
  group('Suppression definitive : reservee a l equipe plateforme');
  // ===================================================================

  const clients = [
    ['un responsable', ids.aManager],
    ['un gestionnaire', ids.aOperator],
    ['un second gestionnaire', ids.aOperator2],
  ];

  for (const [label, userId] of clients) {
    await asUser(client, userId, async () => {
      const farm = await callOrCode(
        client,
        'select public.delete_farm($1, $2) as v',
        [ids.farmA1, 'Ferme A1'],
      );
      check(
        `${label} ne supprime aucune ferme`,
        !farm.ok && farm.code === DENIED,
        `attendu ${DENIED}, obtenu ${farm.code ?? 'succes'}`,
      );

      const org = await callOrCode(
        client,
        'select public.delete_organization($1, $2) as v',
        [ids.orgA, 'Organisation A'],
      );
      check(
        `${label} ne supprime aucune organisation`,
        !org.ok && org.code === DENIED,
        `attendu ${DENIED}, obtenu ${org.code ?? 'succes'}`,
      );
    });
  }

  // ===================================================================
  group('Le nom doit etre confirme');
  // ===================================================================

  await asUser(client, ids.platform, async () => {
    const wrong = await callOrCode(
      client,
      'select public.delete_farm($1, $2) as v',
      [ids.farmA1, 'un nom qui n est pas le bon'],
    );
    check(
      'un nom qui ne correspond pas arrete la suppression',
      !wrong.ok && wrong.code === REFUSED,
      `attendu ${REFUSED}, obtenu ${wrong.code ?? 'succes'}`,
    );

    const empty = await callOrCode(
      client,
      'select public.delete_farm($1, $2) as v',
      [ids.farmA1, ''],
    );
    check(
      'un nom vide ne suffit pas',
      !empty.ok && empty.code === REFUSED,
      `attendu ${REFUSED}, obtenu ${empty.code ?? 'succes'}`,
    );

    const missing = await callOrCode(
      client,
      'select public.delete_farm($1, $2) as v',
      ['00000000-0000-0000-0000-000000000000', 'peu importe'],
    );
    check(
      'une ferme inexistante est refusee, pas ignoree',
      !missing.ok && missing.code === REFUSED,
      `attendu ${REFUSED}, obtenu ${missing.code ?? 'succes'}`,
    );
  });
  // ===================================================================
  group('Une ferme chargee se supprime entierement');
  // ===================================================================

  // COMPTE HORS SESSION, et c'est indispensable : un platform_admin ne lit
  // aucune donnee metier (ADR-004). Compter sous son identite renverrait
  // zero avant comme apres, et l'assertion ne prouverait rien.
  const before = await client.query(
    `select
       (select count(*) from public.sales where farm_id = $1)            as sales,
       (select count(*) from public.expenses where farm_id = $1)         as expenses,
       (select count(*) from public.egg_collections where farm_id = $1)  as collections,
       (select count(*) from public.livestock_events where farm_id = $1) as events,
       (select count(*) from public.inventory_items where farm_id = $1)  as items,
       (select name from public.farms where id = $1)                     as name`,
    [ids.farmA1],
  );
  const farm = before.rows[0];

  check(
    'la ferme de test porte bien des donnees',
    Number(farm.sales) + Number(farm.expenses) + Number(farm.collections) > 0,
    'sans donnees, ce test ne prouverait pas que la purge fonctionne',
  );

  await asUser(client, ids.platform, async () => {
    const done = await callOrCode(
      client,
      'select public.delete_farm($1, $2) as v',
      [ids.farmA1, farm.name],
    );
    check(
      'la ferme est supprimee malgre ses enregistrements',
      done.ok,
      done.message ?? '',
    );
  });

  const after = await client.query(
    `select
       (select count(*) from public.farms where id = $1)                    as farms,
       (select count(*) from public.sales where farm_id = $1)               as sales,
       (select count(*) from public.expenses where farm_id = $1)            as expenses,
       (select count(*) from public.egg_collections where farm_id = $1)     as collections,
       (select count(*) from public.livestock_events where farm_id = $1)    as events,
       (select count(*) from public.inventory_items where farm_id = $1)     as items,
       (select count(*) from public.inventory_movements where farm_id = $1) as movements`,
    [ids.farmA1],
  );

  for (const [key, value] of Object.entries(after.rows[0])) {
    expectEqual(`plus aucun enregistrement : ${key}`, Number(value), 0);
  }

  // ===================================================================
  group('La trace survit a ce qu elle decrit');
  // ===================================================================

  const trace = await client.query(
    `select action, entity_type, is_platform_actor, farm_id,
            before_data->>'name' as name
       from public.audit_log
      where entity_type = 'farm' and entity_id = $1
      order by id desc
      limit 1`,
    [ids.farmA1],
  );

  check(
    'la suppression de la ferme est journalisee',
    trace.rows.length === 1,
    'aucune entree d audit apres la suppression',
  );

  if (trace.rows.length === 1) {
    const entry = trace.rows[0];
    expectEqual('action journalisee', entry.action, 'delete');
    expectEqual('acteur plateforme', entry.is_platform_actor, true);
    check(
      'le nom de la ferme disparue reste lisible',
      typeof entry.name === 'string' && entry.name.length > 0,
      'la trace ne dit pas ce qui a ete supprime',
    );
    check(
      'la trace garde la ferme, qui n existe plus',
      entry.farm_id === ids.farmA1,
      'farm_id perdu : la trace ne se rattache plus a rien',
    );
  }

  // ===================================================================
  group('Une organisation emporte ses fermes et ses membres');
  // ===================================================================

  const orgBefore = await client.query(
    `select name,
            (select count(*) from public.farms where organization_id = $1) as farms,
            (select count(*) from public.organization_members
              where organization_id = $1) as members
       from public.organizations where id = $1`,
    [ids.orgB],
  );
  const org = orgBefore.rows[0];

  check(
    'l organisation de test porte bien une ferme et des membres',
    Number(org.farms) > 0 && Number(org.members) > 0,
    'sans contenu, la cascade ne serait pas eprouvee',
  );

  // Une organisation qui a saisi ne s'efface qu'a la demande de son
  // responsable, delai echu (ADR-026). Le parcours est eprouve dans
  // `suppression-demandee.test.mjs` ; ici on ne pose que la condition.
  await client.query('select public.request_organization_deletion($1)', [
    ids.bManager,
  ]);
  await client.query(`select set_config('wousson.deletion_request', 'on', true)`);
  await client.query(
    `update public.organizations
        set deletion_requested_at = now() - interval '31 days'
      where id = $1`,
    [ids.orgB],
  );
  await client.query(`select set_config('wousson.deletion_request', 'off', true)`);

  await asUser(client, ids.platform, async () => {
    const done = await callOrCode(
      client,
      'select public.delete_organization($1, $2) as v',
      [ids.orgB, org.name],
    );
    check('l organisation est supprimee', done.ok, done.message ?? '');
  });

  const orgAfter = await client.query(
    `select
       (select count(*) from public.organizations where id = $1)             as orgs,
       (select count(*) from public.farms where organization_id = $1)        as farms,
       (select count(*) from public.organization_members
         where organization_id = $1)                                         as members,
       (select count(*) from public.invitations where organization_id = $1)  as invitations,
       (select count(*) from public.subscriptions where organization_id = $1) as subscriptions`,
    [ids.orgB],
  );

  for (const [key, value] of Object.entries(orgAfter.rows[0])) {
    expectEqual(`plus rien sous l organisation : ${key}`, Number(value), 0);
  }

  // UNE SUPPRESSION DEMANDEE EMPORTE LES COMPTES (ADR-039) : il ne reste
  // aucune saisie a leur attribuer, et le magasin d'applications exige
  // que le compte disparaisse avec le reste.
  const account = await client.query(
    'select count(*) as n from auth.users where id = $1',
    [ids.bManager],
  );
  expectEqual(
    'le compte du responsable est supprime avec elle',
    Number(account.rows[0].n),
    0,
  );

  // ===================================================================
  group('Aucun appel anonyme n atteint ces fonctions');
  // ===================================================================

  // CONSTAT D'AUDIT H-1. Ces quatre fonctions accordaient EXECUTE a
  // `anon`, le role des requetes NON AUTHENTIFIEES, celui que porte la
  // cle publiable embarquee dans le client. Leurs gardes internes les
  // refusaient deja ; le droit lui-meme manquait d'etre retire.
  //
  // DEUX COUCHES, ET ON VERIFIE LES DEUX. Le `revoke` refuse a la porte
  // (42501, « permission denied for function »), le garde interne refuse
  // a l'interieur. Ce groupe constate le refus ; le controle generique
  // plus bas constate que le droit lui-meme a disparu.
  const anonymes = [
    ['delete_farm', 'select public.delete_farm($1, $2)', [ids.farmA1, 'x']],
    [
      'delete_organization',
      'select public.delete_organization($1, $2)',
      [ids.orgA, 'x'],
    ],
    ['remove_member', 'select public.remove_member($1)', [ids.aOperator2]],
    ['purge_closed_invitations', 'select public.purge_closed_invitations()', []],
  ];

  for (const [nom, sql, params] of anonymes) {
    const tente = await asAnon(client, () => callOrCode(client, sql, params));

    // LE MESSAGE DISTINGUE LES DEUX COUCHES, et c'est pour cela qu'on le
    // regarde. Le garde interne rend lui aussi 42501 : sur le seul code,
    // ce test passerait meme sans le `revoke`, et ne prouverait rien.
    // « permission denied for function » ne vient que de PostgreSQL, au
    // moment ou il refuse le droit d'appeler.
    check(
      `un appel anonyme a ${nom} est refuse au niveau du droit`,
      !tente.ok &&
        tente.code === DENIED &&
        (tente.message ?? '').includes(`permission denied for function ${nom}`),
      tente.ok ? 'ACCEPTE' : `${tente.code} ${tente.message ?? ''}`,
    );
  }

  // ===================================================================
  group('Aucune fonction privilegiee ne s ouvre a anon');
  // ===================================================================

  // CONTROLE GENERIQUE, volontairement borne a la classe DANGEREUSE : les
  // fonctions `security definer` du schema `public`. Elles s executent
  // avec les droits de leur proprietaire et contournent donc RLS ; leur
  // accorder EXECUTE a anon revient a exposer une operation privilegiee
  // sans authentification.
  //
  // LES FONCTIONS `security invoker` SONT HORS PERIMETRE, et ce n'est pas
  // une tolerance : RLS s applique a elles normalement. Les six agregats
  // de periode (`production_by_period` et ses voisines) accordent EXECUTE
  // a anon et ne rendent rien, les politiques filtrent. Les inclure ici
  // ferait un test qui echoue sans qu aucune donnee ne soit en jeu.
  const ouvertes = await client.query(`
    select p.oid::regprocedure::text as signature
      from pg_proc p
      join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'public'
       and p.prosecdef
       and exists (
         select 1
           from aclexplode(p.proacl) ae
           join pg_roles r on r.oid = ae.grantee
          where ae.privilege_type = 'EXECUTE'
            and r.rolname = 'anon'
       )
     order by 1`);

  expectEqual(
    'aucune fonction security definer n accorde EXECUTE a anon',
    ouvertes.rowCount,
    0,
  );

  if (ouvertes.rowCount > 0) {
    check(
      'fonctions concernees',
      false,
      ouvertes.rows.map((r) => r.signature).join(', '),
    );
  }
}
