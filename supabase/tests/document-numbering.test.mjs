// Numerotation des pieces, et identite legale de l'emetteur.
//
// CE QUE CES TESTS FIGENT : une piece emise porte un numero que le serveur
// seul attribue, qui ne se repete pas, ne saute pas, et ne se modifie
// jamais. C'est la seule chose qui rend une liasse opposable -- un numero
// que le client pourrait choisir ne prouve rien, et une suite trouee se
// fait refuser telle quelle.
//
// L'exercice est l'annee civile : la suite repart au 1er janvier, et deux
// organisations ne partagent jamais la leur.

import { asUser, check, expectDenied, expectEqual, group } from './harness.mjs';
import { ids } from './fixtures.mjs';

const REFUSED = '22023';

/** Numero d'une piece, ou null. */
async function numberOf(client, sql, params) {
  const result = await client.query(sql, params);
  return result.rows[0] ?? null;
}

/** Rang porte par un numero : `FA-2026-000042` -> 42. */
const rank = (numero) => Number(numero.slice(-6));

async function insertSale(client, { status, on, org = ids.orgA, farm = ids.farmA1, number = null }) {
  return numberOf(
    client,
    `insert into public.sales
       (organization_id, farm_id, sale_type, quantity, unit, unit_price,
        currency, status, occurred_on, operation_id, document_number)
     values ($1, $2, 'eggs', 10, 'alveole', 30000, 'GNF', $3, $4,
             gen_random_uuid(), $5)
     returning id, document_number`,
    [org, farm, status, on, number],
  );
}

// `created_by` fait partie de la policy depuis « la signature du mouvement
// ne se delegue pas » : un mouvement porte la main qui l'a saisi.
async function insertMovement(client, { type, on, by, number = null }) {
  return numberOf(
    client,
    `insert into public.inventory_movements
       (organization_id, farm_id, item_id, movement_type, quantity,
        occurred_on, operation_id, created_by, voucher_number)
     values ($1, $2, $3, $4, 10, $5, gen_random_uuid(), $6, $7)
     returning id, voucher_number`,
    [ids.orgA, ids.farmA1, ids.itemA1, type, on, by, number],
  );
}

