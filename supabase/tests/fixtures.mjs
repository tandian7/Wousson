// Jeu de donnees des tests d'isolation.
//
// Deux organisations concurrentes, chacune avec ses fermes, ses lots et
// ses ecritures. Tous les roles et tous les statuts sont representes, y
// compris ceux qui ne doivent rien voir.
//
// Tout est insere avec le role de session (`postgres`), qui contourne RLS.
// Les tests, eux, lisent avec l'identite d'utilisateurs reels.

const INSTANCE = '00000000-0000-0000-0000-000000000000';

/** Identifiants fixes, lisibles dans les messages d'echec. */
export const ids = {
  orgA: 'a0000000-0000-4000-8000-000000000001',
  orgB: 'b0000000-0000-4000-8000-000000000001',

  farmA1: 'a0000000-0000-4000-8000-0000000000f1',
  farmA2: 'a0000000-0000-4000-8000-0000000000f2',
  farmB1: 'b0000000-0000-4000-8000-0000000000f1',

  // Organisation A
  aManager: 'a0000000-0000-4000-8000-00000000aa01',
  aOperator: 'a0000000-0000-4000-8000-00000000aa02',

  // Second gestionnaire de la meme ferme. Il etait l'agent terrain
  // jusqu'a l'ADR-020 ; il garde son role de temoin, deux membres d'une
  // meme ferme qui ne doivent pas se confondre.
  aOperator2: 'a0000000-0000-4000-8000-00000000aa03',
  aSuspended: 'a0000000-0000-4000-8000-00000000aa04',
  aDisabled: 'a0000000-0000-4000-8000-00000000aa05',
  aInvited: 'a0000000-0000-4000-8000-00000000aa06',

  // Organisation B
  bManager: 'b0000000-0000-4000-8000-00000000bb01',

  // Equipe plateforme
  platform: 'c0000000-0000-4000-8000-00000000cc01',

  // Utilisateur authentifie sans aucune appartenance : ni membre, ni
  // equipe plateforme. Cas D des exigences d'isolation.
  orphan: 'e0000000-0000-4000-8000-00000000ee01',

  // Compte dont l'adresse n'a jamais ete confirmee.
  unconfirmed: 'e0000000-0000-4000-8000-00000000ee02',

  // Ressources metier. Un UUID n'accepte que des caracteres
  // hexadecimaux : pas de `s` pour sale.
  //
  // Ni lot ni batiment : la ferme porte le cheptel (ADR-009).
  itemA1: 'a0000000-0000-4000-8000-0000000000d1',
  expenseA1: 'a0000000-0000-4000-8000-0000000000e1',
  expenseConfirmed: 'a0000000-0000-4000-8000-0000000000e2',
  saleA1: 'a0000000-0000-4000-8000-00000000005a',
  contactA1: 'a0000000-0000-4000-8000-0000000000c1',
  eventA1: 'a0000000-0000-4000-8000-0000000000ec',
  collectionA1: 'a0000000-0000-4000-8000-0000000000cc',
  planFree: 'd0000000-0000-4000-8000-0000000000f0',
};

// Les identifiants ci-dessus doivent rester des UUID valides.
for (const [key, value] of Object.entries(ids)) {
  if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/.test(value)) {
    throw new Error(`fixture: identifiant invalide pour ${key} : ${value}`);
  }
}

// L'ADRESSE EST CONFIRMEE, comme celle de n'importe quel compte reel :
// `enable_signup = false` ferme l'inscription libre, et le seul chemin de
// creation, l'invitation GoTrue, confirme l'adresse au clic du lien.
// `accept_invitation` l'exige ; un jeu de test non confirme testerait un
// compte qui n'existe pas en production.
async function createUser(client, id, email, { confirmed = true } = {}) {
  await client.query(
    `insert into auth.users
       (id, instance_id, aud, role, email, email_confirmed_at)
     values ($1, $2, 'authenticated', 'authenticated', $3,
             case when $4 then now() else null end)`,
    [id, INSTANCE, email, confirmed],
  );
}

// Un gestionnaire porte les quatre blocs, comme apres la migration de
// l'ADR-027 ; un responsable aucun.
async function addMember(client, orgId, userId, role, status) {
  await client.query(
    `insert into public.organization_members
       (organization_id, user_id, role, status, duties)
     values ($1, $2, $3::public.org_role, $4,
             case when $3::public.org_role = 'farm_operator'
               then enum_range(null::public.member_duty)
               else array[]::public.member_duty[] end)`,
    [orgId, userId, role, status],
  );
}

