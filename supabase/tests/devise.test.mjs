// La devise de l'organisation (ADR-033).
//
// Le responsable la choisit tant que rien n'est chiffre ; ensuite elle ne
// bouge plus, et aucun montant nouveau n'entre dans une autre devise.
// Tout se passe dans un point de sauvegarde annule a la fin : les suites
// suivantes retrouvent les deux organisations en GNF.

import { asUser, check, expectEqual, group } from './harness.mjs';
import { ids } from './fixtures.mjs';

const DENIED = '42501';
const RULE = '23514';

const INSTANCE = '00000000-0000-0000-0000-000000000000';
const orgC = 'f0000000-0000-4000-8000-000000000001';
const cManager = 'f0000000-0000-4000-8000-00000000cc01';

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

async function currencyOf(client, orgId) {
  const { rows } = await client.query(
    'select default_currency::text as c from public.organizations where id = $1',
    [orgId],
  );
  return rows[0]?.c;
}

async function expenseIn(client, orgId, farmId, currency) {
  return attempt(
    client,
    `insert into public.expenses
       (organization_id, farm_id, category, amount, currency, incurred_on,
        operation_id)
     values ($1, $2, 'feed', 1250.50, $3, current_date,
             gen_random_uuid())`,
    [orgId, farmId, currency],
  );
}

export async function run(client) {
  await client.query('savepoint devise');
  try {
    await runInside(client);
  } finally {
    await client.query('rollback to savepoint devise');
    await client.query('release savepoint devise');
  }
}

