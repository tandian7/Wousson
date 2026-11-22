// Durcissement issu de l'audit de securite du 1er septembre 2026.
//
// Trois proprietes, chacune fermant un constat :
//
//   M-4    aucune table du schema ne se contente d'activer RLS
//   ATK-2  aucune fonction `app.*` n'est executable au-dela du necessaire
//   chaine une invitation ne rattache pas un compte plateforme
//
// L-1 est verifie dans `member-removal.test.mjs`, aupres du reste de
// `remove_member`.

import { asUser, check, expectEqual, group } from './harness.mjs';
import { ids } from './fixtures.mjs';

const DENIED = '42501';

async function tenter(client, sql, params = []) {
  await client.query('savepoint h');
  try {
    const r = await client.query(sql, params);
    await client.query('release savepoint h');
    return { ok: true, rows: r.rows };
  } catch (error) {
    await client.query('rollback to savepoint h');
    await client.query('release savepoint h');
    return { ok: false, code: error.code, message: error.message };
  }
}

export async function run(client) {
  // ===================================================================
  group('M-4 : toutes les tables forcent RLS');
  // ===================================================================

  const sansForce = await client.query(`
    select c.relname
      from pg_class c
      join pg_namespace n on n.oid = c.relnamespace
     where n.nspname = 'public'
       and c.relkind = 'r'
       and c.relrowsecurity
       and not c.relforcerowsecurity
     order by 1`);

  expectEqual(
    'aucune table n active RLS sans la forcer',
    sansForce.rowCount,
    0,
  );
  if (sansForce.rowCount > 0) {
    check('tables concernees', false,
      sansForce.rows.map((r) => r.relname).join(', '));
  }

  // FORCE NE DOIT RIEN CASSER. Les notifications se produisent et se
  // lisent comme avant : `refresh_notifications` filtre elle-meme sur
  // `auth.uid()` et n'a jamais compte sur l'absence de FORCE.
  await asUser(client, ids.aManager, async () => {
    const produites = await tenter(client, 'select public.refresh_notifications() n');
    check('les alertes se produisent encore', produites.ok, produites.code ?? '');

    const lues = await tenter(client, 'select count(*)::int n from public.notifications');
    check('et se lisent encore', lues.ok, lues.code ?? '');

    const reglage = await tenter(
      client,
      `select public.set_notification_preference('inventory_low','in_app',true)`,
    );
    check('les reglages s enregistrent encore', reglage.ok, reglage.code ?? '');
  });

  // ===================================================================
  group('ATK-2 : moindre privilege sur le schema app');
  // ===================================================================

  // Treize fonctions seulement s'evaluent avec les droits de l'appelant :
  // celles citees dans une policy, dont `has_duty` depuis l'ADR-027 et les
  // quatre des justificatifs depuis l'ADR-048, plus
  // `period_series`, `item_unit_cost` et `feed_outflow_value` (ADR-045)
  // qu'appellent les agregats `security invoker`. Elles lisent a travers RLS.
  const ouvertes = await client.query(`
    select p.proname
      from pg_proc p
      join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'app'
       and exists (
         select 1 from aclexplode(p.proacl) ae
         join pg_roles r on r.oid = ae.grantee
         where ae.privilege_type = 'EXECUTE'
           and r.rolname in ('authenticated', 'anon')
       )
     order by 1`);

  const attendues = [
    'attachment_path_in_use',
    'can_read_attachment_entry',
    'can_write_expense_attachment',
    'feed_outflow_value',
    'has_duty',
    'has_farm_access',
    'has_org_role',
    'is_org_member',
    'is_platform_admin',
    'item_unit_cost',
    'period_series',
    'shares_organization_with',
    'uuid_or_null',
  ];

  expectEqual(
    'treize fonctions app restent executables, pas une de plus',
    ouvertes.rows.map((r) => r.proname).join(','),
    attendues.join(','),
  );

  // AUCUNE ACL PAR DEFAUT NE SUBSISTE. `proacl` nul signifie EXECUTE TO
  // PUBLIC, l'inverse de ce que l'absence de `grant` laisse croire, et
  // c'est ce malentendu qui a produit le constat.
  const implicites = await client.query(`
    select count(*)::int n from pg_proc p
    join pg_namespace nsp on nsp.oid = p.pronamespace
    where nsp.nspname = 'app' and p.proacl is null`);
  expectEqual('aucune fonction app sans ACL explicite', implicites.rows[0].n, 0);

  // Les deux fonctions relevees par l'audit ne repondent plus.
  await asUser(client, ids.aOperator2, async () => {
    for (const [libelle, sql, p] of [
      ['la preference d un autre utilisateur',
       `select app.notification_enabled($1,$2,'inventory_low','in_app','farm_manager')`,
       [ids.aManager, ids.orgA]],
      ["l abonnement d une autre organisation",
       'select app.organization_has_active_subscription($1)', [ids.orgB]],
    ]) {
      const r = await tenter(client, sql, p);
      check(
        `${libelle} n est plus lisible`,
        !r.ok && r.code === DENIED,
        r.ok ? 'REPOND ENCORE' : r.code,
      );
    }
  });

  // ET RLS TIENT TOUJOURS. C'est la contrepartie a verifier : une
  // revocation trop large casse l'evaluation des policies, ce qu'une
  // premiere version de cette migration a fait.
  await asUser(client, ids.aManager, async () => {
    const lecture = await tenter(client,
      'select count(*)::int n from public.egg_collections');
    check('les policies s evaluent encore', lecture.ok, lecture.code ?? '');

    const agregat = await tenter(client,
      `select count(*)::int n from public.production_by_period($1,'day',current_date-7,current_date)`,
      [ids.farmA1]);
    check('les agregats de periode fonctionnent encore', agregat.ok, agregat.code ?? '');
  });

  // ===================================================================
  group("Une invitation ne rattache pas un compte plateforme");
  // ===================================================================

  // CHAINE REPRODUITE PAR L'AUDIT : un responsable invitait l'adresse
  // d'un administrateur plateforme ; celui-ci acceptait ; son contexte
  // passait a `organization_id=<attaquant>` et `role=farm_operator`.
  //
  // Deux gardes ferment la chaine, a deux endroits, et ce fichier les
  // verifie separement, une invitation emise avant la migration
  // pourrait encore trainer avec un jeton valide.

  const adminEmail = await client.query(
    `select u.email from app.platform_admins pa
     join auth.users u on u.id = pa.user_id limit 1`);
  const cible = adminEmail.rows[0]?.email;
  check('un administrateur plateforme existe dans les fixtures', !!cible, cible ?? '-');

  await asUser(client, ids.aManager, async () => {
    const creation = await tenter(
      client,
      `select public.create_invitation($1,'farm_operator',$2::uuid) v`,
      [cible, ids.farmA1],
    );
    check(
      'a la creation : inviter un compte plateforme est refuse',
      !creation.ok && creation.code === DENIED,
      creation.ok ? 'INVITATION CREEE' : creation.code,
    );

    // LE MESSAGE NE DIT PAS POURQUOI, et c'est voulu : « c'est un
    // administrateur plateforme » ferait un oracle, il suffirait
    // d'inviter une adresse pour savoir si elle en est un.
    check(
      'et le refus ne revele pas la nature du compte',
      !(creation.message ?? '').toLowerCase().includes('plateforme') &&
        !(creation.message ?? '').toLowerCase().includes('admin'),
      creation.message ?? '',
    );
  });

  // Second garde, independant du premier : meme en posant l'appartenance
  // directement, un compte plateforme ne devient pas membre.
  const direct = await tenter(
    client,
    `insert into public.organization_members (organization_id, user_id, role, status)
     values ($1, $2, 'farm_operator', 'active')`,
    [ids.orgA, ids.platform],
  );
  check(
    'a l acceptation : le rattachement direct est refuse aussi',
    !direct.ok && direct.code === DENIED,
    direct.ok ? 'RATTACHEMENT ACCEPTE' : direct.code,
  );

  // LE CAS ORDINAIRE N'EST PAS TOUCHE. Inviter quelqu'un qui n'est pas
  // de l'equipe plateforme continue de fonctionner : un garde qui casse
  // le geste courant serait remplace des la premiere plainte.
  await asUser(client, ids.aManager, async () => {
    const normale = await tenter(
      client,
      `select public.create_invitation('nouvelle.recrue@demo.invalid','farm_operator',$1::uuid) v`,
      [ids.farmA1],
    );
    check('une invitation ordinaire passe toujours', normale.ok, normale.code ?? '');
  });

  // ===================================================================
  group('La signature d un mouvement de stock ne se delegue pas');
  // ===================================================================

  // `created_by` est devenu une trace affichee : l'historique d'un article
  // nomme l'auteur de chaque saisie. Un defaut `auth.uid()` ne couvre que
  // la colonne absente, fournie, elle passait, et un membre signait au nom
  // d'un autre.
  await asUser(client, ids.aOperator2, async () => {
    const usurpation = await tenter(
      client,
      `insert into public.inventory_movements
         (organization_id, farm_id, item_id, movement_type, quantity,
          occurred_on, operation_id, created_by)
       values ($1, $2, $3, 'consumption', 1, current_date,
               gen_random_uuid(), $4)`,
      [ids.orgA, ids.farmA1, ids.itemA1, ids.aManager],
    );
    check(
      'signer un mouvement du nom d un autre est refuse',
      !usurpation.ok && usurpation.code === DENIED,
      usurpation.ok ? 'USURPATION ACCEPTEE' : usurpation.code,
    );

    // LE GESTE ORDINAIRE RESTE INTACT, et c'est la moitie qui compte :
    // l'application n'envoie pas la colonne, le defaut la remplit.
    const ordinaire = await tenter(
      client,
      `insert into public.inventory_movements
         (organization_id, farm_id, item_id, movement_type, quantity,
          occurred_on, operation_id)
       values ($1, $2, $3, 'consumption', 1, current_date,
               gen_random_uuid())
       returning created_by`,
      [ids.orgA, ids.farmA1, ids.itemA1],
    );
    check(
      'une sortie sans auteur declare passe toujours',
      ordinaire.ok,
      ordinaire.code ?? '',
    );
    expectEqual(
      'et la base y inscrit l auteur reel',
      ordinaire.ok ? ordinaire.rows[0].created_by : null,
      ids.aOperator2,
    );

    // Signer de son propre nom reste possible : le contrat porte sur la
    // valeur, pas sur la presence de la colonne.
    const explicite = await tenter(
      client,
      `insert into public.inventory_movements
         (organization_id, farm_id, item_id, movement_type, quantity,
          occurred_on, operation_id, created_by)
       values ($1, $2, $3, 'consumption', 1, current_date,
               gen_random_uuid(), $4)`,
      [ids.orgA, ids.farmA1, ids.itemA1, ids.aOperator2],
    );
    check(
      'signer de son propre nom reste accepte',
      explicite.ok,
      explicite.code ?? '',
    );
  });
}