export async function seed(client) {
  // --- Comptes -------------------------------------------------------
  await createUser(client, ids.aManager, 'manager.a@test.invalid');
  await createUser(client, ids.aOperator, 'operator.a@test.invalid');
  await createUser(client, ids.aOperator2, 'operator2.a@test.invalid');
  await createUser(client, ids.aSuspended, 'suspended.a@test.invalid');
  await createUser(client, ids.aDisabled, 'disabled.a@test.invalid');
  await createUser(client, ids.aInvited, 'invited.a@test.invalid');
  await createUser(client, ids.bManager, 'manager.b@test.invalid');
  await createUser(client, ids.platform, 'platform@test.invalid');
  await createUser(client, ids.orphan, 'orphelin@test.invalid');
  // Adresse jamais confirmee. Aucune appartenance : il n'entre dans aucun
  // decompte de membre, et ne sert qu'a verifier qu'un jeton ne suffit pas
  // a prouver qu'on est titulaire de l'adresse invitee.
  await createUser(client, ids.unconfirmed, 'jamais.confirme@test.invalid', {
    confirmed: false,
  });

  await client.query('insert into app.platform_admins (user_id) values ($1)', [
    ids.platform,
  ]);

  // --- Organisations et fermes ---------------------------------------
  await client.query(
    `insert into public.organizations (id, name, slug) values
       ($1, 'Organisation Alpha', 'test-alpha'),
       ($2, 'Organisation Beta',  'test-beta')`,
    [ids.orgA, ids.orgB],
  );

  await client.query(
    `insert into public.farms (id, organization_id, name) values
       ($1, $4, 'Ferme Conakry'),
       ($2, $4, 'Ferme Kindia'),
       ($3, $5, 'Ferme Labe')`,
    [ids.farmA1, ids.farmA2, ids.farmB1, ids.orgA, ids.orgB],
  );

  // --- Appartenances --------------------------------------------------
  await addMember(client, ids.orgA, ids.aManager, 'farm_manager', 'active');
  await addMember(client, ids.orgA, ids.aOperator, 'farm_operator', 'active');
  await addMember(client, ids.orgA, ids.aOperator2, 'farm_operator', 'active');
  await addMember(client, ids.orgA, ids.aSuspended, 'farm_operator', 'suspended');
  await addMember(client, ids.orgA, ids.aDisabled, 'farm_manager', 'disabled');
  await addMember(client, ids.orgA, ids.aInvited, 'farm_operator', 'invited');
  await addMember(client, ids.orgB, ids.bManager, 'farm_manager', 'active');

  // Scope ferme : les deux gestionnaires et le suspendu ne sont rattaches
  // qu'a la ferme A1. Le farm_manager n'a pas besoin de rattachement, il
  // voit toute son organisation.
  for (const userId of [ids.aOperator, ids.aOperator2, ids.aSuspended]) {
    await client.query(
      `insert into public.farm_members (organization_id, farm_id, user_id)
       values ($1, $2, $3)`,
      [ids.orgA, ids.farmA1, userId],
    );
  }

  // --- Invitations -----------------------------------------------------
  await client.query(
    `insert into public.invitations
       (organization_id, farm_id, email, role, token_hash, expires_at)
     values ($1, $2, 'nouvelle@test.invalid', 'farm_operator',
             'empreinte-test-a', now() + interval '7 days')`,
    [ids.orgA, ids.farmA1],
  );

  // --- Cheptel --------------------------------------------------------
  //
  // Mise en place initiale, puis une mortalite. Les evenements se
  // rattachent a la FERME : ni lot ni batiment (ADR-009).
  await client.query(
    `insert into public.livestock_events
       (id, organization_id, farm_id, category, event_type, quantity,
        occurred_on, is_initial, hatch_date, breed, operation_id)
     values
       ($1, $2, $3, 'layer', 'arrival', 1000, date '2026-01-15', true,
        date '2025-09-01', 'ISA Brown', gen_random_uuid()),
       (gen_random_uuid(), $2, $3, 'layer', 'mortality', 12,
        date '2026-02-10', false, null, null, gen_random_uuid())`,
    [ids.eventA1, ids.orgA, ids.farmA1],
  );

  await client.query(
    `insert into public.livestock_events
       (organization_id, farm_id, category, event_type, quantity,
        occurred_on, is_initial, operation_id)
     values ($1, $2, 'layer', 'arrival', 800, date '2026-01-20', true,
             gen_random_uuid())`,
    [ids.orgB, ids.farmB1],
  );

  // --- Production ------------------------------------------------------
  await client.query(
    `insert into public.egg_collections
       (id, organization_id, farm_id, collection_date, trays,
        units, operation_id)
     values ($1, $2, $3, date '2026-02-10', 30, 7, gen_random_uuid())`,
    [ids.collectionA1, ids.orgA, ids.farmA1],
  );

  // --- Stock d'oeufs de depart (ADR-046) --------------------------------
  //
  // Les suites qui vendent des oeufs (numerotation, trop-percu, cloture,
  // devise...) ne testent pas le stock : sans ce depot, PostgreSQL
  // refuserait leurs ventes. Decembre 2025, avant toute date que lisent
  // les tests d'indicateurs (janvier doit rester sans production) et avant
  // la plus ancienne vente d'essai (30/12/2025).
  await client.query(
    `insert into public.egg_collections
       (organization_id, farm_id, collection_date, trays, units, operation_id)
     values ($1, $2, date '2025-12-01', 10000, 0, gen_random_uuid()),
            ($1, $3, date '2025-12-01', 10000, 0, gen_random_uuid()),
            ($4, $5, date '2025-12-01', 10000, 0, gen_random_uuid())`,
    [ids.orgA, ids.farmA1, ids.farmA2, ids.orgB, ids.farmB1],
  );

  // --- Stocks -----------------------------------------------------------
  await client.query(
    `insert into public.inventory_items
       (id, organization_id, farm_id, name, category, unit,
        daily_ration_per_hen, livestock_category)
     values ($1, $2, $3, 'Aliment ponte', 'feed', 'kg', 0.120, 'layer')`,
    [ids.itemA1, ids.orgA, ids.farmA1],
  );

  await client.query(
    `insert into public.inventory_movements
       (organization_id, farm_id, item_id, movement_type, quantity,
        occurred_on, unit_cost, currency, operation_id)
     values ($1, $2, $3, 'purchase', 500, date '2026-02-01', 8500, 'GNF',
             gen_random_uuid())`,
    [ids.orgA, ids.farmA1, ids.itemA1],
  );

  // --- Finances ---------------------------------------------------------
  await client.query(
    `insert into public.expenses
       (id, organization_id, farm_id, category, amount, currency, status,
        incurred_on, operation_id)
     values
       ($1, $3, $4, 'feed', 4250000, 'GNF', 'draft', date '2026-02-01',
        gen_random_uuid()),
       ($2, $3, $4, 'health', 300000, 'GNF', 'confirmed', date '2026-02-05',
        gen_random_uuid())`,
    [ids.expenseA1, ids.expenseConfirmed, ids.orgA, ids.farmA1],
  );

  await client.query(
    `insert into public.sales
       (id, organization_id, farm_id, sale_type, quantity, unit,
        unit_price, currency, status, occurred_on, customer_name,
        operation_id)
     values ($1, $2, $3, 'eggs', 120, 'alveole', 32000, 'GNF',
             'confirmed', date '2026-02-11', 'Marche Madina',
             gen_random_uuid())`,
    [ids.saleA1, ids.orgA, ids.farmA1],
  );

  await client.query(
    `insert into public.payments
       (organization_id, sale_id, amount, currency, method, paid_on,
        operation_id)
     values ($1, $2, 2000000, 'GNF', 'mobile_money', date '2026-02-12',
             gen_random_uuid())`,
    [ids.orgA, ids.saleA1],
  );

  await client.query(
    `insert into public.attachments
       (organization_id, expense_id, storage_path, file_name, operation_id)
     values ($1, $2, $3, 'facture-test.pdf',
             gen_random_uuid())`,
    [ids.orgA, ids.expenseA1, `${ids.orgA}/expenses/${ids.expenseA1}/facture-test.pdf`],
  );

  await client.query(
    `insert into public.contacts (id, organization_id, name, phone, operation_id)
     values ($1, $2, 'Marche Madina', '+224622000000', gen_random_uuid())`,
    [ids.contactA1, ids.orgA],
  );

  // --- Abonnements -------------------------------------------------------
  await client.query(
    `insert into public.plans
       (id, code, name, price_amount, currency, billing_interval, max_farms)
     values ($1, 'test_free', 'Offre de test', 0, 'GNF', 'month', 1)`,
    [ids.planFree],
  );

  // LE TARIF EST UNE LIGNE A PART DEPUIS L'ADR-019. `plans.price_amount`
  // reste le prix de reference affiche ; ce qui est reellement debite se
  // lit dans `plan_prices`, par devise, parce que ni Stripe ni PayPal ne
  // facturent en GNF. Une offre sans ligne ici n'est payable par personne.
  await client.query(
    `insert into public.plan_prices (plan_id, currency, billing_interval, amount)
     values ($1, 'GNF', 'month', 0)`,
    [ids.planFree],
  );

  await client.query(
    `insert into public.subscriptions (organization_id, plan_id, status)
     values ($1, $3, 'active'), ($2, $3, 'active')`,
    [ids.orgA, ids.orgB, ids.planFree],
  );

  await client.query(
    `insert into public.subscription_events
       (organization_id, event_type, provider)
     values ($1, 'activated', 'manual')`,
    [ids.orgA],
  );

  // --- Audit ---------------------------------------------------------------
  await client.query(
    `insert into public.audit_log
       (actor_user_id, organization_id, farm_id, action, entity_type,
        entity_id)
     values ($1, $2, $3, 'insert', 'expenses', $4)`,
    [ids.aOperator, ids.orgA, ids.farmA1, ids.expenseA1],
  );

  await seedMirrorForOrgB(client);
}

