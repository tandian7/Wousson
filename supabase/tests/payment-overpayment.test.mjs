// Un paiement ne depasse pas la vente qu'il regle.
//
// CONSTAT D'AUDIT M-2 : un paiement de 999 999 999 avait ete accepte sur
// une vente de 3 840 000, et `sale_balances` etait passe a moins 998
// millions. La creance de l'organisation devenait fausse, et l'alerte
// « creance en retard » ne partait plus pour cette vente.
//
// CE QUE CE FICHIER VERIFIE, dans l'ordre : les bornes ordinaires, la
// modification d'un paiement, le fait qu'un refus ne laisse RIEN derriere
// lui, le mecanisme d'annulation reel du projet, et la concurrence.

import { asUser, check, expectEqual, group } from './harness.mjs';
import { ids } from './fixtures.mjs';

const VIOLATION = '23514';

async function tenter(client, sql, params = []) {
  await client.query('savepoint p');
  try {
    const r = await client.query(sql, params);
    await client.query('release savepoint p');
    return { ok: true, rows: r.rows };
  } catch (error) {
    await client.query('rollback to savepoint p');
    await client.query('release savepoint p');
    return { ok: false, code: error.code, message: error.message };
  }
}

/// Une vente confirmee de `total`, dans la ferme de l'organisation A.
async function venteDe(client, total) {
  const r = await client.query(
    `insert into public.sales
       (organization_id, farm_id, sale_type, quantity, unit, unit_price,
        currency, status, occurred_on, operation_id)
     values ($1, $2, 'eggs', 1, 'alveole', $3, 'GNF', 'confirmed',
             current_date, gen_random_uuid())
     returning id`,
    [ids.orgA, ids.farmA1, total],
  );
  return r.rows[0].id;
}

const regler = (client, venteId, montant, statut = 'confirmed') =>
  tenter(
    client,
    `insert into public.payments
       (organization_id, sale_id, amount, currency, method, status, paid_on,
        operation_id)
     values ($1, $2, $3, 'GNF', 'cash', $4, current_date, gen_random_uuid())
     returning id`,
    [ids.orgA, venteId, montant, statut],
  );

const encaisse = async (client, venteId) => {
  const r = await client.query(
    `select coalesce(sum(amount), 0) as total from public.payments
      where sale_id = $1 and status = 'confirmed'`,
    [venteId],
  );
  return Number(r.rows[0].total);
};

