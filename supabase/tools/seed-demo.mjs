// Cree le jeu de demonstration.
//
// ECRITURE REELLE et permanente, contrairement a `supabase/tests/` qui
// annule toujours sa transaction.
//
// Idempotent : relancer le script remet le jeu dans l'etat attendu sans
// creer de doublon.

import { createHash } from 'node:crypto';

import { connect } from '../tests/harness.mjs';
import { DEMO_ORGS, DEMO_PASSWORD, PLATFORM_ADMIN } from './demo-data.mjs';

const INSTANCE = '00000000-0000-0000-0000-000000000000';

/**
 * Cree un compte utilisable par l'API Auth.
 *
 * Les colonnes de jetons sont mises a la chaine vide et non laissees a
 * NULL : GoTrue les lit dans des chaines Go non nullables, et un NULL
 * provoque « Database error querying schema » a la connexion, message qui
 * ne designe pas sa cause. Voir `repair-auth-user.mjs`.
 */
async function upsertAccount(client, account) {
  await client.query(
    `insert into auth.users (
       id, instance_id, aud, role, email, encrypted_password,
       email_confirmed_at, created_at, updated_at,
       raw_app_meta_data, raw_user_meta_data,
       confirmation_token, recovery_token, email_change_token_new,
       email_change, email_change_token_current, phone_change,
       phone_change_token, reauthentication_token
     ) values (
       $1, $2, 'authenticated', 'authenticated', $3,
       extensions.crypt($4, extensions.gen_salt('bf')),
       now(), now(), now(),
       '{"provider":"email","providers":["email"]}'::jsonb,
       $5::jsonb,
       '', '', '', '', '', '', '', ''
     )
     on conflict (id) do update
       set email = excluded.email,
           encrypted_password = excluded.encrypted_password,
           email_confirmed_at = now(),
           raw_user_meta_data = excluded.raw_user_meta_data,
           updated_at = now()`,
    [
      account.id,
      INSTANCE,
      account.email,
      DEMO_PASSWORD,
      JSON.stringify({ full_name: account.fullName }),
    ],
  );

  // GoTrue exige une identite pour la connexion par mot de passe.
  await client.query(
    `insert into auth.identities (
       provider_id, user_id, identity_data, provider, created_at, updated_at
     ) values ($1::text, $2::uuid, $3::jsonb, 'email', now(), now())
     on conflict (provider, provider_id) do nothing`,
    [
      account.id,
      account.id,
      JSON.stringify({ sub: account.id, email: account.email }),
    ],
  );

  // Le trigger cree le profil ; on force le nom au cas ou le compte
  // preexistait.
  await client.query(
    `insert into public.profiles (id, email, full_name)
     values ($1, $2, $3)
     on conflict (id) do update
       set email = excluded.email, full_name = excluded.full_name`,
    [account.id, account.email, account.fullName],
  );
}

/**
 * Cheptel, production, stock et finances d'une ferme.
 *
 * LA FERME PORTE TOUT. Ni lot ni batiment : voir
 * `docs/architecture/ADR-009-la-ferme-porte-le-cheptel.md`.
 *
 * L'EFFECTIF N'EST JAMAIS ECRIT. `docs/architecture/ADR-003` en fait une
 * regle : il se reconstruit depuis les evenements, et la vue
 * `farm_populations` le calcule. Ecrire un compteur ici creerait une
 * seconde verite, qui derive.
 *
 * `operation_id` est derive de l'identifiant de la ferme et du rang de
 * l'ecriture, donc stable : relancer le script ne cree aucun doublon,
 * l'unicite `(organization_id, operation_id)` s'en charge.
 */