/**
 * Donne a l'organisation B une ligne dans CHAQUE table metier.
 *
 * Sans cela, un test « l'utilisateur A voit zero ligne de B » reussirait
 * meme si RLS etait desactivee, faute de ligne a voir. La symetrie est ce
 * qui rend la preuve valable.
 */
async function seedMirrorForOrgB(client) {
  await client.query(
    `insert into public.farm_members (organization_id, farm_id, user_id)
     values ($1, $2, $3)`,
    [ids.orgB, ids.farmB1, ids.bManager],
  );

  await client.query(
    `insert into public.egg_collections
       (organization_id, farm_id, collection_date, trays, units,
        operation_id)
     values ($1, $2, date '2026-02-10', 22, 4, gen_random_uuid())`,
    [ids.orgB, ids.farmB1],
  );

  const item = (await client.query(
    `insert into public.inventory_items
       (organization_id, farm_id, name, category, unit, livestock_category)
     values ($1, $2, 'Aliment B', 'feed', 'kg', 'layer') returning id`,
    [ids.orgB, ids.farmB1],
  )).rows[0].id;

  await client.query(
    `insert into public.inventory_movements
       (organization_id, farm_id, item_id, movement_type, quantity,
        occurred_on, operation_id)
     values ($1, $2, $3, 'purchase', 300, date '2026-02-02',
             gen_random_uuid())`,
    [ids.orgB, ids.farmB1, item],
  );

  const expense = (await client.query(
    `insert into public.expenses
       (organization_id, farm_id, category, amount, currency, incurred_on,
        operation_id)
     values ($1, $2, 'feed', 990000, 'GNF', date '2026-02-02',
             gen_random_uuid()) returning id`,
    [ids.orgB, ids.farmB1],
  )).rows[0].id;

  const sale = (await client.query(
    `insert into public.sales
       (organization_id, farm_id, sale_type, quantity, unit, unit_price,
        currency, status, occurred_on, operation_id)
     values ($1, $2, 'eggs', 40, 'alveole', 31000, 'GNF', 'confirmed',
             date '2026-02-12', gen_random_uuid()) returning id`,
    [ids.orgB, ids.farmB1],
  )).rows[0].id;

  await client.query(
    `insert into public.payments
       (organization_id, sale_id, amount, currency, method, paid_on,
        operation_id)
     values ($1, $2, 500000, 'GNF', 'cash', date '2026-02-13',
             gen_random_uuid())`,
    [ids.orgB, sale],
  );

  await client.query(
    `insert into public.attachments
       (organization_id, expense_id, storage_path, file_name, operation_id)
     values ($1, $2, $3, 'piece.pdf',
             gen_random_uuid())`,
    [ids.orgB, expense, `${ids.orgB}/expenses/${expense}/piece.pdf`],
  );

  await client.query(
    `insert into public.contacts (organization_id, name, operation_id)
     values ($1, 'Client Beta', gen_random_uuid())`,
    [ids.orgB],
  );

  await client.query(
    `insert into public.subscription_events
       (organization_id, event_type, provider)
     values ($1, 'activated', 'manual')`,
    [ids.orgB],
  );

  await client.query(
    `insert into public.invitations
       (organization_id, farm_id, email, role, token_hash, expires_at)
     values ($1, $2, 'nouvelle@beta.invalid', 'farm_operator',
             'empreinte-test-b', now() + interval '7 days')`,
    [ids.orgB, ids.farmB1],
  );

  await client.query(
    `insert into public.audit_log
       (actor_user_id, organization_id, farm_id, action, entity_type,
        entity_id)
     values ($1, $2, $3, 'insert', 'expenses', $4)`,
    [ids.bManager, ids.orgB, ids.farmB1, expense],
  );
}

/** Tables metier portant une colonne `organization_id`. */
export const TENANT_TABLES = [
  'organizations',
  'farms',
  'farm_members',
  'livestock_events',
  'egg_collections',
  'inventory_items',
  'inventory_movements',
  'expenses',
  'sales',
  'payments',
  'attachments',
  'contacts',
  'subscriptions',
  'subscription_events',
  'audit_log',
];