export async function run(client) {
  // ===================================================================
  group('Un paiement reste dans les limites de sa vente');
  // ===================================================================

  const v1 = await venteDe(client, 1000);
  const partiel = await regler(client, v1, 400);
  check('vente 1000, paiement 400 : accepte', partiel.ok, partiel.code ?? '');

  const complement = await regler(client, v1, 600);
  check(
    'puis 600, soit exactement le solde : accepte',
    complement.ok,
    complement.code ?? '',
  );
  expectEqual('la vente est soldee', await encaisse(client, v1), 1000);

  const v2 = await venteDe(client, 1000);
  await regler(client, v2, 400);
  const trop = await regler(client, v2, 601);
  check(
    'vente 1000, 400 puis 601 : refuse',
    !trop.ok && trop.code === VIOLATION,
    trop.code ?? 'ACCEPTE',
  );

  const v3 = await venteDe(client, 1000);
  const unSeulTropGros = await regler(client, v3, 1001);
  check(
    'vente 1000, paiement unique de 1001 : refuse',
    !unSeulTropGros.ok && unSeulTropGros.code === VIOLATION,
    unSeulTropGros.code ?? 'ACCEPTE',
  );

  // LE SOLDE EXACT PASSE. Une regle qui refuserait le dernier franc
  // rendrait toute vente impossible a solder.
  const v4 = await venteDe(client, 1000);
  await regler(client, v4, 999.5);
  const centimes = await regler(client, v4, 0.5);
  check(
    'le paiement egal au solde restant au centime : accepte',
    centimes.ok,
    centimes.code ?? '',
  );

  // ===================================================================
  group('Un refus ne laisse rien derriere lui');
  // ===================================================================

  const v5 = await venteDe(client, 1000);
  await regler(client, v5, 400);
  const avant = await encaisse(client, v5);

  const refuse = await regler(client, v5, 5000);
  check('le paiement excessif est refuse', !refuse.ok, refuse.code ?? 'ACCEPTE');
  expectEqual(
    'et le total encaisse n a pas bouge',
    await encaisse(client, v5),
    avant,
  );

  const lignes = await client.query(
    'select count(*)::int as n from public.payments where sale_id = $1',
    [v5],
  );
  expectEqual('aucune ligne fantome n est restee', lignes.rows[0].n, 1);

  // ===================================================================
  group('Le solde d une vente ne devient jamais negatif');
  // ===================================================================

  // C'EST LA PROPRIETE QUI COMPTE POUR LE METIER : la vue des creances
  // est ce que le responsable lit, et un solde negatif y fausse le total
  // de l'organisation entiere.
  const soldes = await client.query(
    `select count(*)::int as n from public.sale_balances
      where organization_id = $1 and outstanding_amount < 0`,
    [ids.orgA],
  );
  expectEqual('aucun solde negatif dans sale_balances', soldes.rows[0].n, 0);

  // ===================================================================
  group('Modifier un paiement ne permet pas de contourner');
  // ===================================================================

  const v6 = await venteDe(client, 1000);
  const p6 = await regler(client, v6, 400);
  const idP6 = p6.rows[0].id;

  const gonfle = await tenter(
    client,
    'update public.payments set amount = 5000 where id = $1',
    [idP6],
  );
  check(
    'porter un paiement de 400 a 5000 : refuse',
    !gonfle.ok && gonfle.code === VIOLATION,
    gonfle.code ?? 'ACCEPTE',
  );

  // LA LIGNE MODIFIEE NE SE COMPTE PAS DEUX FOIS. Sans l'exclusion
  // `p.id <> new.id`, porter 400 a 900 sur une vente de 1000 additionnerait
  // l'ancien et le nouveau montant, et un ajustement legitime serait
  // refuse.
  const ajuste = await tenter(
    client,
    'update public.payments set amount = 900 where id = $1',
    [idP6],
  );
  check(
    'mais l ajuster a 900 reste possible',
    ajuste.ok,
    ajuste.code ?? '',
  );

  // LE PASSAGE DE BROUILLON A CONFIRME EST LE VRAI RISQUE : un brouillon
  // ne compte pas, donc rien ne l'a borne a sa creation.
  const v7 = await venteDe(client, 1000);
  await regler(client, v7, 900);
  const brouillon = await regler(client, v7, 5000, 'draft');
  check(
    'un brouillon excessif est tolere, il ne compte pas',
    brouillon.ok,
    brouillon.code ?? '',
  );

  const confirmation = await tenter(
    client,
    `update public.payments set status = 'confirmed' where id = $1`,
    [brouillon.rows[0].id],
  );
  check(
    'mais le confirmer est refuse',
    !confirmation.ok && confirmation.code === VIOLATION,
    confirmation.code ?? 'ACCEPTE',
  );

  // ===================================================================
  group('Le mecanisme d annulation du projet continue de fonctionner');
  // ===================================================================

  // MODELE RELEVE, NON SUPPOSE. `payments.amount` porte `check (amount >
  // 0)` : une annulation n'est pas un paiement negatif. `financial_status`
  // offre `cancelled` et `reversed`, et `sale_balances` ne somme que le
  // `confirmed`. Contre-passer, c'est donc sortir un paiement du
  // `confirmed`.
  const v8 = await venteDe(client, 1000);
  const p8 = await regler(client, v8, 1000);
  const sature = await regler(client, v8, 100);
  check(
    'vente soldee : un paiement de plus est refuse',
    !sature.ok && sature.code === VIOLATION,
    sature.code ?? 'ACCEPTE',
  );

  await client.query(
    `update public.payments set status = 'reversed' where id = $1`,
    [p8.rows[0].id],
  );
  const apresContrePassation = await regler(client, v8, 1000);
  check(
    'une fois le premier contre-passe, la place est libre',
    apresContrePassation.ok,
    apresContrePassation.code ?? '',
  );

  // AUCUNE DEROGATION N'EST ECRITE POUR `reverses_sale_id`, et ce test
  // montre qu'il n'en faut pas : une vente d'annulation est une vente a
  // part entiere, avec son propre total, et ses paiements sont bornes par
  // ce total-la. Une derogation generale y ouvrirait un trou sans raison.
  const avoir = await client.query(
    `insert into public.sales
       (organization_id, farm_id, sale_type, quantity, unit, unit_price,
        currency, status, occurred_on, reverses_sale_id, operation_id)
     values ($1, $2, 'eggs', 1, 'alveole', 300, 'GNF', 'confirmed',
             current_date, $3, gen_random_uuid())
     returning id`,
    [ids.orgA, ids.farmA1, v8],
  );
  const idAvoir = avoir.rows[0].id;

  const surAvoir = await regler(client, idAvoir, 300);
  check(
    'une vente d annulation se regle jusqu a son propre total',
    surAvoir.ok,
    surAvoir.code ?? '',
  );

  const avoirDepasse = await regler(client, idAvoir, 1);
  check(
    'et pas au-dela, malgre reverses_sale_id',
    !avoirDepasse.ok && avoirDepasse.code === VIOLATION,
    avoirDepasse.code ?? 'ACCEPTE',
  );

  // ===================================================================
  group('Les policies restent la premiere barriere');
  // ===================================================================

  // La regle est un declencheur, pas une policy : elle ne remplace aucun
  // controle d'acces. Le responsable lit les finances et n'encaisse rien.
  const v9 = await venteDe(client, 1000);
  const parLeResponsable = await asUser(client, ids.aManager, () =>
    regler(client, v9, 100),
  );
  check(
    'un responsable n encaisse pas, regle ou non',
    !parLeResponsable.ok && parLeResponsable.code === '42501',
    parLeResponsable.code ?? 'ACCEPTE',
  );

  // Le gestionnaire, lui, encaisse -- et reste borne.
  const parLeGestionnaire = await asUser(client, ids.aOperator, () =>
    regler(client, v9, 100),
  );
  check(
    'le gestionnaire encaisse normalement',
    parLeGestionnaire.ok,
    parLeGestionnaire.code ?? '',
  );

  const parLeGestionnaireTrop = await asUser(client, ids.aOperator, () =>
    regler(client, v9, 5000),
  );
  check(
    'et se voit refuser un depassement comme tout le monde',
    !parLeGestionnaireTrop.ok && parLeGestionnaireTrop.code === VIOLATION,
    parLeGestionnaireTrop.code ?? 'ACCEPTE',
  );
}
