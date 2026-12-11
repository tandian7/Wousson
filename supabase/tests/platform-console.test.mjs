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
  group('Pilotage de la plateforme');
  // ===================================================================

  const pilotage = () =>
    asUser(client, ids.platform, async () => {
      const r = await client.query('select public.platform_dashboard() as v');
      return r.rows[0].v;
    });

  const avant = await pilotage();

  check(
    'il compte les organisations',
    avant.customers.total >= 2,
    `${avant.customers.total} organisation(s)`,
  );
  check(
    'il compte les abonnements ouverts',
    avant.subscriptions.active >= 2,
    JSON.stringify(avant.subscriptions),
  );
  expectEqual(
    'chaque organisation a un etat, et un seul',
    avant.subscriptions.trialing +
      avant.subscriptions.active +
      avant.subscriptions.past_due +
      avant.subscriptions.locked +
      avant.subscriptions.none +
      avant.subscriptions.exempt,
    avant.customers.total,
  );
  expectEqual('douze mois, vides compris', avant.months.length, 12);
  check(
    'les inscriptions des douze mois ne depassent pas le total',
    avant.months.reduce((n, m) => n + m.signups, 0) <= avant.customers.total,
  );
  check(
    'une organisation qui saisit est comptee active',
    avant.customers.activated >= 1 && avant.customers.active_30d >= 1,
    JSON.stringify(avant.customers),
  );

  // LA FRONTIERE DE L'ADR-026 : des comptages, jamais une valeur de ferme.
  const cles = JSON.stringify(avant);
  for (const forbidden of [
    'egg',
    'quantity',
    'price',
    'customer_name',
    'headcount',
  ]) {
    check(
      `le pilotage ne rend rien de « ${forbidden} »`,
      !cles.includes(forbidden),
    );
  }

  // Un reglement d'abonnement encaisse se lit dans les ventes de Wousson.
  const eur = (v) =>
    v.revenue.find((r) => r.currency === 'EUR') ?? {
      total: 0,
      this_month: 0,
      payments: 0,
      mrr: 0,
    };

  await client.query('savepoint encaisse');
  await client.query(
    `insert into public.subscription_payments
       (organization_id, plan_id, provider, reference, status, amount,
        currency, billing_interval, expires_at, settled_at)
     select $1, $2,
            (select code from public.payment_providers order by code limit 1),
            'WSN-ZZZZZ2', 'succeeded', 22, 'EUR', 'month',
            now() + interval '1 day', now()`,
    [ids.orgA, ids.planFree],
  );
  const apres = await pilotage();

  expectEqual(
    'le reglement entre dans le mois en cours',
    Number(eur(apres).this_month) - Number(eur(avant).this_month),
    22,
  );
  expectEqual(
    'et dans le total',
    Number(eur(apres).total) - Number(eur(avant).total),
    22,
  );
  expectEqual(
    'un abonnement ouvert et regle compte dans le revenu recurrent',
    Number(eur(apres).mrr) - Number(eur(avant).mrr),
    22,
  );
  expectEqual(
    'il figure en tete des derniers reglements',
    Number(apres.recent_payments[0]?.amount),
    22,
  );
  expectEqual(
    'le mois en cours le porte',
    Number(apres.months.at(-1).revenue.EUR ?? 0) -
      Number(avant.months.at(-1).revenue.EUR ?? 0),
    22,
  );
  check(
    'le client qui a regle est compte payant',
    apres.customers.paying >= 1 &&
      apres.customers.paying - avant.customers.paying <= 1,
    `${avant.customers.paying} puis ${apres.customers.paying}`,
  );
  await client.query('rollback to savepoint encaisse');
  await client.query('release savepoint encaisse');

  // Un essai echu reste `trialing` dans la table : le pilotage le dit ferme.
  await client.query('savepoint echu');
  await client.query(
    `update public.subscriptions
        set status = 'trialing',
            current_period_start = now() - interval '20 days',
            current_period_end = now() - interval '6 days'
      where organization_id = $1`,
    [ids.orgB],
  );
  const echu = await pilotage();
  expectEqual(
    'un essai echu quitte les ouverts pour les fermes',
    [
      echu.subscriptions.locked - avant.subscriptions.locked,
      echu.subscriptions.active - avant.subscriptions.active,
      echu.subscriptions.trialing - avant.subscriptions.trialing,
    ].join(','),
    '1,-1,0',
  );
  await client.query('rollback to savepoint echu');
  await client.query('release savepoint echu');

  for (const [libelle, userId] of [
    ['un responsable', ids.aManager],
    ['un gestionnaire', ids.aOperator],
  ]) {
    expectEqual(
      `${libelle} n y accede pas`,
      await asUser(client, userId, () =>
        expectDenied(client, 'select public.platform_dashboard()'),
      ),
      DENIED,
    );
  }
  expectEqual(
    'un visiteur anonyme non plus',
    await asAnon(client, () =>
      expectDenied(client, 'select public.platform_dashboard()'),
    ),
    DENIED,
  );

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
        `select count(*)::int as n from public.${table}`,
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
