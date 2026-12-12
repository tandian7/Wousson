// has_active_access : la seule source de vérité de l’accès (ADR-054).
//
// Chaque cas pose l’abonnement de l’organisation A dans un savepoint
// annulé : les fixtures que les suites suivantes lisent ne bougent pas.

import { asAnon, asUser, check, expectEqual, group } from './harness.mjs';
import { ids } from './fixtures.mjs';

const DENIED = '42501';

async function essai(client, sql, params = []) {
  await client.query('savepoint paddle_acces');
  try {
    const result = await client.query(sql, params);
    await client.query('release savepoint paddle_acces');
    return { ok: true, rows: result.rows };
  } catch (error) {
    await client.query('rollback to savepoint paddle_acces');
    await client.query('release savepoint paddle_acces');
    return { ok: false, code: error.code, message: error.message, rows: [] };
  }
}

async function puisAnnuler(client, fn) {
  await client.query('savepoint paddle_parenthese');
  try {
    return await fn();
  } finally {
    await client.query('rollback to savepoint paddle_parenthese');
    await client.query('release savepoint paddle_parenthese');
  }
}

/** Remplace l’abonnement de l’organisation A ; `jours` est relatif à maintenant. */
async function poser(client, statut, jours, { pilote = false } = {}) {
  await client.query('delete from public.subscriptions where organization_id = $1', [ids.orgA]);
  await client.query(
    `insert into public.subscriptions
       (organization_id, plan_id, status, current_period_start,
        current_period_end, cancelled_at, provider, provider_subscription_id)
     select $1, p.id, $2::public.subscription_status,
            now() - interval '1 month',
            now() + ($3 || ' days')::interval,
            case when $2 = 'cancelled' then now() end,
            $4, $5
       from public.plans p where p.code = 'standard'`,
    [
      ids.orgA, statut, String(jours),
      pilote ? 'paddle' : 'manual',
      pilote ? 'sub_test_paddle' : null,
    ],
  );
}

const acces = async (client, userId) =>
  (
    await asUser(client, userId, () =>
      essai(client, 'select public.has_active_access($1) as v', [ids.orgA]),
    )
  ).rows[0]?.v;

const verrou = async (client) =>
  (await client.query('select app.organization_write_locked($1) as v', [ids.orgA])).rows[0].v;

const saisir = (client) =>
  essai(
    client,
    `insert into public.egg_collections
       (organization_id, farm_id, collection_date, trays, units, operation_id)
     values ($1, $2, date '2026-03-05', 10, 0, gen_random_uuid())`,
    [ids.orgA, ids.farmA1],
  );

