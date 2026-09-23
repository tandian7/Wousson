// L'inscription en libre-service (ADR-023).
//
// La partie GoTrue, creation du compte et confirmation de l'adresse, vit
// dans les Edge Functions et ne s'annule pas : elle n'est pas ici. Ce qui
// est ici est ce que PostgreSQL decide seul : qui peut creer son
// organisation, ce qu'elle recoit, et ce qu'un rejeu produit.

import { asAnon, asUser, check, expectEqual, group } from './harness.mjs';
import { ids } from './fixtures.mjs';

async function attempt(client, sql, params = []) {
  await client.query('savepoint inscription_try');
  try {
    const result = await client.query(sql, params);
    await client.query('release savepoint inscription_try');
    return { ok: true, rows: result.rows };
  } catch (error) {
    await client.query('rollback to savepoint inscription_try');
    await client.query('release savepoint inscription_try');
    return { ok: false, rows: [], code: error.code, message: error.message };
  }
}

const creer = (operation, duties = null) => [
  `select public.create_own_organization(
     'Ferme des Essais', 'Ferme de Kindia', $1, $2::public.member_duty[]) as r`,
  [operation, duties],
];

const OP = 'f0000000-0000-4000-8000-00000000c0de';

// UN COMPTE NEUF, CREE ICI. Celui des fixtures qui n'appartenait a rien a
// ete invite puis accepte par une suite precedente. Tout est annule a la
// fin : le compte, et l'organisation qu'il cree.
const NEUF = 'e0000000-0000-4000-8000-00000000ee09';

export async function run(client) {
  group('Inscription en libre-service (ADR-023)');
  await client.query('savepoint inscription');
  try {
    await client.query(
      `insert into auth.users
         (id, instance_id, aud, role, email, email_confirmed_at)
       values ($1, '00000000-0000-0000-0000-000000000000', 'authenticated',
               'authenticated', 'inscrit@test.invalid', now())`,
      [NEUF],
    );
    await parcours(client);
  } finally {
    await client.query('rollback to savepoint inscription');
    await client.query('release savepoint inscription');
  }
}

