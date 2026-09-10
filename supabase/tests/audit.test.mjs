// Tracabilite des interventions d'administration.
//
// `audit_log` existait depuis la fondation, index dedie compris, mais rien
// n'y ecrivait. L'ADR-004 fonde pourtant le pouvoir de l'equipe plateforme
// sur cette contrepartie :
//
//   « support signifie intervention dans le cadre des fonctions
//     d'administration et de support prevues, jamais un acces illimite non
//     audite. »
//
// Ces tests verifient que la contrepartie existe REELLEMENT : qu'un
// depannage laisse une trace, que cette trace designe son auteur, et
// qu'aucun utilisateur ne peut l'effacer.

import { asAnon, asUser, check, expectEqual, group } from './harness.mjs';
import { ids } from './fixtures.mjs';

const DENIED = '42501';

/** Derniere ligne de journal ecrite pour ce type d'entite. */
async function lastEntry(client, entityType) {
  const result = await client.query(
    `select actor_user_id, actor_role::text as actor_role,
            is_platform_actor, organization_id,
            action::text as action, entity_id, before_data, after_data
     from public.audit_log
     where entity_type = $1
     order by occurred_at desc, id desc
     limit 1`,
    [entityType],
  );
  return result.rows[0];
}

/** Execute une ecriture et renvoie son issue, puis annule toujours. */
async function attempt(client, sql, params = []) {
  await client.query('savepoint audit_try');
  try {
    const result = await client.query(sql, params);
    await client.query('rollback to savepoint audit_try');
    await client.query('release savepoint audit_try');
    return { ok: true, rowCount: result.rowCount };
  } catch (error) {
    await client.query('rollback to savepoint audit_try');
    await client.query('release savepoint audit_try');
    return { ok: false, rowCount: 0, code: error.code };
  }
}