async function runInside(client) {
  // ===================================================================
  group('Devise : une organisation neuve la choisit');
  // ===================================================================

  await client.query(
    `insert into public.organizations (id, name, slug)
     values ($1, 'Ferme sans montant', 'test-devise')`,
    [orgC],
  );
  await client.query(
    `insert into auth.users
       (id, instance_id, aud, role, email, email_confirmed_at)
     values ($1, $2, 'authenticated', 'authenticated',
             'devise@test.invalid', now())`,
    [cManager, INSTANCE],
  );
  await client.query(
    `insert into public.organization_members
       (organization_id, user_id, role, status, duties)
     values ($1, $2, 'farm_manager', 'active', array[]::public.member_duty[])`,
    [orgC, cManager],
  );

  const libre = await asUser(client, cManager, () =>
    attempt(client, 'select public.organization_currency_locked() as v'),
  );
  expectEqual('sans montant, la devise est libre', libre.value?.v, false);

  for (const code of ['XOF', 'XAF', 'USD', 'EUR']) {
    const choix = await asUser(client, cManager, () =>
      attempt(client, 'select public.set_organization_currency($1) as v', [
        code,
      ]),
    );
    check(`le responsable choisit ${code}`, choix.ok, choix.code ?? '');
    expectEqual(`la devise est ${code}`, await currencyOf(client, orgC), code);
  }

  const inconnue = await asUser(client, cManager, () =>
    attempt(client, 'select public.set_organization_currency($1)', ['JPY']),
  );
  check(
    'une devise non proposée est refusée par la colonne',
    !inconnue.ok && inconnue.code === RULE,
    inconnue.code ?? 'acceptee',
  );
  expectEqual('la devise refusée ne s’installe pas', await currencyOf(client, orgC), 'EUR');

  expectEqual(
    'l organisation voisine garde la sienne',
    await currencyOf(client, ids.orgB),
    'GNF',
  );

  // ===================================================================
  group('Devise : verrouillée au premier montant');
  // ===================================================================

  const verrou = await asUser(client, ids.aManager, () =>
    attempt(client, 'select public.organization_currency_locked() as v'),
  );
  expectEqual('une organisation chiffrée est verrouillée', verrou.value?.v, true);

  const change = await asUser(client, ids.aManager, () =>
    attempt(client, 'select public.set_organization_currency($1)', ['XOF']),
  );
  check(
    'le responsable ne change plus une devise déjà chiffrée',
    !change.ok && change.code === RULE,
    change.code ?? 'accepte',
  );
  check(
    'le refus dit pourquoi',
    change.message === 'la devise ne se change plus : des montants sont déjà enregistrés en GNF',
    change.message ?? '',
  );
  expectEqual('la devise reste GNF', await currencyOf(client, ids.orgA), 'GNF');

  const meme = await asUser(client, ids.aManager, () =>
    attempt(client, 'select public.set_organization_currency($1)', ['GNF']),
  );
  check('la même devise une seconde fois passe', meme.ok, meme.code ?? '');

  // ===================================================================
  group('Devise : réservée au responsable');
  // ===================================================================

  for (const [libelle, userId] of [
    ['un gestionnaire', ids.aOperator],
    ["l equipe plateforme", ids.platform],
    ['un compte sans organisation', ids.orphan],
  ]) {
    const refus = await asUser(client, userId, () =>
      attempt(client, 'select public.set_organization_currency($1)', ['GNF']),
    );
    check(
      `${libelle} ne choisit pas la devise`,
      !refus.ok && refus.code === DENIED,
      refus.code ?? 'accepte',
    );
  }

  const lecture = await asUser(client, ids.aOperator, () =>
    attempt(client, 'select public.organization_currency_locked() as v'),
  );
  expectEqual('le gestionnaire lit le verrou', lecture.value?.v, true);

  // ===================================================================
  group('Devise : un montant nouveau est dans la devise de l’organisation');
  // ===================================================================

  // La devise change sans passer par la fonction : c'est le cas d'un
  // appareil resté sur l'ancienne, pendant qu'un autre l'a changée.
  await client.query(
    `update public.organizations set default_currency = 'XOF' where id = $1`,
    [ids.orgB],
  );

  const ancienne = await expenseIn(client, ids.orgB, ids.farmB1, 'GNF');
  check(
    'une dépense dans l’ancienne devise est refusée',
    !ancienne.ok && ancienne.code === RULE,
    ancienne.code ?? 'acceptee',
  );
  check(
    'le refus demande de recharger',
    ancienne.message ===
      'la devise de l’organisation est XOF : rechargez l’application avant d’enregistrer ce montant',
    ancienne.message ?? '',
  );

  const bonne = await expenseIn(client, ids.orgB, ids.farmB1, 'XOF');
  check('une dépense dans la devise de l’organisation passe', bonne.ok, bonne.code ?? '');

  const vente = await attempt(
    client,
    `insert into public.sales
       (organization_id, farm_id, sale_type, quantity, unit, unit_price,
        currency, status, occurred_on, operation_id)
     values ($1, $2, 'eggs', 10, 'alveole', 30000, 'GNF', 'confirmed',
             current_date, gen_random_uuid())`,
    [ids.orgB, ids.farmB1],
  );
  check(
    'une vente dans l’ancienne devise est refusée',
    !vente.ok && vente.code === RULE,
    vente.code ?? 'acceptee',
  );

  const item = (await client.query(
    'select id from public.inventory_items where organization_id = $1 limit 1',
    [ids.orgB],
  )).rows[0].id;
  const achat = await attempt(
    client,
    `insert into public.inventory_movements
       (organization_id, farm_id, item_id, movement_type, quantity,
        occurred_on, unit_cost, currency, notes, operation_id)
     values ($1, $2, $3, 'transfer_in', 10, current_date, 8000, 'GNF',
             'sonde', gen_random_uuid())`,
    [ids.orgB, ids.farmB1, item],
  );
  check(
    'un achat de stock dans l’ancienne devise est refusé',
    !achat.ok && achat.code === RULE,
    achat.code ?? 'accepte',
  );

  const sansCout = await attempt(
    client,
    `insert into public.inventory_movements
       (organization_id, farm_id, item_id, movement_type, quantity,
        occurred_on, notes, operation_id)
     values ($1, $2, $3, 'transfer_in', 10, current_date,
             'sonde', gen_random_uuid())`,
    [ids.orgB, ids.farmB1, item],
  );
  check('un mouvement sans coût ne porte aucune devise, et passe', sansCout.ok, sansCout.code ?? '');

  // Les centimes de l'euro se gardent : la colonne est numeric(14, 2).
  await client.query(
    `update public.organizations set default_currency = 'EUR' where id = $1`,
    [ids.orgB],
  );
  const centimes = await expenseIn(client, ids.orgB, ids.farmB1, 'EUR');
  check('une dépense en euros passe', centimes.ok, centimes.code ?? '');
  const { rows } = await client.query(
    `select amount::text as a from public.expenses
      where organization_id = $1 and currency = 'EUR'`,
    [ids.orgB],
  );
  expectEqual('les centimes sont gardés', rows[0]?.a, '1250.50');
}