async function parcours(client) {

  await asAnon(client, async () => {
    const textes = await attempt(
      client,
      'select code, version from public.legal_documents',
    );
    check('un visiteur sans compte lit les versions des conditions', textes.ok && textes.rows.length >= 2);
  });

  await asUser(client, NEUF, async () => {
    const ctx = await client.query('select public.current_user_context() as c');
    expectEqual('un compte neuf a des conditions a accepter', ctx.rows[0].c.legal_pending, true);
    expectEqual('et peut creer son organisation', ctx.rows[0].c.can_create_organization, true);

    const avant = await attempt(client, ...creer(OP));
    expectEqual('sans conditions acceptees, pas d organisation', avant.code, '42501');

    const direct = await attempt(
      client,
      `insert into public.legal_acceptances (user_id, code, version)
       values ($1, 'terms', '2026-09-23')`,
      [NEUF],
    );
    expectEqual('une acceptation ne s ecrit pas a la main', direct.code, '42501');

    await client.query('select public.accept_legal_documents()');
    const apres = await client.query('select public.current_user_context() as c');
    expectEqual('les conditions acceptees, plus rien n est demande', apres.rows[0].c.legal_pending, false);

    // Les blocs choisis sont respectes ; annule aussitot.
    await client.query('savepoint blocs_choisis');
    const choisi = await attempt(client, ...creer('f0000000-0000-4000-8000-0000000000b1', ['collection']));
    const blocs = choisi.ok
      ? (await client.query(
          `select duties::text[] as d from public.organization_members
            where user_id = $1`,
          [NEUF],
        )).rows[0].d
      : [];
    expectEqual('les blocs choisis a l inscription sont poses', blocs.join(','), 'collection');
    await client.query('rollback to savepoint blocs_choisis');
    await client.query('release savepoint blocs_choisis');

    const cree = await attempt(client, ...creer(OP));
    check('un compte confirme cree son organisation', cree.ok, cree.message);
    const r = cree.rows[0]?.r ?? {};
    expectEqual('la creation le dit', r.created, true);

    const rejeu = await attempt(client, ...creer(OP));
    expectEqual('le rejeu rend la meme organisation', rejeu.rows[0]?.r.organization_id, r.organization_id);
    expectEqual('sans en creer une seconde', rejeu.rows[0]?.r.created, false);

    const seconde = await attempt(client, ...creer('f0000000-0000-4000-8000-0000000000b2'));
    expectEqual('un compte n a qu une organisation', seconde.code, '23505');

    const ctx2 = await client.query('select public.current_user_context() as c');
    expectEqual('il en est responsable', ctx2.rows[0].c.role, 'farm_manager');
    expectEqual('et n en creera pas d autre', ctx2.rows[0].c.can_create_organization, false);
    expectEqual(
      'avec les quatre blocs, l eleveur fait tout lui-meme',
      ctx2.rows[0].c.duties.join(','),
      'collection,inventory,sales,expenses',
    );
    check('il voit sa ferme', ctx2.rows[0].c.farm_ids.includes(r.farm_id));
  });

  // L'essai, vu de la base.
  const orgId = (
    await client.query(
      `select organization_id from public.organization_members where user_id = $1`,
      [NEUF],
    )
  ).rows[0].organization_id;

  const sub = (
    await client.query(
      `select status, extract(day from current_period_end - current_period_start)::int as jours,
              trial_ends_at = current_period_end as fin
         from public.subscriptions where organization_id = $1`,
      [orgId],
    )
  ).rows[0];
  expectEqual('l organisation demarre en essai', sub?.status, 'trialing');
  expectEqual('de quatorze jours', sub?.jours, 14);
  check('la fin d essai est la fin de periode', sub?.fin === true);

  const trace = await client.query(
    `select count(*)::int as n from public.subscription_events
      where organization_id = $1 and event_type = 'trial_started'`,
    [orgId],
  );
  expectEqual('le debut d essai est trace', trace.rows[0].n, 1);

  // L'essai echu : lecture seule, rien de perdu.
  await client.query(
    `update public.subscriptions
        set current_period_start = now() - interval '15 days',
            current_period_end = now() - interval '1 second'
      where organization_id = $1`,
    [orgId],
  );
  await asUser(client, NEUF, async () => {
    const farm = (await client.query('select id from public.farms where organization_id = $1', [orgId])).rows[0].id;
    const ecriture = await attempt(
      client,
      `insert into public.egg_collections
         (organization_id, farm_id, collection_date, trays, operation_id)
       values ($1, $2, current_date, 10, gen_random_uuid())`,
      [orgId, farm],
    );
    expectEqual('l essai echu refuse l ecriture', ecriture.code, '42501');
    const lecture = await attempt(client, 'select 1 from public.farms where organization_id = $1', [orgId]);
    check('et garde la lecture', lecture.ok && lecture.rows.length === 1);
  });

  // Ceux qui ne creent pas d'organisation.
  await asUser(client, ids.unconfirmed, async () => {
    await client.query('select public.accept_legal_documents()');
    const r = await attempt(client, ...creer('f0000000-0000-4000-8000-0000000000b3'));
    expectEqual('une adresse non confirmee ne cree rien', r.code, '42501');
  });

  await asUser(client, ids.aManager, async () => {
    await client.query('select public.accept_legal_documents()');
    const r = await attempt(client, ...creer('f0000000-0000-4000-8000-0000000000b4'));
    expectEqual('un membre actif n en cree pas une seconde', r.code, '23505');
  });

  await asUser(client, ids.platform, async () => {
    await client.query('select public.accept_legal_documents()');
    const r = await attempt(client, ...creer('f0000000-0000-4000-8000-0000000000b5'));
    expectEqual('l equipe Wousson ne cree pas d organisation cliente', r.code, '42501');
  });

  await asAnon(client, async () => {
    const r = await attempt(client, ...creer('f0000000-0000-4000-8000-0000000000b6'));
    check('un visiteur sans compte ne cree rien', !r.ok);
  });
}