export async function run(client) {
  // ===================================================================
  group('Depannage : une intervention plateforme laisse une trace');
  // ===================================================================

  await client.query('savepoint audit_platform');

  await asUser(client, ids.platform, async () => {
    await client.query(
      `update public.farms set location = 'depannage' where id = $1`,
      [ids.farmA1],
    );
  });

  const farmEntry = await lastEntry(client, 'farms');

  check('une ligne de journal existe', farmEntry !== undefined);
  if (farmEntry) {
    expectEqual("elle designe l'auteur", farmEntry.actor_user_id, ids.platform);
    expectEqual(
      'elle le marque comme membre de la plateforme',
      farmEntry.is_platform_actor,
      true,
    );
    expectEqual(
      "elle rattache l'intervention a l'organisation cliente",
      farmEntry.organization_id,
      ids.orgA,
    );
    expectEqual("elle nomme l'operation", farmEntry.action, 'update');
    check(
      'elle conserve la valeur avant et la valeur apres',
      farmEntry.before_data?.location !== farmEntry.after_data?.location,
      `avant=${farmEntry.before_data?.location} ` +
        `apres=${farmEntry.after_data?.location}`,
    );
  }

  await client.query('rollback to savepoint audit_platform');
  await client.query('release savepoint audit_platform');

  // ===================================================================
  group('Les interventions plateforme sont isolables en une requete');
  // ===================================================================

  // Exigence operationnelle : repondre a « qu'a fait le support chez ce
  // client ? » sans relire tout le journal.
  await client.query('savepoint audit_isolate');

  await asUser(client, ids.platform, async () => {
    await client.query(
      'update public.organizations set timezone = timezone where id = $1',
      [ids.orgA],
    );
  });
  await asUser(client, ids.aManager, async () => {
    await client.query(
      `update public.farms set location = 'routine' where id = $1`,
      [ids.farmA1],
    );
  });

  const counts = await client.query(
    `select
       count(*) filter (where is_platform_actor)     as platform,
       count(*) filter (where not is_platform_actor) as client
     from public.audit_log
     where organization_id = $1`,
    [ids.orgA],
  );

  check(
    'le support et le client sont distingues dans le meme journal',
    Number(counts.rows[0].platform) >= 1 && Number(counts.rows[0].client) >= 1,
    `plateforme=${counts.rows[0].platform} client=${counts.rows[0].client}`,
  );

  await client.query('rollback to savepoint audit_isolate');
  await client.query('release savepoint audit_isolate');

  // ===================================================================
  group('Un acte du client porte son role, pas celui de la plateforme');
  // ===================================================================

  await client.query('savepoint audit_client');

  await asUser(client, ids.aManager, async () => {
    await client.query(
      `update public.organization_members set status = 'suspended'
       where user_id = $1`,
      [ids.aOperator2],
    );
  });

  const suspension = await lastEntry(client, 'organization_members');

  check('une suspension est journalisee', suspension !== undefined);
  if (suspension) {
    expectEqual(
      "l'auteur est le responsable",
      suspension.actor_user_id,
      ids.aManager,
    );
    expectEqual('son role est enregistre', suspension.actor_role, 'farm_manager');
    expectEqual(
      "il n'est pas marque comme plateforme",
      suspension.is_platform_actor,
      false,
    );
    expectEqual(
      'un changement de statut se distingue d une mise a jour ordinaire',
      suspension.action,
      'status_change',
    );
  }

  await client.query('rollback to savepoint audit_client');
  await client.query('release savepoint audit_client');

  // ===================================================================
  group('Un changement de role est nomme comme tel');
  // ===================================================================

  await client.query('savepoint audit_role');

  await asUser(client, ids.aManager, async () => {
    await client.query(
      `update public.organization_members set role = 'farm_manager'
       where user_id = $1`,
      [ids.aOperator],
    );
  });

  const promotion = await lastEntry(client, 'organization_members');

  expectEqual(
    'une promotion est un changement de permission',
    promotion?.action,
    'permission_change',
  );
  expectEqual(
    'le role precedent est conserve',
    promotion?.before_data?.role,
    'farm_operator',
  );

  await client.query('rollback to savepoint audit_role');
  await client.query('release savepoint audit_role');

  // ===================================================================
  group('Le journal ne conserve aucune empreinte de jeton');
  // ===================================================================

  await client.query('savepoint audit_token');

  await asUser(client, ids.aManager, async () => {
    await client.query(
      `select public.create_invitation('trace@test.invalid', 'farm_operator', $1)`,
      [ids.farmA1],
    );
  });

  const invitation = await lastEntry(client, 'invitations');

  check("l'invitation est journalisee", invitation !== undefined);
  check(
    "l'empreinte du jeton est retiree du journal",
    invitation?.after_data?.token_hash === undefined,
    'le journal est lisible par tout responsable : un secret n y a pas sa place',
  );
  expectEqual(
    "l'adresse invitee, elle, est conservee",
    invitation?.after_data?.email,
    'trace@test.invalid',
  );

  await client.query('rollback to savepoint audit_token');
  await client.query('release savepoint audit_token');

  // ===================================================================
  group('Un journal qu on peut reecrire ne prouve rien');
  // ===================================================================

  await asUser(client, ids.aManager, async () => {
    const inserted = await attempt(
      client,
      `insert into public.audit_log (organization_id, action, entity_type)
       values ($1, 'insert', 'faux')`,
      [ids.orgA],
    );
    expectEqual(
      'un responsable ne peut pas fabriquer une ligne',
      inserted.code,
      DENIED,
    );

    const updated = await attempt(
      client,
      `update public.audit_log set action = 'login' where organization_id = $1`,
      [ids.orgA],
    );
    check(
      'ni en modifier une',
      !updated.ok || updated.rowCount === 0,
      updated.ok ? `${updated.rowCount} ligne(s) modifiee(s)` : '',
    );

    const deleted = await attempt(
      client,
      'delete from public.audit_log where organization_id = $1',
      [ids.orgA],
    );
    check(
      'ni en effacer une',
      !deleted.ok || deleted.rowCount === 0,
      deleted.ok ? `${deleted.rowCount} ligne(s) supprimee(s)` : '',
    );
  });

  // Meme l'equipe plateforme, dont c'est le journal, ne peut pas le
  // reecrire. Un auditeur capable d'effacer sa propre trace n'est pas
  // audite.
  await asUser(client, ids.platform, async () => {
    const deleted = await attempt(client, 'delete from public.audit_log');
    check(
      "l'equipe plateforme non plus ne peut effacer sa trace",
      !deleted.ok || deleted.rowCount === 0,
      deleted.ok ? `${deleted.rowCount} ligne(s) supprimee(s)` : '',
    );
  });

  // ===================================================================
  group('Le journal reste cloisonne par organisation');
  // ===================================================================

  await client.query('savepoint audit_isolation');

  await asUser(client, ids.aManager, async () => {
    await client.query(
      `update public.farms set location = 'trace A' where id = $1`,
      [ids.farmA1],
    );
  });

  await asUser(client, ids.bManager, async () => {
    const visible = await client.query(
      `select count(*)::int as n from public.audit_log
       where organization_id = $1`,
      [ids.orgA],
    );
    expectEqual(
      'le responsable de B ne voit rien du journal de A',
      visible.rows[0].n,
      0,
    );
  });

  await asAnon(client, async () => {
    // Pas « zero ligne » mais « table inatteignable » : `anon` n'a aucun
    // droit dessus, le refus tombe avant meme que RLS soit consulte. Deux
    // barrieres valent mieux qu'une.
    const visible = await attempt(
      client,
      'select count(*) from public.audit_log',
    );
    expectEqual(
      "un visiteur n'atteint meme pas la table",
      visible.code,
      DENIED,
    );
  });

  await client.query('rollback to savepoint audit_isolation');
  await client.query('release savepoint audit_isolation');
}
