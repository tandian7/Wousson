// Console de l'equipe plateforme.
//
// Deux exigences opposees a tenir simultanement :
//
//   * l'administrateur DOIT pouvoir creer une organisation, sa ferme et
//     son responsable ; c'est son metier ;
//   * il ne doit toujours RIEN voir des donnees operationnelles.
//
// Ces tests verifient les deux, et surtout qu'aucun client ne peut se
// servir des memes fonctions.

import {
  asAnon,
  asUser,
  check,
  expectDenied,
  expectEqual,
  group,
} from './harness.mjs';
import { ids } from './fixtures.mjs';

const DENIED = '42501';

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
  group('Vue d ensemble de la plateforme');
  // ===================================================================

  await asUser(client, ids.platform, async () => {
    const result = await client.query(
      'select public.platform_organizations() as v',
    );
    const orgs = result.rows[0].v;

    check(
      'il voit les organisations existantes',
      Array.isArray(orgs) && orgs.length >= 2,
      `${orgs?.length} organisation(s)`,
    );

    const alpha = orgs.find((o) => o.id === ids.orgA);
    check("l'organisation Alpha figure dans la vue", alpha !== undefined);

    if (alpha) {
      expectEqual('avec ses deux fermes', alpha.farms.length, 2);
      check(
        'avec ses membres et leurs roles',
        alpha.members.some((m) => m.role === 'farm_manager'),
        JSON.stringify(alpha.members.map((m) => m.role)),
      );
      check(
        "l'adresse des membres est lisible pour l'administration",
        alpha.members.every((m) => typeof m.email === 'string'),
      );

      // La frontiere de l'ADR-004 : aucune donnee operationnelle.
      const serialized = JSON.stringify(alpha);
      for (const forbidden of ['collection', 'expense', 'egg', 'amount']) {
        check(
          `la vue ne contient rien de « ${forbidden} »`,
          !serialized.includes(forbidden),
        );
      }
    }
  });

  await asUser(client, ids.aManager, async () => {
    const denied = await callOrCode(
      client,
      'select public.platform_organizations() as v',
    );
    expectEqual(
      "un responsable client n'accede pas a la vue plateforme",
      denied.code,
      DENIED,
    );
  });

  await asAnon(client, async () => {
    const code = await expectDenied(
      client,
      'select public.platform_organizations()',
    );
    expectEqual('anon non plus', code, DENIED);
  });

  // ===================================================================
  group('Ouverture d un client');
  // ===================================================================

  await asUser(client, ids.platform, async () => {
    await client.query('savepoint provision');

    const created = await client.query(
      `select public.provision_organization(
         'Ferme Test Provision', 'nouveau.responsable@test.invalid',
         'Ferme principale'
       ) as v`,
    );
    const payload = created.rows[0].v;

    check(
      "l'organisation est creee",
      typeof payload.organization_id === 'string',
    );
    check('sa premiere ferme aussi', typeof payload.farm_id === 'string');
    check(
      'le responsable est invite dans la foulee',
      payload.invitation?.token?.length === 64,
    );
    expectEqual(
      "l'invitation vise bien la nouvelle organisation",
      payload.invitation.organization_id,
      payload.organization_id,
    );
    expectEqual(
      "et porte le role de responsable",
      payload.invitation.role,
      'farm_manager',
    );
    check(
      "l'identifiant lisible est derive du nom",
      payload.slug.startsWith('ferme-test-provision'),
      payload.slug,
    );

    // Une organisation sans responsable serait inexploitable : personne ne
    // pourrait y inviter qui que ce soit.
    const members = await client.query(
      `select count(*)::int as n from public.invitations
       where organization_id = $1 and status = 'pending'`,
      [payload.organization_id],
    );
    expectEqual(
      "aucune organisation n'est laissee sans responsable en attente",
      members.rows[0].n,
      1,
    );

    await client.query('rollback to savepoint provision');
    await client.query('release savepoint provision');
  });

  await asUser(client, ids.aManager, async () => {
    const denied = await callOrCode(
      client,
      `select public.provision_organization('Pirate', 'x@test.invalid') as v`,
    );
    expectEqual(
      "un responsable client ne peut pas creer d'organisation",
      denied.code,
      DENIED,
    );

    const direct = await expectDenied(
      client,
      `insert into public.organizations (name, slug)
       values ('Pirate', 'pirate-direct')`,
    );
    expectEqual(
      'ni par insertion directe',
      direct,
      DENIED,
    );
  });

  // ===================================================================
  group('Reinvitation du responsable d un client');
  // ===================================================================
  //
  // UN CLIENT SANS RESPONSABLE ACTIF EST UN CUL-DE-SAC : seul un
  // responsable invite, donc plus personne ne peut rien. La plateforme
  // n'appartenant a aucune organisation, elle doit pouvoir DESIGNER
  // celle qu'elle vise, sans quoi le seul geste possible etait
  // d'ouvrir un second client, doublon compris.

  await asUser(client, ids.platform, async () => {
    await client.query('savepoint reinvite');

    const first = await client.query(
      `select public.create_invitation(
         'responsable.repris@test.invalid', 'farm_manager'::public.org_role,
         null, interval '14 days', $1
       ) as v`,
      [ids.orgA],
    );
    expectEqual(
      "l'invitation vise l'organisation designee",
      first.rows[0].v.organization_id,
      ids.orgA,
    );
    expectEqual(
      'et porte le role de responsable',
      first.rows[0].v.role,
      'farm_manager',
    );

    // Reinviter la meme adresse : l'ancienne cesse de valoir, et une
    // seule invitation reste ouverte. Sans cela, deux liens vivants
    // meneraient a la meme place et le premier ne serait jamais ferme.
    const second = await client.query(
      `select public.create_invitation(
         'responsable.repris@test.invalid', 'farm_manager'::public.org_role,
         null, interval '14 days', $1
       ) as v`,
      [ids.orgA],
    );

    const etats = await client.query(
      `select status, count(*)::int as n from public.invitations
       where organization_id = $1 and email = 'responsable.repris@test.invalid'
       group by status order by status`,
      [ids.orgA],
    );
    const parStatut = Object.fromEntries(
      etats.rows.map((r) => [r.status, r.n]),
    );
    expectEqual('la reinvitation revoque la precedente', parStatut.revoked, 1);
    expectEqual('et n en laisse qu une seule ouverte', parStatut.pending, 1);
    check(
      'le nouveau jeton n est pas l ancien',
      second.rows[0].v.token !== first.rows[0].v.token,
    );

    await client.query('rollback to savepoint reinvite');
    await client.query('release savepoint reinvite');
  });

  await asUser(client, ids.aManager, async () => {
    await client.query('savepoint designation');

    // LE PARAMETRE N'EST PAS UNE FAILLE : il est ignore pour qui n'est
    // pas de la plateforme, au profit de sa propre organisation.
    const forcee = await client.query(
      `select public.create_invitation(
         'tentative@test.invalid', 'farm_operator'::public.org_role,
         $1, interval '7 days', $2
       ) as v`,
      [ids.farmA1, ids.orgB],
    );
    expectEqual(
      "un responsable ne peut pas inviter dans l'organisation d'un autre",
      forcee.rows[0].v.organization_id,
      ids.orgA,
    );

    await client.query('rollback to savepoint designation');
    await client.query('release savepoint designation');
  });

  await asUser(client, ids.aOperator2, async () => {
    const denied = await callOrCode(
      client,
      `select public.create_invitation(
         'gestionnaire.tente@test.invalid', 'farm_manager'::public.org_role,
         null, interval '14 days', $1
       ) as v`,
      [ids.orgA],
    );
    expectEqual(
      'un gestionnaire ne reinvite personne, meme en designant une organisation',
      denied.code,
      DENIED,
    );
  });

  // ===================================================================
  group('Creation de fermes par la plateforme');
  // ===================================================================

  await asUser(client, ids.platform, async () => {
    await client.query('savepoint farm');
    const inserted = await client.query(
      `insert into public.farms (organization_id, name)
       values ($1, 'Ferme ouverte par la plateforme') returning id`,
      [ids.orgA],
    );
    check(
      "l'administrateur cree une ferme dans une organisation cliente",
      inserted.rowCount === 1,
    );
    await client.query('rollback to savepoint farm');
    await client.query('release savepoint farm');
  });

  await asUser(client, ids.aOperator, async () => {
    const denied = await expectDenied(
      client,
      `insert into public.farms (organization_id, name)
       values ($1, 'Ferme non autorisee')`,
      [ids.orgA],
    );
    expectEqual(
      'un gestionnaire ne cree toujours pas de ferme',
      denied,
      DENIED,
    );
  });

  // ===================================================================
  group('La frontiere de l ADR-004 tient toujours');
  // ===================================================================

  await asUser(client, ids.platform, async () => {
    for (const table of [
      'egg_collections',
      'livestock_events',
      'expenses',
      'sales',
      'payments',
      'inventory_movements',
      'inventory_items',
    ]) {
      const rows = await client.query(
        `select count(*)::int as n from public.${table} where organization_id <> '${ids.demoOrg}'`,
      );
      expectEqual(
        `creer des organisations ne lui ouvre pas ${table}`,
        rows.rows[0].n,
        0,
      );
    }
  });

  // ===================================================================
  group('Invitation dans une organisation designee');
  // ===================================================================

  await asUser(client, ids.platform, async () => {
    await client.query('savepoint invite');
    const created = await client.query(
      `select public.create_invitation(
         'responsable.designe@test.invalid', 'farm_manager', null,
         interval '7 days', $1
       ) as v`,
      [ids.orgB],
    );
    expectEqual(
      "l'administrateur invite dans l'organisation qu'il designe",
      created.rows[0].v.organization_id,
      ids.orgB,
    );
    await client.query('rollback to savepoint invite');
    await client.query('release savepoint invite');
  });

  // Le parametre d'organisation ne doit rien changer pour un client.
  await asUser(client, ids.aManager, async () => {
    await client.query('savepoint scoped');
    const created = await client.query(
      `select public.create_invitation(
         'tentative@test.invalid', 'farm_operator', $2,
         interval '7 days', $1
       ) as v`,
      [ids.orgB, ids.farmA1],
    );
    expectEqual(
      "designer une autre organisation est ignore pour un client",
      created.rows[0].v.organization_id,
      ids.orgA,
    );
    await client.query('rollback to savepoint scoped');
    await client.query('release savepoint scoped');
  });
}