async function seedFarmData(client, organizationId, farm) {
  if (!farm.arrival) return;

  // --- Cheptel -----------------------------------------------------------
  const events = [
    {
      category: farm.arrival.category ?? 'layer',
      type: 'arrival',
      quantity: farm.arrival.quantity,
      on: farm.arrival.on,
      isInitial: true,
      notes: null,
      breed: farm.arrival.breed,
      hatchDate: farm.arrival.hatchDate,
    },
    ...(farm.mortalities ?? []).map((m) => ({
      category: m.category ?? 'layer',
      type: 'mortality',
      quantity: m.quantity,
      on: m.on,
      isInitial: false,
      notes: m.cause,
      breed: null,
      hatchDate: null,
    })),
    ...(farm.cullings ?? []).map((c) => ({
      category: c.category ?? 'layer',
      type: 'culling',
      quantity: c.quantity,
      on: c.on,
      isInitial: false,
      notes: 'Réforme',
      breed: null,
      hatchDate: null,
    })),
  ];

  for (const [index, event] of events.entries()) {
    await client.query(
      `insert into public.livestock_events
         (organization_id, farm_id, category, event_type, quantity,
          occurred_on, is_initial, notes, breed, hatch_date, operation_id,
          device_id)
       values ($1, $2, $3::public.livestock_category,
               $4::public.flock_event_type, $5, $6, $7, $8, $9, $10,
               $11::uuid, 'demo-seed')
       on conflict (organization_id, operation_id) do nothing`,
      [
        organizationId,
        farm.id,
        event.category,
        event.type,
        event.quantity,
        event.on,
        event.isInitial,
        event.notes,
        event.breed,
        event.hatchDate,
        operationId(farm.id, 'e', index),
      ],
    );
  }

  // --- Production --------------------------------------------------------
  for (const [index, collection] of (farm.collections ?? []).entries()) {
    await client.query(
      `insert into public.egg_collections
         (organization_id, farm_id, collection_date, trays, units, broken,
          dirty, operation_id, device_id)
       values ($1, $2, $3, $4, $5, $6, $7, $8::uuid, 'demo-seed')
       on conflict (farm_id, collection_date) do update
         set trays = excluded.trays, units = excluded.units,
             broken = excluded.broken, dirty = excluded.dirty`,
      [
        organizationId,
        farm.id,
        collection.on,
        collection.trays,
        collection.units,
        collection.broken ?? 0,
        collection.dirty ?? 0,
        operationId(farm.id, 'c', index),
      ],
    );
  }

  // --- Stock -------------------------------------------------------------
  const item = farm.inventory;
  if (item) {
    await client.query(
      `insert into public.inventory_items
         (id, organization_id, farm_id, name, category, unit,
          reorder_threshold, daily_ration_per_hen, livestock_category)
       values ($1, $2, $3, $4, $5::public.inventory_category, $6, $7, $8,
               $9::public.livestock_category)
       on conflict (id) do update set name = excluded.name`,
      [
        item.id,
        organizationId,
        farm.id,
        item.name,
        item.category,
        item.unit,
        item.reorderThreshold,
        item.dailyRationPerHen,
        item.category === 'feed' ? (item.livestockCategory ?? 'layer') : null,
      ],
    );

    for (const [index, movement] of (item.movements ?? []).entries()) {
      await client.query(
        `insert into public.inventory_movements
           (organization_id, farm_id, item_id, movement_type, quantity,
            occurred_on, unit_cost, currency, operation_id, device_id)
         values ($1, $2, $3, $4::public.inventory_movement_type, $5, $6, $7,
                 $8::public.currency_code, $9::uuid, 'demo-seed')
         on conflict (organization_id, operation_id) do nothing`,
        [
          organizationId,
          farm.id,
          item.id,
          movement.type,
          movement.quantity,
          movement.on,
          movement.unitCost ?? null,
          movement.unitCost ? 'GNF' : null,
          operationId(farm.id, 'm', index),
        ],
      );
    }
  }

  // --- Depenses ----------------------------------------------------------
  for (const [index, expense] of (farm.expenses ?? []).entries()) {
    await client.query(
      `insert into public.expenses
         (organization_id, farm_id, category, amount, currency, status,
          incurred_on, description, operation_id, device_id)
       values ($1, $2, $3::public.expense_category, $4, 'GNF', 'confirmed',
               $5, $6, $7::uuid, 'demo-seed')
       on conflict (organization_id, operation_id) do nothing`,
      [
        organizationId,
        farm.id,
        expense.category,
        expense.amount,
        expense.on,
        expense.description,
        operationId(farm.id, 'x', index),
      ],
    );
  }

  // --- Ventes et encaissements -------------------------------------------
  for (const [index, sale] of (farm.sales ?? []).entries()) {
    const saleId = operationId(farm.id, 'sid', index);

    await client.query(
      `insert into public.sales
         (id, organization_id, farm_id, sale_type, quantity, unit,
          unit_price, currency, status, occurred_on, customer_name,
          operation_id, device_id)
       values ($1, $2, $3, $4::public.sale_type, $5, $6, $7, 'GNF',
               'confirmed', $8, $9, $10::uuid, 'demo-seed')
       on conflict (id) do nothing`,
      [
        saleId,
        organizationId,
        farm.id,
        sale.type,
        sale.quantity,
        sale.unit,
        sale.unitPrice,
        sale.on,
        sale.customerName,
        operationId(farm.id, 'v', index),
      ],
    );

    // Une vente partiellement reglee laisse une creance : c'est une
    // realite du terrain, et un jeu ou tout est paye ne la montrerait
    // jamais.
    const paid = Math.round(sale.quantity * sale.unitPrice * sale.paidRatio);
    if (paid > 0) {
      await client.query(
        `insert into public.payments
           (organization_id, sale_id, amount, currency, method, status,
            paid_on, operation_id, device_id)
         values ($1, $2, $3, 'GNF', 'mobile_money', 'confirmed', $4,
                 $5::uuid, 'demo-seed')
         on conflict (organization_id, operation_id) do nothing`,
        [
          organizationId,
          saleId,
          paid,
          sale.on,
          operationId(farm.id, 'p', index),
        ],
      );
    }
  }
}

