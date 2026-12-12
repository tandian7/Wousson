// L'achat d'aliment entre en stock par la depense, et un mouvement se
// corrige sans s'effacer (ADR-036).
//
// La concurrence repose sur deux verrous deja eprouves : la ligne de la
// depense ou du mouvement d'origine, puis celle de l'article (ADR-034).
// Une seule connexion ne peut pas la rejouer ; l'idempotence, si.

import { asUser, check, expectEqual, group } from './harness.mjs';
import { ids } from './fixtures.mjs';

const DENIED = '42501';
const INVALID = '22023';
const VIOLATION = '23514';
const DUPLICATE = '23505';

async function tenter(client, sql, params = []) {
  await client.query('savepoint a');
  try {
    const r = await client.query(sql, params);
    await client.query('release savepoint a');
    return { ok: true, rows: r.rows };
  } catch (error) {
    await client.query('rollback to savepoint a');
    await client.query('release savepoint a');
    return { ok: false, code: error.code, message: error.message };
  }
}

const refuse = (r, code) => !r.ok && r.code === code;
const raison = (r) => (r.ok ? 'ACCEPTE' : `${r.code} ${r.message}`);

const article = async (client, nom, unite = 'kg', categorie = 'feed') =>
  (
    await client.query(
      `insert into public.inventory_items
         (organization_id, farm_id, name, category, unit, livestock_category)
       values ($1, $2, $3, $4::public.inventory_category, $5,
               case when $4::text = 'feed' then 'layer'::public.livestock_category end)
       returning id`,
      [ids.orgA, ids.farmA1, nom, categorie, unite],
    )
  ).rows[0].id;

const niveau = async (client, itemId) => {
  const r = await client.query(
    `select coalesce(current_quantity, 0) as q
       from public.inventory_levels where item_id = $1`,
    [itemId],
  );
  return Number(r.rows[0]?.q ?? 0);
};

const acheter = (client, itemId, { montant, nombre, unite, contenance = null,
  contenant = null, jour = 'current_date', op = null }) =>
  tenter(
    client,
    `select public.record_feed_purchase(
       p_farm_id => $1, p_item_id => $2, p_amount => $3,
       p_incurred_on => ${jour}, p_package_count => $4, p_package_unit => $5,
       p_operation_id => coalesce($6::uuid, gen_random_uuid()),
       p_package_size => $7, p_package_container => $8,
       p_supplier => 'Moulin de Kindia') as r`,
    [ids.farmA1, itemId, montant, nombre, unite, op, contenance, contenant],
  );

const corriger = (client, expenseId, { montant, nombre, unite, contenance = null,
  contenant = null, motif = 'erreur de comptage', op = null }) =>
  tenter(
    client,
    `select public.correct_feed_purchase(
       p_expense_id => $1, p_amount => $2, p_incurred_on => current_date,
       p_package_count => $3, p_package_unit => $4, p_reason => $5,
       p_operation_id => coalesce($6::uuid, gen_random_uuid()),
       p_package_size => $7, p_package_container => $8) as r`,
    [expenseId, montant, nombre, unite, motif, op, contenance, contenant],
  );

const annulerAchat = (client, expenseId, { motif = 'livraison refusée', op = null } = {}) =>
  tenter(
    client,
    `select public.cancel_feed_purchase($1, $2, coalesce($3::uuid, gen_random_uuid())) as r`,
    [expenseId, motif, op],
  );

const mouvement = (client, itemId, type, quantite, extra = {}) =>
  tenter(
    client,
    `insert into public.inventory_movements
       (organization_id, farm_id, item_id, movement_type, quantity,
        occurred_on, notes, destination, is_opening, unit_cost, currency,
        operation_id)
     values ($1, $2, $3, $4, $5, current_date, $6, $7, $8, $9::numeric,
             case when $9::numeric is null then null else 'GNF' end,
             gen_random_uuid())
     returning id, unit_cost`,
    [ids.orgA, ids.farmA1, itemId, type, quantite, extra.notes ?? null,
      extra.destination ?? null, extra.opening ?? false, extra.cost ?? null],
  );