export async function run(client) {
  // ===================================================================
  group('Une piece confirmee nait numerotee');
  // ===================================================================

  const seeded = await client.query(
    `select
       (select document_number from public.sales where id = $1) as facture,
       (select receipt_number from public.payments
         where sale_id = $1 limit 1)                            as recu,
       (select voucher_number from public.inventory_movements
         where organization_id = $2
           and movement_type = 'purchase' limit 1)              as bon`,
    [ids.saleA1, ids.orgA],
  );
  const { facture, recu, bon } = seeded.rows[0];

  check(
    'la vente confirmee porte un numero de facture',
    /^FA-2026-[0-9]{6}$/.test(facture ?? ''),
    `obtenu ${facture}`,
  );
  check(
    'l encaissement porte un numero de recu',
    /^RC-2026-[0-9]{6}$/.test(recu ?? ''),
    `obtenu ${recu}`,
  );
  check(
    'l achat de stock porte un bon d entree',
    /^BE-2026-[0-9]{6}$/.test(bon ?? ''),
    `obtenu ${bon}`,
  );

  // ===================================================================
  group('La suite avance d un en un');
  // ===================================================================

  await asUser(client, ids.aOperator, async () => {
    const une = await insertSale(client, { status: 'confirmed', on: '2026-03-01' });
    const deux = await insertSale(client, { status: 'confirmed', on: '2026-03-02' });

    expectEqual(
      'la facture suivante prend le rang suivant',
      rank(deux.document_number),
      rank(une.document_number) + 1,
    );

    // L'EXERCICE PORTE LA SUITE. Une piece datee de l'an dernier ne vient
    // pas s'intercaler dans la suite de cette annee : elle a la sienne.
    const anPasse = await insertSale(client, { status: 'confirmed', on: '2025-12-30' });
    check(
      'une piece de l exercice precedent ouvre sa propre suite',
      anPasse.document_number === 'FA-2025-000001',
      `obtenu ${anPasse.document_number}`,
    );
  });

  // ===================================================================
  group('Chaque organisation a sa suite');
  // ===================================================================

  // DEUX FOIS LE NUMERO UN, ET C'EST LE RESULTAT ATTENDU. L'unicite porte
  // sur le couple (organisation, numero) : une suite partagee ferait
  // dependre le numero de facture d'un client du rythme de ventes d'un
  // autre, et trouerait les deux.
  const premieres = await client.query(
    `select organization_id, min(document_number) as document_number
       from public.sales
      where organization_id in ($1, $2)
        and document_number like 'FA-2026-%'
      group by organization_id`,
    [ids.orgA, ids.orgB],
  );

  const chezA = premieres.rows.find((r) => r.organization_id === ids.orgA);
  const chezB = premieres.rows.find((r) => r.organization_id === ids.orgB);

  expectEqual(
    'la premiere facture de l organisation A porte le numero un',
    chezA?.document_number,
    'FA-2026-000001',
  );
  expectEqual(
    'celle de l organisation B aussi, sans collision',
    chezB?.document_number,
    'FA-2026-000001',
  );

  // ===================================================================
  group('Un brouillon n est pas une piece');
  // ===================================================================

  await asUser(client, ids.aOperator, async () => {
    const brouillon = await insertSale(client, { status: 'draft', on: '2026-03-05' });

    expectEqual(
      'un brouillon n a pas de numero',
      brouillon.document_number,
      null,
    );

    // NUMEROTER UN BROUILLON GARANTIRAIT DES TROUS : un brouillon
    // abandonne emporterait son numero avec lui.
    const confirme = await client.query(
      `update public.sales set status = 'confirmed'
        where id = $1 returning document_number`,
      [brouillon.id],
    );
    check(
      'la confirmation le numerote',
      /^FA-2026-[0-9]{6}$/.test(confirme.rows[0].document_number ?? ''),
      `obtenu ${confirme.rows[0].document_number}`,
    );
  });

  // ===================================================================
  group('Le numero ne vient jamais du client');
  // ===================================================================

  await asUser(client, ids.aOperator, async () => {
    const pose = await expectDenied(
      client,
      `insert into public.sales
         (organization_id, farm_id, sale_type, quantity, unit, unit_price,
          currency, status, occurred_on, operation_id, document_number)
       values ($1, $2, 'eggs', 10, 'alveole', 30000, 'GNF', 'confirmed',
               date '2026-03-06', gen_random_uuid(), 'FA-2026-000999')`,
      [ids.orgA, ids.farmA1],
    );
    expectEqual('un numero de facture choisi par le client est refuse', pose, REFUSED);

    const brouillon = await insertSale(client, { status: 'draft', on: '2026-03-07' });
    const force = await expectDenied(
      client,
      `update public.sales set document_number = 'FA-2026-000998' where id = $1`,
      [brouillon.id],
    );
    expectEqual('poser un numero sur un brouillon est refuse', force, REFUSED);

    const recuPose = await expectDenied(
      client,
      `insert into public.payments
         (organization_id, sale_id, amount, currency, method, paid_on,
          operation_id, receipt_number)
       values ($1, $2, 1000, 'GNF', 'cash', date '2026-03-08',
               gen_random_uuid(), 'RC-2026-000999')`,
      [ids.orgA, ids.saleA1],
    );
    expectEqual('un numero de recu choisi par le client est refuse', recuPose, REFUSED);

    const bonPose = await expectDenied(
      client,
      `insert into public.inventory_movements
         (organization_id, farm_id, item_id, movement_type, quantity,
          occurred_on, operation_id, created_by, voucher_number)
       values ($1, $2, $3, 'adjustment_out', 5, date '2026-03-08',
               gen_random_uuid(), $4, 'BS-2026-000999')`,
      [ids.orgA, ids.farmA1, ids.itemA1, ids.aOperator],
    );
    expectEqual('un numero de bon choisi par le client est refuse', bonPose, REFUSED);
  });

  // ===================================================================
  group('Le sens du mouvement decide du bon');
  // ===================================================================

  // SORTIR L'ALIMENT EST UN GESTE DE TERRAIN, corriger un inventaire est
  // celui du gestionnaire. Les bons suivent les roles reels.
  const sortie = await asUser(client, ids.aOperator2, () =>
    insertMovement(client, {
      type: 'consumption',
      on: '2026-03-09',
      by: ids.aOperator2,
    }),
  );
  check(
    'une sortie porte un bon de sortie',
    /^BS-2026-[0-9]{6}$/.test(sortie.voucher_number ?? ''),
    `obtenu ${sortie.voucher_number}`,
  );

  await asUser(client, ids.aOperator, async () => {
    const entree = await insertMovement(client, {
      type: 'adjustment_in',
      on: '2026-03-09',
      by: ids.aOperator,
    });
    check(
      'une correction en entree porte un bon d entree',
      /^BE-2026-[0-9]{6}$/.test(entree.voucher_number ?? ''),
      `obtenu ${entree.voucher_number}`,
    );

    // UNE CONTRE-PASSATION EST UNE PIECE. Elle circule, donc elle a son
    // propre numero : reutiliser celui de l origine rendrait la liasse
    // illisible, et deux mouvements porteraient le meme bon.
    const contre = await client.query(
      `insert into public.inventory_movements
         (organization_id, farm_id, item_id, movement_type, quantity,
          occurred_on, operation_id, created_by, reverses_movement_id)
       values ($1, $2, $3, 'adjustment_out', 10, date '2026-03-09',
               gen_random_uuid(), $4, $5)
       returning voucher_number`,
      [ids.orgA, ids.farmA1, ids.itemA1, ids.aOperator, entree.id],
    );
    check(
      'la contre-passation porte son propre bon',
      contre.rows[0].voucher_number !== entree.voucher_number &&
        /^BS-2026-[0-9]{6}$/.test(contre.rows[0].voucher_number ?? ''),
      `obtenu ${contre.rows[0].voucher_number}`,
    );
  });

  // ===================================================================
  group('Le compteur reste hors de portee du client');
  // ===================================================================

  const compteur = await asUser(client, ids.aManager, () =>
    expectDenied(client, 'select * from app.document_sequences'),
  );
  check(
    'un membre ne lit pas le compteur de pieces',
    compteur !== null,
    'la lecture a reussi',
  );

  const fabrique = await asUser(client, ids.aManager, () =>
    expectDenied(
      client,
      `select app.next_document_number($1, 'invoice', 2026)`,
      [ids.orgA],
    ),
  );
  check(
    'un membre ne consomme pas le compteur lui-meme',
    fabrique !== null,
    'l appel a reussi',
  );

  // ===================================================================
  group('L identite legale appartient a la plateforme');
  // ===================================================================

  await asUser(client, ids.platform, async () => {
    await client.query(
      `update public.organizations
          set legal_name = 'Ferme Avicole Kindia SARL',
              legal_form = 'SARL',
              tax_id = '123456789',
              trade_register = 'GN.KND.2026.B.00123',
              tax_regime = 'Regime reel simplifie',
              address = 'Route de Mamou, Kindia',
              phone = '+224620000000',
              contact_email = 'contact@ferme-kindia.gn'
        where id = $1`,
      [ids.orgA],
    );
  });

  const lu = await asUser(client, ids.aManager, () =>
    client.query(
      'select tax_id, trade_register, legal_name from public.organizations where id = $1',
      [ids.orgA],
    ),
  );
  expectEqual(
    'le responsable lit le NIF de son organisation',
    lu.rows[0]?.tax_id,
    '123456789',
  );

  const ecrit = await asUser(client, ids.aManager, () =>
    client.query(
      `update public.organizations set tax_id = '000' where id = $1`,
      [ids.orgA],
    ),
  );
  expectEqual(
    'le responsable ne corrige pas son propre NIF',
    ecrit.rowCount,
    0,
  );

  const voisin = await asUser(client, ids.bManager, () =>
    client.query('select tax_id from public.organizations where id = $1', [
      ids.orgA,
    ]),
  );
  expectEqual(
    'l organisation voisine ne voit pas ce NIF',
    voisin.rowCount,
    0,
  );

  // ===================================================================
  group('Une identite invraisemblable est refusee');
  // ===================================================================

  await asUser(client, ids.platform, async () => {
    const courriel = await expectDenied(
      client,
      `update public.organizations set contact_email = 'pas-une-adresse'
        where id = $1`,
      [ids.orgA],
    );
    check(
      'un courriel sans arobase est refuse',
      courriel !== null,
      'la mise a jour a reussi',
    );

    const nif = await expectDenied(
      client,
      `update public.organizations set tax_id = repeat('9', 41) where id = $1`,
      [ids.orgA],
    );
    check('un NIF de 41 caracteres est refuse', nif !== null, 'la mise a jour a reussi');

    const vide = await expectDenied(
      client,
      `update public.organizations set legal_name = '   ' where id = $1`,
      [ids.orgA],
    );
    check(
      'une raison sociale faite d espaces est refusee',
      vide !== null,
      'la mise a jour a reussi',
    );
  });
}