export async function run(client) {
  // ===================================================================
  group('Paddle : le fournisseur');
  // ===================================================================

  const paddle = await client.query(
    `select kind, currencies::text[] as devises, is_active, is_client_selectable
       from public.payment_providers where code = 'paddle'`,
  );
  expectEqual('la ligne paddle existe', paddle.rowCount, 1);
  expectEqual('paiement par carte', paddle.rows[0]?.kind, 'card');
  expectEqual('en euros', JSON.stringify(paddle.rows[0]?.devises), '["EUR"]');
  check('active', paddle.rows[0]?.is_active === true);
  check(
    'proposée au client, seul moyen de paiement',
    paddle.rows[0]?.is_client_selectable === true,
  );

  // Le seul tarif proposable, au prix que Paddle porte aussi : l'adaptateur
  // refuse d'ouvrir un paiement si la base et Paddle diffèrent (ADR-058).
  const prix = await client.query(
    `select pp.billing_interval::text as intervalle, pp.amount::numeric as montant
       from public.plan_prices pp join public.plans p on p.id = pp.plan_id
      where p.code = 'standard' and pp.currency = 'EUR' and pp.is_active
      order by 1`,
  );
  expectEqual(
    'standard en euros : mensuel 22 seulement',
    prix.rows.map((r) => `${r.intervalle}=${Number(r.montant)}`).join(','),
    'month=22',
  );

  // ===================================================================
  group('has_active_access : chaque état d’abonnement');
  // ===================================================================

  // [libellé, statut, jours (+ avant, - après la fin de période), piloté, accès attendu]
  const cas = [
    ['active dans sa période', 'active', 10, false, true],
    ['active dans sa période, pilotée par Paddle', 'active', 10, true, true],
    ['trialing dans sa période', 'trialing', 5, false, true],
    ['trialing échu', 'trialing', -1, false, false],
    ['trialing échu, piloté par Paddle (aucune grâce)', 'trialing', -3, true, false],
    ['past_due à J+3 sans provider_subscription_id', 'past_due', -3, false, true],
    ['past_due à J+3 avec provider_subscription_id', 'past_due', -3, true, true],
    ['past_due à J+8 sans provider_subscription_id', 'past_due', -8, false, false],
    ['past_due à J+8 avec provider_subscription_id', 'past_due', -8, true, false],
    ['cancelled', 'cancelled', 10, true, false],
    ['expired', 'expired', 10, true, false],
    ['expired échu', 'expired', -1, false, false],
  ];

  for (const [libelle, statut, jours, pilote, attendu] of cas) {
    await puisAnnuler(client, async () => {
      await poser(client, statut, jours, { pilote });
      expectEqual(`${libelle} : has_active_access`, await acces(client, ids.aManager), attendu);
      expectEqual(`${libelle} : cohérent avec le verrou`, await verrou(client), !attendu);
    });
  }

  await puisAnnuler(client, async () => {
    await client.query('delete from public.subscriptions where organization_id = $1', [ids.orgA]);
    expectEqual('sans ligne d’abonnement : accès', await acces(client, ids.aManager), true);
    expectEqual('sans ligne : pas de verrou', await verrou(client), false);
  });

  await puisAnnuler(client, async () => {
    await poser(client, 'active', 10, { pilote: true });
    await client.query(
      'update public.subscriptions set cancel_at_period_end = true where organization_id = $1',
      [ids.orgA],
    );
    expectEqual(
      'résiliation programmée : accès jusqu’à la fin de période',
      await acces(client, ids.aManager),
      true,
    );
  });

  // ===================================================================
  group('has_active_access : qui peut demander');
  // ===================================================================

  await puisAnnuler(client, async () => {
    await poser(client, 'expired', -1);
    expectEqual(
      'un membre d’une autre organisation n’obtient rien (faux)',
      await acces(client, ids.bManager),
      false,
    );
  });

  await puisAnnuler(client, async () => {
    await poser(client, 'active', 10);
    expectEqual(
      'même réponse pour une organisation saine : rien ne se devine',
      await acces(client, ids.bManager),
      false,
    );

    const inconnue = await asUser(client, ids.bManager, () =>
      essai(client, 'select public.has_active_access($1) as v', [
        '00000000-0000-4000-8000-000000000999',
      ]),
    );
    expectEqual('et pour une organisation inexistante', inconnue.rows[0]?.v, false);

    expectEqual('un gestionnaire membre obtient l’état', await acces(client, ids.aOperator), true);
    expectEqual('l’équipe Wousson n’est pas membre : faux (ADR-004)', await acces(client, ids.platform), false);
  });

  await puisAnnuler(client, async () => {
    await poser(client, 'active', 10);
    const refus = await asAnon(client, () =>
      essai(client, 'select public.has_active_access($1) as v', [ids.orgA]),
    );
    check('anon est refusé', !refus.ok && refus.code === DENIED, refus.code ?? 'accepté');
  });

  await puisAnnuler(client, async () => {
    const service = async (statut, jours) => {
      await poser(client, statut, jours);
      await client.query('savepoint paddle_service');
      try {
        await client.query(
          `select set_config('request.jwt.claims',
                             json_build_object('role', 'service_role')::text, true)`,
        );
        await client.query('set local role service_role');
        const r = await essai(client, 'select public.has_active_access($1) as v', [ids.orgA]);
        return r.ok ? r.rows[0].v : `${r.code}`;
      } finally {
        await client.query('reset role');
        await client.query(`select set_config('request.jwt.claims', null, true)`);
        await client.query('release savepoint paddle_service');
      }
    };
    expectEqual('service_role lit l’état réel : accès', await service('active', 10), true);
    expectEqual('service_role lit l’état réel : lecture seule', await service('expired', -1), false);
  });

  // ===================================================================
  group('Lecture seule : saisie refusée, lecture ouverte');
  // ===================================================================

  await puisAnnuler(client, async () => {
    await poser(client, 'past_due', -8, { pilote: true });

    const refus = await asUser(client, ids.aOperator2, () => saisir(client));
    check('une collecte est refusée', !refus.ok && refus.code === DENIED, refus.code ?? 'acceptée');
    check(
      'le message parle de l’abonnement',
      !refus.ok && (refus.message ?? '').includes('abonnement'),
      refus.message ?? '',
    );

    await asUser(client, ids.aOperator2, async () => {
      const collectes = await client.query(
        'select count(*)::int as n from public.egg_collections where organization_id = $1',
        [ids.orgA],
      );
      check('les collectes restent lisibles', collectes.rows[0].n > 0, `${collectes.rows[0].n}`);

      const production = await essai(
        client,
        `select count(*)::int as n
           from public.production_by_period($1, 'day', current_date - 400, current_date)`,
        [ids.farmA1],
      );
      check('la production reste lisible', production.ok, production.message ?? '');
    });
  });

  await puisAnnuler(client, async () => {
    await poser(client, 'past_due', -3);
    const grace = await asUser(client, ids.aOperator2, () => saisir(client));
    check('en grâce (J+3), la collecte passe', grace.ok, `${grace.code} ${grace.message ?? ''}`);
  });
}