const corrigerMouvement = (client, movementId, quantite, { motif = 'recompté', op = null } = {}) =>
  tenter(
    client,
    `select public.correct_stock_movement($1, $2, $3, coalesce($4::uuid, gen_random_uuid())) as r`,
    [movementId, quantite, motif, op],
  );

const annulerMouvement = (client, movementId, { motif = 'saisie en double', op = null } = {}) =>
  tenter(
    client,
    `select public.cancel_stock_movement($1, $2, coalesce($3::uuid, gen_random_uuid())) as r`,
    [movementId, motif, op],
  );

export async function run(client) {
  const mais = await article(client, 'Sonde maïs');
  const tourteau = await article(client, 'Sonde tourteau');
  const son = await article(client, 'Sonde son de blé');
  const huile = await article(client, 'Sonde huile', 'litre');
  const vaccin = await article(client, 'Sonde vaccin', 'dose', 'health');
  const neuf = await article(client, 'Sonde premix');

  // ===================================================================
  group('ADR-036 : un achat d aliment entre en stock une seule fois');
  // ===================================================================

  let depense;
  let entree;
  await asUser(client, ids.aOperator2, async () => {
    const op = 'a0000000-0000-4000-8000-0000000a0001';
    const achat = await acheter(client, mais, {
      montant: 2500000, nombre: 10, unite: 'kg', contenance: 50, contenant: 'bag', op,
    });
    check('10 sacs de 50 kg : acceptes', achat.ok, raison(achat));
    depense = achat.rows?.[0]?.r?.expense_id;
    entree = achat.rows?.[0]?.r?.movement_id;

    const d = (await client.query(
      `select status, purchase_quantity, conversion_factor, package_container,
              inventory_movement_id, currency from public.expenses where id = $1`,
      [depense],
    )).rows[0];
    expectEqual('la depense est confirmee', d?.status, 'confirmed');
    expectEqual('elle garde 500 kg recus', Number(d?.purchase_quantity), 500);
    expectEqual('et son conditionnement', d?.package_container, 'bag');
    expectEqual('elle designe son entree', d?.inventory_movement_id, entree);

    const m = (await client.query(
      `select movement_type, quantity, unit_cost, currency, expense_id, created_by
         from public.inventory_movements where id = $1`,
      [entree],
    )).rows[0];
    expectEqual('l entree est un achat', m?.movement_type, 'purchase');
    expectEqual('le cout unitaire : 2 500 000 / 500', Number(m?.unit_cost), 5000);
    expectEqual('dans la devise de l organisation', m?.currency, d?.currency);
    expectEqual('l entree designe sa depense', m?.expense_id, depense);
    expectEqual('et son auteur', m?.created_by, ids.aOperator2);
    expectEqual('le stock monte de 500', await niveau(client, mais), 500);

    // DOUBLE CLIC, REPONSE PERDUE : le meme operation_id revient.
    const rejeu = await acheter(client, mais, {
      montant: 2500000, nombre: 10, unite: 'kg', contenance: 50, contenant: 'bag', op,
    });
    expectEqual('le rejeu rend la meme depense', rejeu.rows?.[0]?.r?.expense_id, depense);
    expectEqual('et le stock n a pas double', await niveau(client, mais), 500);
    const entrees = await client.query(
      `select count(*)::int n from public.inventory_movements where expense_id = $1`,
      [depense],
    );
    expectEqual('une seule entree pour cette depense', entrees.rows[0].n, 1);

    const tonne = await acheter(client, mais, { montant: 1500000, nombre: 1.5, unite: 'tonne' });
    check('1,5 tonne dans un article en kg : acceptee', tonne.ok, raison(tonne));
    expectEqual('1 500 kg de plus', await niveau(client, mais), 2000);

    const bidons = await acheter(client, huile, {
      montant: 90000, nombre: 3, unite: 'litre', contenance: 20, contenant: 'can',
    });
    check('3 bidons de 20 L dans un article en litres : acceptes', bidons.ok, raison(bidons));
    expectEqual('60 litres', await niveau(client, huile), 60);

    const absurde = await acheter(client, mais, { montant: 1000, nombre: 5, unite: 'litre' });
    check('des litres dans un article en kg : refuses', refuse(absurde, INVALID), raison(absurde));

    const pasAliment = await acheter(client, vaccin, { montant: 1000, nombre: 5, unite: 'dose' });
    check('un article qui n est pas de l aliment : refuse', refuse(pasAliment, INVALID), raison(pasAliment));

    const demain = await acheter(client, mais, {
      montant: 1000, nombre: 1, unite: 'kg', jour: 'current_date + 1',
    });
    check('une date future : refusee', refuse(demain, INVALID), raison(demain));

    const passe = await acheter(client, son, {
      montant: 200000, nombre: 100, unite: 'kg', jour: 'current_date - 3',
    });
    check('une date passee : acceptee', passe.ok, raison(passe));
    const dates = (await client.query(
      `select occurred_on = current_date - 3 as metier, created_at::date = current_date as saisie
         from public.inventory_movements where id = $1`,
      [passe.rows?.[0]?.r?.movement_id],
    )).rows[0];
    check('l entree garde la date de l achat et l instant de la saisie',
      dates?.metier && dates?.saisie, JSON.stringify(dates));
  });

  // ===================================================================
  group('ADR-036 : le client n ecrit pas l achat lui-meme');
  // ===================================================================

  await asUser(client, ids.aOperator2, async () => {
    const achatDirect = await mouvement(client, mais, 'purchase', 10);
    check('un « Achat » d aliment saisi dans Stocks : refuse', refuse(achatDirect, DENIED), raison(achatDirect));

    const achatVaccin = await mouvement(client, vaccin, 'purchase', 10);
    check('un achat d autre chose que l aliment : toujours permis', achatVaccin.ok, raison(achatVaccin));

    const lienDirect = await tenter(
      client,
      `insert into public.expenses
         (organization_id, farm_id, category, amount, currency, incurred_on,
          purchase_item_id, purchase_quantity, package_count, package_unit,
          conversion_factor, operation_id)
       values ($1, $2, 'feed', 1000, 'GNF', current_date, $3, 1, 1, 'kg', 1, gen_random_uuid())`,
      [ids.orgA, ids.farmA1, mais],
    );
    check('une depense d achat inseree directement : refusee', refuse(lienDirect, DENIED), raison(lienDirect));

    const modifLiee = await tenter(
      client,
      'update public.expenses set amount = 1 where id = $1',
      [depense],
    );
    check('une depense liee modifiee directement : refusee', refuse(modifLiee, DENIED), raison(modifLiee));

    const annulDirecte = await tenter(
      client,
      `update public.expenses set status = 'cancelled' where id = $1`,
      [depense],
    );
    check('une depense liee annulee directement : refusee', refuse(annulDirecte, DENIED), raison(annulDirecte));

    // Rattacher au fournisseur ne touche ni montant ni quantite (ADR-049).
    const fournisseur = (await client.query(
      `insert into public.contacts
         (organization_id, name, is_customer, is_supplier, operation_id)
       values ($1, 'Moulin de Kindia', false, true, gen_random_uuid())
       returning id`,
      [ids.orgA],
    )).rows[0].id;
    const rattache = await tenter(
      client,
      'update public.expenses set contact_id = $2 where id = $1',
      [depense, fournisseur],
    );
    check('une depense liee rattachee a son fournisseur : acceptee', rattache.ok, raison(rattache));
    const rattacheEtMontant = await tenter(
      client,
      'update public.expenses set contact_id = null, amount = 1 where id = $1',
      [depense],
    );
    check('rattacher et changer le montant ensemble : refuse',
      refuse(rattacheEtMontant, DENIED), raison(rattacheEtMontant));

    // UNE ANCIENNE DEPENSE NE DEVIENT PAS UN ACHAT.
    const ancienne = await tenter(
      client,
      'update public.expenses set amount = 4300000 where id = $1',
      [ids.expenseA1],
    );
    check('une ancienne depense d aliment se corrige comme avant', ancienne.ok, raison(ancienne));
    const sansMouvement = await client.query(
      `select count(*)::int n from public.inventory_movements where expense_id = $1`,
      [ids.expenseA1],
    );
    expectEqual('sans produire de mouvement', sansMouvement.rows[0].n, 0);

    const greffe = await tenter(
      client,
      `update public.expenses
          set purchase_item_id = $2, purchase_quantity = 1, package_count = 1,
              package_unit = 'kg', conversion_factor = 1
        where id = $1`,
      [ids.expenseA1, mais],
    );
    check('ni ne recoit apres coup un article et une quantite', refuse(greffe, DENIED), raison(greffe));
  });

  // ===================================================================
  group('ADR-036 : corriger et annuler un achat, depuis Depenses');
  // ===================================================================

  await asUser(client, ids.aOperator2, async () => {
    const baisse = await corriger(client, depense, {
      montant: 2500000, nombre: 9, unite: 'kg', contenance: 50, contenant: 'bag',
    });
    check('500 kg corriges a 450 : acceptes', baisse.ok, raison(baisse));
    const correctif = (await client.query(
      `select movement_type, quantity, corrects_movement_id, expense_id, notes
         from public.inventory_movements where id = $1`,
      [baisse.rows?.[0]?.r?.movement_id],
    )).rows[0];
    expectEqual('un mouvement correctif de 50', `${correctif?.movement_type} ${Number(correctif?.quantity)}`, 'adjustment_out 50');
    expectEqual('lie a l entree d origine', correctif?.corrects_movement_id, entree);
    expectEqual('et a la depense', correctif?.expense_id, depense);
    expectEqual('avec sa justification', correctif?.notes, 'erreur de comptage');
    expectEqual('le stock baisse de 50', await niveau(client, mais), 1950);

    const prix = await corriger(client, depense, {
      montant: 2250000, nombre: 9, unite: 'kg', contenance: 50, contenant: 'bag',
    });
    check('le seul montant corrige : accepte', prix.ok, raison(prix));
    expectEqual('sans mouvement', prix.rows?.[0]?.r?.movement_id, null);
    expectEqual('et sans toucher au stock', await niveau(client, mais), 1950);

    const sansMotif = await corriger(client, depense, {
      montant: 2250000, nombre: 8, unite: 'kg', contenance: 50, contenant: 'bag', motif: '  ',
    });
    check('une correction sans justification : refusee', refuse(sansMotif, INVALID), raison(sansMotif));

    // Un achat deja consomme ne s'annule pas.
    const petit = await acheter(client, tourteau, { montant: 100000, nombre: 100, unite: 'kg' });
    const petiteDepense = petit.rows?.[0]?.r?.expense_id;
    await mouvement(client, tourteau, 'consumption', 60);
    const tropTard = await annulerAchat(client, petiteDepense);
    check('annuler 100 kg dont 60 sont consommes : refuse', refuse(tropTard, VIOLATION), raison(tropTard));
    const statut = await client.query('select status from public.expenses where id = $1', [petiteDepense]);
    expectEqual('et la depense reste confirmee', statut.rows[0].status, 'confirmed');
    const baisseImpossible = await corriger(client, petiteDepense, { montant: 100000, nombre: 30, unite: 'kg' });
    check('ramener l achat sous le consomme : refuse', refuse(baisseImpossible, VIOLATION), raison(baisseImpossible));

    const op = 'a0000000-0000-4000-8000-0000000a0002';
    const annulation = await annulerAchat(client, depense, { op });
    check('annuler un achat disponible : accepte', annulation.ok, raison(annulation));
    const inverse = (await client.query(
      `select movement_type, quantity, reverses_movement_id from public.inventory_movements where id = $1`,
      [annulation.rows?.[0]?.r?.movement_id],
    )).rows[0];
    expectEqual('le mouvement inverse rend l effet net', `${inverse?.movement_type} ${Number(inverse?.quantity)}`, 'adjustment_out 450');
    expectEqual('il designe l entree', inverse?.reverses_movement_id, entree);
    const annulee = (await client.query(
      'select status, cancellation_reason from public.expenses where id = $1', [depense],
    )).rows[0];
    expectEqual('la depense reste, annulee', annulee.status, 'cancelled');
    expectEqual('avec sa raison', annulee.cancellation_reason, 'livraison refusée');
    expectEqual('l entree d origine est conservee',
      (await client.query('select count(*)::int n from public.inventory_movements where id = $1', [entree])).rows[0].n, 1);

    const rejeu = await annulerAchat(client, depense, { op });
    expectEqual('le rejeu rend la meme annulation', rejeu.rows?.[0]?.r?.movement_id, annulation.rows?.[0]?.r?.movement_id);
    const seconde = await annulerAchat(client, depense);
    check('une seconde annulation : refusee', refuse(seconde, INVALID), raison(seconde));
    const corrigerAnnulee = await corriger(client, depense, { montant: 1000, nombre: 1, unite: 'kg' });
    check('corriger une depense annulee : refuse', refuse(corrigerAnnulee, INVALID), raison(corrigerAnnulee));
    expectEqual('le stock a rendu les 450 kg', await niveau(client, mais), 1500);

    const parStocks = await annulerMouvement(client, entree);
    check('une entree venue d une depense ne s annule pas depuis Stocks', refuse(parStocks, INVALID), raison(parStocks));
  });

  // Le journal n'est pas lisible par le gestionnaire : lu hors de son role.
  const trace = await client.query(
    `select count(*)::int n from public.audit_log
      where entity_id = $1 and action = 'update'`,
    [depense],
  );
  check('le prix d avant reste au journal', trace.rows[0].n >= 2, `${trace.rows[0].n} trace(s)`);

  // ===================================================================
  group('ADR-036 : stock initial, motifs et justification');
  // ===================================================================

  let initial;
  await asUser(client, ids.aOperator2, async () => {
    const ouverture = await mouvement(client, neuf, 'adjustment_in', 200, { opening: true });
    check('un stock initial sur un article neuf : accepte', ouverture.ok, raison(ouverture));
    initial = ouverture.rows?.[0]?.id;
    expectEqual('sans cout, le cout reste inconnu, pas zero', ouverture.rows?.[0]?.unit_cost, null);

    const deuxieme = await mouvement(client, neuf, 'adjustment_in', 200, { opening: true });
    check('un second stock initial : refuse', refuse(deuxieme, DUPLICATE), raison(deuxieme));

    const dejaMouvemente = await mouvement(client, ids.itemA1, 'adjustment_in', 10, { opening: true });
    check('un stock initial sur un article deja mouvemente : refuse', refuse(dejaMouvemente, DUPLICATE), raison(dejaMouvemente));

    const sortieInitiale = await mouvement(client, neuf, 'loss', 1, { opening: true, notes: 'x' });
    check('un stock initial qui serait une sortie : refuse', !sortieInitiale.ok, raison(sortieInitiale));

    const hausseNue = await mouvement(client, neuf, 'adjustment_in', 20);
    check('une correction en hausse sans justification : refusee', refuse(hausseNue, VIOLATION), raison(hausseNue));
    const hausse = await mouvement(client, neuf, 'adjustment_in', 20, { notes: 'sac retrouvé', cost: 450 });
    check('avec sa justification : acceptee', hausse.ok, raison(hausse));
    expectEqual('200 + 20', await niveau(client, neuf), 220);

    for (const type of ['loss', 'adjustment_out', 'transfer_out']) {
      const nue = await mouvement(client, neuf, type, 1);
      check(`${type} sans justification : refuse`, refuse(nue, VIOLATION), raison(nue));
    }
    const perte = await mouvement(client, neuf, 'loss', 5, { notes: 'sac moisi' });
    check('une perte justifiee : acceptee', perte.ok, raison(perte));
    const transfert = await mouvement(client, neuf, 'transfer_out', 5, { notes: 'vers la ferme de Dubréka' });
    check('un transfert sortant justifie : accepte', transfert.ok, raison(transfert));

    const destinationPerte = await mouvement(client, neuf, 'loss', 1, { notes: 'x', destination: 'chick' });
    check('une destination sur une perte : refusee', refuse(destinationPerte, VIOLATION), raison(destinationPerte));

    const trop = await mouvement(client, neuf, 'consumption', 1000);
    check('une consommation au-dela du stock : refusee', refuse(trop, VIOLATION), raison(trop));

    const contrePassationDirecte = await tenter(
      client,
      `insert into public.inventory_movements
         (organization_id, farm_id, item_id, movement_type, quantity, occurred_on,
          reverses_movement_id, notes, operation_id)
       values ($1, $2, $3, 'adjustment_out', 200, current_date, $4, 'x', gen_random_uuid())`,
      [ids.orgA, ids.farmA1, neuf, initial],
    );
    check('une annulation inseree directement : refusee', refuse(contrePassationDirecte, DENIED), raison(contrePassationDirecte));
  });

  // ===================================================================
  group('ADR-036 : corriger et annuler un mouvement manuel');
  // ===================================================================

  await asUser(client, ids.aOperator2, async () => {
    const consommePoussins = async () => Number((await client.query(
      `select coalesce(sum(consumed), 0) c
         from public.feed_by_period($1, 'day', current_date, current_date, 'chick')`,
      [ids.farmA1],
    )).rows[0].c);
    const avant = await consommePoussins();

    const conso = await mouvement(client, neuf, 'consumption', 150, { destination: 'chick' });
    check('150 kg donnes aux poussins : acceptes', conso.ok, raison(conso));
    const sortie = conso.rows?.[0]?.id;
    expectEqual('il reste 60', await niveau(client, neuf), 60);

    const op = 'a0000000-0000-4000-8000-0000000a0003';
    const moins = await corrigerMouvement(client, sortie, 100, { op });
    check('la sortie corrigee a 100 : acceptee', moins.ok, raison(moins));
    expectEqual('le correctif rend 50', await niveau(client, neuf), 110);
    const rejeu = await corrigerMouvement(client, sortie, 100, { op });
    expectEqual('le rejeu rend le meme correctif', rejeu.rows?.[0]?.r?.movement_id, moins.rows?.[0]?.r?.movement_id);
    expectEqual('sans rendre deux fois', await niveau(client, neuf), 110);

    // PAR RAPPORT A L EFFET NET, PAS A LA PREMIERE SAISIE.
    const plus = await corrigerMouvement(client, sortie, 120);
    check('puis corrigee a 120 : acceptee', plus.ok, raison(plus));
    expectEqual('le second correctif ne sort que 20', await niveau(client, neuf), 90);
    expectEqual('la consommation des poussins compte 120, a sa date et dans sa destination',
      (await consommePoussins()) - avant, 120);

    const pareil = await corrigerMouvement(client, sortie, 120);
    expectEqual('une correction sans difference n ecrit rien', pareil.rows?.[0]?.r?.movement_id, null);

    const sansMotif = await corrigerMouvement(client, sortie, 110, { motif: '' });
    check('une correction sans justification : refusee', refuse(sansMotif, INVALID), raison(sansMotif));

    const correctifId = plus.rows?.[0]?.r?.movement_id;
    const correctionDeCorrection = await corrigerMouvement(client, correctifId, 5);
    check('corriger une correction : refuse', refuse(correctionDeCorrection, INVALID), raison(correctionDeCorrection));

    const annulation = await annulerMouvement(client, sortie);
    check('annuler la sortie : accepte', annulation.ok, raison(annulation));
    expectEqual('l annulation rend l effet net, 120', await niveau(client, neuf), 210);
    expectEqual('et la consommation des poussins revient a zero', (await consommePoussins()) - avant, 0);
    const original = await client.query(
      'select count(*)::int n from public.inventory_movements where id = $1', [sortie],
    );
    expectEqual('la sortie d origine est conservee', original.rows[0].n, 1);

    const seconde = await annulerMouvement(client, sortie);
    check('une seconde annulation : refusee', refuse(seconde, INVALID), raison(seconde));
    const corrigerAnnule = await corrigerMouvement(client, sortie, 10);
    check('corriger un mouvement annule : refuse', refuse(corrigerAnnule, INVALID), raison(corrigerAnnule));

    // Annuler le stock initial ne rouvre pas le droit d'en faire un.
    const annulInitial = await annulerMouvement(client, initial);
    check('annuler le stock initial : accepte', annulInitial.ok, raison(annulInitial));
    const encore = await mouvement(client, neuf, 'adjustment_in', 50, { opening: true });
    check('puis en refaire un : refuse', refuse(encore, DUPLICATE), raison(encore));
  });

  // ===================================================================
  group('ADR-036 : droits et perimetre');
  // ===================================================================

  const autre = (await client.query(
    `select id from public.inventory_movements where item_id = $1 and corrects_movement_id is null
        and reverses_movement_id is null and movement_type = 'loss' limit 1`,
    [neuf],
  )).rows[0].id;

  await asUser(client, ids.aManager, async () => {
    const achat = await acheter(client, son, { montant: 1000, nombre: 1, unite: 'kg' });
    check('le responsable sans bloc Depenses : achat refuse', refuse(achat, DENIED), raison(achat));
    const annul = await annulerMouvement(client, autre);
    check('le responsable sans bloc Stocks : annulation refusee', refuse(annul, DENIED), raison(annul));
  });

  await asUser(client, ids.bManager, async () => {
    const achat = await acheter(client, son, { montant: 1000, nombre: 1, unite: 'kg' });
    check('une autre organisation : achat refuse', refuse(achat, DENIED), raison(achat));
    const corr = await corrigerMouvement(client, autre, 1);
    check('une autre organisation : correction refusee', refuse(corr, DENIED), raison(corr));
  });

  // ===================================================================
  group('ADR-036 : un nom d article par ferme');
  // ===================================================================

  await asUser(client, ids.aOperator2, async () => {
    const doublon = await tenter(
      client,
      `insert into public.inventory_items
         (organization_id, farm_id, name, category, unit, livestock_category)
       values ($1, $2, '  sonde   MAÏS ', 'feed', 'kg', 'layer')`,
      [ids.orgA, ids.farmA1],
    );
    check('le meme nom, a la casse et aux espaces pres : refuse', refuse(doublon, DUPLICATE), raison(doublon));

  });

  // La ferme A2 n'est pas dans le perimetre de ce gestionnaire : l'unicite
  // se verifie sans lui.
  const ailleurs = await tenter(
    client,
    `insert into public.inventory_items
       (organization_id, farm_id, name, category, unit, livestock_category)
     values ($1, $2, 'Sonde maïs', 'feed', 'kg', 'layer')`,
    [ids.orgA, ids.farmA2],
  );
  check('le meme nom dans une autre ferme : accepte', ailleurs.ok, raison(ailleurs));
}