/**
 * Identifiant stable, derive de la ferme, du genre d'ecriture et du rang.
 *
 * Par empreinte, et non par decoupage de l'UUID : ce qui distingue deux
 * fermes d'une meme organisation vit dans les 12 DERNIERS caracteres. Une
 * troncature en tete produirait le meme identifiant pour toutes, et la
 * contrainte d'unicite les rejetterait -- ce qu'elle doit faire.
 *
 * Stable veut dire idempotent : relancer le script recalcule les memes
 * valeurs, l'unicite absorbe le rejeu au lieu de creer des doublons.
 */
function operationId(farmId, kind, index) {
  const hex = createHash('sha256')
    .update(`${farmId}:${kind}:${index}`)
    .digest('hex');

  // Forme d'un UUID v4 : la version et la variante sont imposees, le reste
  // vient de l'empreinte.
  return [
    hex.slice(0, 8),
    hex.slice(8, 12),
    `4${hex.slice(13, 16)}`,
    `8${hex.slice(17, 20)}`,
    hex.slice(20, 32),
  ].join('-');
}

// LE MOT DE PASSE VIENT DE L'ENVIRONNEMENT, jamais du depot. Refuser
// plutot que retomber sur une valeur par defaut : un jeu de
// demonstration dont tout le monde connait le mot de passe est
// exactement ce qu'un audit a releve (CRIT-1).
if (!DEMO_PASSWORD) {
  console.error(
    'WOUSSON_DEMO_PASSWORD est absent.\n' +
      'Definissez-le avant de semer :\n' +
      '  WOUSSON_DEMO_PASSWORD="<un mot de passe a vous>" \\\n' +
      '    node supabase/tools/seed-demo.mjs\n' +
      'Il ne doit etre ecrit ni dans le depot, ni dans un fichier commite.',
  );
  process.exit(1);
}

const client = await connect();

try {
  await client.query('begin');

  for (const org of DEMO_ORGS) {
    await client.query(
      `insert into public.organizations (id, name, slug)
       values ($1, $2, $3)
       on conflict (id) do update set name = excluded.name`,
      [org.id, org.name, org.slug],
    );

    for (const farm of org.farms) {
      await client.query(
        `insert into public.farms (id, organization_id, name)
         values ($1, $2, $3)
         on conflict (id) do update set name = excluded.name`,
        [farm.id, org.id, farm.name],
      );

      await seedFarmData(client, org.id, farm);
    }

    for (const member of org.members) {
      await upsertAccount(client, member);

      await client.query(
        `insert into public.organization_members
           (organization_id, user_id, role, status, joined_at)
         values ($1, $2, $3, 'active', now())
         on conflict (organization_id, user_id) do update
           set role = excluded.role, status = 'active'`,
        [org.id, member.id, member.role],
      );

      for (const farmId of member.farms) {
        await client.query(
          `insert into public.farm_members (organization_id, farm_id, user_id)
           values ($1, $2, $3)
           on conflict (farm_id, user_id) do nothing`,
          [org.id, farmId, member.id],
        );
      }
    }
  }

  // --- Administrateur plateforme -----------------------------------------
  //
  // Cree APRES les organisations, mais il n'appartient a aucune : il n'a ni
  // ligne dans `organization_members`, ni rattachement a une ferme. Son
  // pouvoir vient de `app.platform_admins`, table du schema prive.
  // Voir `docs/architecture/ADR-004`.
  await upsertAccount(client, PLATFORM_ADMIN);
  await client.query(
    `insert into app.platform_admins (user_id, note)
     values ($1, 'compte de test')
     on conflict (user_id) do nothing`,
    [PLATFORM_ADMIN.id],
  );

  await client.query('commit');

  console.log('\nJeu de test en place.\n');
  for (const org of DEMO_ORGS) {
    console.log(`  ${org.name}  (${org.farms.length} ferme(s))`);
    for (const member of org.members) {
      console.log(`    ${member.email.padEnd(32)} ${member.role}`);
    }
  }
  console.log('\n  Wousson  (aucune organisation)');
  console.log(`    ${PLATFORM_ADMIN.email.padEnd(32)} platform_admin`);

  // LE MOT DE PASSE N'EST PAS REAFFICHE. Celui qui seme vient de le
  // fournir ; l'ecrire dans un terminal le depose dans un historique de
  // shell, et parfois dans un journal de CI.
  console.log('\n  Mot de passe : celui fourni dans WOUSSON_DEMO_PASSWORD.');
  console.log('  Suppression : node supabase/tools/drop-demo.mjs\n');

  console.log('  Adresses en @demo.invalid : domaine reserve par la RFC 2606,');
  console.log('  ou rien n est routable. Aucun courriel ne peut y arriver,');
  console.log('  meme declenche par erreur.\n');
} catch (error) {
  await client.query('rollback');
  console.error('Echec :', error.code ?? '', error.message);
  process.exitCode = 1;
} finally {
  await client.end();
}
