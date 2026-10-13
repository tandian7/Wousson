// La cloture mensuelle (ADR-016).
//
// CE QUE CES TESTS FIGENT, en deux moities qui se repondent :
//
//   1. TANT QUE LE MOIS EST OUVERT, le gestionnaire corrige et annule ses
//      ecritures, confirmees comprises. C'est l'inverse de ce que la base
//      faisait : `status = 'draft'` figeait une ligne des sa confirmation.
//   2. UNE FOIS LE MOIS CLOS, plus rien n'y entre, ni saisie, ni
//      correction, ni deplacement d'une date vers lui, et sur les SIX
//      tables datees, pas seulement les trois financieres. Verrouiller la
//      finance en laissant la collecte ouverte ferait bouger le cout par
//      alveole d'un mois deja valide.
//
// LE VERROU EST SERVEUR. Ces tests l'attaquent par SQL direct, sans
// passer par un ecran : c'est le seul chemin qui prouve quelque chose.

import { asUser, check, expectEqual, group } from './harness.mjs';
import { ids } from './fixtures.mjs';

const DENIED = '42501';
const REFUSED = '22023';
const BROKEN_RULE = '23514';

/** Ferme dediee : rien d'autre n'y ecrit, ses mois sont a nous. */
const FARM = 'a0000000-0000-4000-8000-0000000000fc';
/** Seconde ferme, pour la regle d'ordre : elle porte un mois plus ancien. */
const FARM_ORDRE = 'a0000000-0000-4000-8000-0000000000fd';
const ITEM = 'a0000000-0000-4000-8000-0000000000dc';
const EXPENSE_REVERSED = 'a0000000-0000-4000-8000-0000000000e9';

/** Le mois qu'on cloture, et ses voisins. Tous revolus. */
const CIBLE = `date_trunc('month', current_date - interval '3 months')::date`;
const SUIVANT = `date_trunc('month', current_date - interval '2 months')::date`;
const ANCIEN = `date_trunc('month', current_date - interval '5 months')::date`;

/** Un jour dans le mois donne, decale de `n` jours. */
const jour = (mois, n = 0) => `(${mois} + ${n})`;

/**
 * Execute puis ANNULE. Les tests partagent une transaction unique : une
 * ecriture laissee derriere fausserait un fichier voisin.
 */
async function essai(client, sql, params = []) {
  await client.query('savepoint essai');
  try {
    const result = await client.query(sql, params);
    return { ok: true, rowCount: result.rowCount, rows: result.rows };
  } catch (error) {
    return { ok: false, code: error.code, message: error.message };
  } finally {
    await client.query('rollback to savepoint essai');
    await client.query('release savepoint essai');
  }
}

/** Comme `essai`, mais l'ecriture reste : le mois clos doit le rester. */
async function acquis(client, sql, params = []) {
  await client.query('savepoint acquis');
  try {
    const result = await client.query(sql, params);
    await client.query('release savepoint acquis');
    return { ok: true, rows: result.rows };
  } catch (error) {
    await client.query('rollback to savepoint acquis');
    await client.query('release savepoint acquis');
    return { ok: false, code: error.code, message: error.message };
  }
}

const cloturer = (client, farm, mois, note = null) =>
  essai(client, `select public.close_period($1, ${mois}, $2) as v`, [
    farm,
    note,
  ]);

async function preparer(client) {
  await client.query(
    `insert into public.farms (id, organization_id, name) values
       ($1, $3, 'Ferme de cloture'),
       ($2, $3, 'Ferme d ordre')`,
    [FARM, FARM_ORDRE, ids.orgA],
  );

  // Les gestionnaires voient toute ferme a laquelle ils sont
  // rattaches ; le responsable voit toute son organisation sans cela.
  for (const farm of [FARM, FARM_ORDRE]) {
    for (const userId of [ids.aOperator, ids.aOperator2]) {
      await client.query(
        `insert into public.farm_members (organization_id, farm_id, user_id)
         values ($1, $2, $3)`,
        [ids.orgA, farm, userId],
      );
    }
  }

  await client.query(
    `insert into public.inventory_items
       (id, organization_id, farm_id, name, category, unit,
        livestock_category)
     values ($1, $2, $3, 'Aliment ponte', 'feed', 'kg', 'layer')`,
    [ITEM, ids.orgA, FARM],
  );

  // Une ecriture par table dans le mois cible : le mois doit avoir un
  // contenu, sans quoi le fermer ne prouve rien.
  await client.query(
    `insert into public.egg_collections
       (organization_id, farm_id, collection_date, trays, units,
        operation_id)
     values ($1, $2, ${jour(CIBLE, 3)}, 20, 5, gen_random_uuid())`,
    [ids.orgA, FARM],
  );

  await client.query(
    `insert into public.expenses
       (organization_id, farm_id, category, amount, currency, status,
        incurred_on, operation_id)
     values ($1, $2, 'feed', 750000, 'GNF', 'confirmed',
             ${jour(CIBLE, 4)}, gen_random_uuid())`,
    [ids.orgA, FARM],
  );

  // La ferme d'ordre porte un mois PLUS ANCIEN, et lui seul le distingue.
  await client.query(
    `insert into public.expenses
       (organization_id, farm_id, category, amount, currency, status,
        incurred_on, operation_id)
     values
       ($1, $2, 'other', 10000, 'GNF', 'confirmed', ${jour(ANCIEN, 2)},
        gen_random_uuid()),
       ($1, $2, 'other', 20000, 'GNF', 'confirmed', ${jour(CIBLE, 2)},
        gen_random_uuid())`,
    [ids.orgA, FARM_ORDRE],
  );

  // Une contre-passee, sur la ferme A1 dont aucun mois n'est clos : elle
  // sert a prouver que le statut garde une seule prise.
  await client.query(
    `insert into public.expenses
       (id, organization_id, farm_id, category, amount, currency, status,
        incurred_on, operation_id)
     values ($1, $2, $3, 'other', 50000, 'GNF', 'reversed', current_date,
             gen_random_uuid())`,
    [EXPENSE_REVERSED, ids.orgA, ids.farmA1],
  );
}

export async function run(client) {
  await preparer(client);

  // ===================================================================
  group('Le mois ouvert se corrige');
  // ===================================================================

  await asUser(client, ids.aOperator, async () => {
    // LE COEUR DE L'ADR-016. Cette ligne renvoyait 0 : `expenses_update`
    // exigeait `status = 'draft'`, donc une depense confirmee etait morte.
    const correction = await essai(
      client,
      `update public.expenses set amount = 999 where id = $1`,
      [ids.expenseConfirmed],
    );
    expectEqual(
      'une depense confirmee se corrige tant que son mois est ouvert',
      correction.rowCount,
      1,
    );

    const annulation = await essai(
      client,
      `update public.expenses set status = 'cancelled' where id = $1`,
      [ids.expenseConfirmed],
    );
    expectEqual(
      'une depense confirmee s annule tant que son mois est ouvert',
      annulation.rowCount,
      1,
    );

    // « SUPPRIMER » RESTE INTERDIT, et c'est la difference que l'ADR-016
    // assume : l'annulation sort la ligne des totaux, elle ne l'efface pas.
    const suppression = await essai(
      client,
      `delete from public.expenses where id = $1`,
      [ids.expenseConfirmed],
    );
    expectEqual(
      'une depense ne se supprime toujours pas',
      suppression.rowCount,
      0,
    );

    // La seule prise qui reste au statut : une contre-passee a une
    // contrepartie qui la designe.
    const contrePassee = await essai(
      client,
      `update public.expenses set amount = 1 where id = $1`,
      [EXPENSE_REVERSED],
    );
    expectEqual(
      'une depense contre-passee reste immuable',
      contrePassee.rowCount,
      0,
    );
  });

  // ===================================================================
  group('Une vente ne descend pas sous ce qu elle a encaisse');
  // ===================================================================

  // La vente des fixtures porte 3 840 000 et un reglement de 2 000 000.
  await asUser(client, ids.aOperator, async () => {
    const baisseLegere = await essai(
      client,
      `update public.sales set unit_price = 25000 where id = $1`,
      [ids.saleA1],
    );
    expectEqual(
      'une correction qui laisse la vente au-dessus des reglements passe',
      baisseLegere.rowCount,
      1,
    );

    const baisseExcessive = await essai(
      client,
      `update public.sales set unit_price = 1000 where id = $1`,
      [ids.saleA1],
    );
    check(
      'une correction qui passe sous le total encaisse est refusee',
      !baisseExcessive.ok && baisseExcessive.code === BROKEN_RULE,
      `obtenu ${baisseExcessive.code ?? 'acceptee'}`,
    );

    const sortie = await essai(
      client,
      `update public.sales set status = 'cancelled' where id = $1`,
      [ids.saleA1],
    );
    check(
      'annuler une vente deja encaissee est refuse',
      !sortie.ok && sortie.code === BROKEN_RULE,
      `obtenu ${sortie.code ?? 'acceptee'}`,
    );
  });

  // ===================================================================
  group('Qui prononce la cloture');
  // ===================================================================

  for (const [role, userId] of [
    ['le gestionnaire', ids.aOperator],
    ['le second gestionnaire', ids.aOperator2],
  ]) {
    const refus = await asUser(client, userId, () =>
      cloturer(client, FARM, CIBLE),
    );
    check(
      `${role} ne cloture pas`,
      !refus.ok && refus.code === DENIED,
      `obtenu ${refus.code ?? 'accepte'}`,
    );
  }

  const etranger = await asUser(client, ids.bManager, () =>
    cloturer(client, FARM, CIBLE),
  );
  check(
    'un responsable d une autre organisation ne cloture pas cette ferme',
    !etranger.ok && etranger.code === DENIED,
    `obtenu ${etranger.code ?? 'accepte'}`,
  );

  // ===================================================================
  group('Ce qui empeche de clore');
  // ===================================================================

  await asUser(client, ids.aManager, async () => {
    // LE MOIS EN COURS N'EST PAS REVOLU. Sans cette garde, un responsable
    // qui cloture le 2 du mois le tue pour de bon : il n'y a pas de
    // reouverture.
    const enCours = await cloturer(
      client,
      FARM,
      `date_trunc('month', current_date)::date`,
    );
    check(
      'le mois en cours ne se cloture pas',
      !enCours.ok && enCours.code === REFUSED,
      `obtenu ${enCours.code ?? 'accepte'}`,
    );

    const aVenir = await cloturer(
      client,
      FARM,
      `date_trunc('month', current_date + interval '1 month')::date`,
    );
    check(
      'un mois a venir ne se cloture pas',
      !aVenir.ok && aVenir.code === REFUSED,
      `obtenu ${aVenir.code ?? 'accepte'}`,
    );

    // DANS L'ORDRE. Clore le mois cible en laissant un mois plus ancien
    // ouvert produirait un verrou en gruyere.
    const desordre = await cloturer(client, FARM_ORDRE, CIBLE);
    check(
      'un mois anterieur ouvert et porteur de donnees bloque la cloture',
      !desordre.ok && desordre.code === REFUSED,
      `obtenu ${desordre.code ?? 'accepte'}`,
    );
    check(
      'le refus nomme le mois a clore en premier',
      // Le message porte ses accents et son apostrophe typographique
      // depuis `20260921100001_les_messages_du_serveur_parlent_francais`.
      (desordre.message ?? '').includes('clôturez d’abord'),
      desordre.message ?? '',
    );
  });

  // ===================================================================
  group('La cloture est prononcee, et elle tient');
  // ===================================================================

  const close = await asUser(client, ids.aManager, () =>
    acquis(client, `select public.close_period($1, ${CIBLE}, $2) as v`, [
      FARM,
      'bilan arrete',
    ]),
  );
  check(
    'le responsable cloture un mois revolu',
    close.ok,
    `code ${close.code} ${close.message ?? ''}`,
  );
  expectEqual(
    'la cloture rend already_closed a faux la premiere fois',
    close.ok ? close.rows[0].v.already_closed : null,
    false,
  );

  // IDEMPOTENTE. Deux appareils qui cloturent le meme mois obtiennent la
  // meme reponse, et la seconde n'est pas une erreur.
  const rejeu = await asUser(client, ids.aManager, () =>
    acquis(client, `select public.close_period($1, ${CIBLE}) as v`, [FARM]),
  );
  check(
    'une seconde cloture du meme mois n est pas une erreur',
    rejeu.ok,
    `code ${rejeu.code}`,
  );
  expectEqual(
    'la seconde cloture se declare deja faite',
    rejeu.ok ? rejeu.rows[0].v.already_closed : null,
    true,
  );

  const lignes = await client.query(
    `select count(*)::int as n from public.period_closures
      where farm_id = $1 and period_month = ${CIBLE}`,
    [FARM],
  );
  expectEqual('le rejeu ne cree pas de seconde ligne', lignes.rows[0].n, 1);

  // ===================================================================
  group('Un mois clos est ferme aux six tables datees');
  // ===================================================================

  // Ces insertions passent par le role de session, qui contourne RLS :
  // ce qui les refuse est le declencheur, et lui seul.
  const saisies = [
    [
      'une collecte',
      `insert into public.egg_collections
         (organization_id, farm_id, collection_date, trays, units,
          operation_id)
       values ($1, $2, ${jour(CIBLE, 20)}, 12, 0, gen_random_uuid())`,
    ],
    [
      'un evenement de cheptel',
      `insert into public.livestock_events
         (organization_id, farm_id, category, event_type, quantity, occurred_on,
          operation_id)
       values ($1, $2, 'layer', 'arrival', 100, ${jour(CIBLE, 20)},
               gen_random_uuid())`,
    ],
    [
      'un mouvement de stock',
      `insert into public.inventory_movements
         (organization_id, farm_id, item_id, movement_type, quantity,
          occurred_on, unit_cost, currency, notes, operation_id)
       values ($1, $2, '${ITEM}', 'transfer_in', 50, ${jour(CIBLE, 20)},
               8000, 'GNF', 'sonde', gen_random_uuid())`,
    ],
    [
      'une depense',
      `insert into public.expenses
         (organization_id, farm_id, category, amount, currency,
          incurred_on, operation_id)
       values ($1, $2, 'other', 5000, 'GNF', ${jour(CIBLE, 20)},
               gen_random_uuid())`,
    ],
    [
      'une vente',
      `insert into public.sales
         (organization_id, farm_id, sale_type, quantity, unit, unit_price,
          currency, occurred_on, operation_id)
       values ($1, $2, 'eggs', 10, 'alveole', 30000, 'GNF',
               ${jour(CIBLE, 20)}, gen_random_uuid())`,
    ],
  ];

  for (const [libelle, sql] of saisies) {
    const refus = await essai(client, sql, [ids.orgA, FARM]);
    check(
      `${libelle} datee du mois clos est refusee`,
      !refus.ok && refus.code === REFUSED,
      `obtenu ${refus.code ?? 'acceptee'}`,
    );
  }

  // Le paiement ne porte pas de ferme : la sienne se lit sur sa vente.
  // Une vente du mois OUVERT, reglee dans le mois CLOS, doit etre refusee
  // c'est la date du reglement qui compte.
  const venteOuverte = await client.query(
    `insert into public.sales
       (organization_id, farm_id, sale_type, quantity, unit, unit_price,
        currency, status, occurred_on, operation_id)
     values ($1, $2, 'eggs', 10, 'alveole', 30000, 'GNF', 'confirmed',
             ${jour(SUIVANT, 3)}, gen_random_uuid())
     returning id`,
    [ids.orgA, FARM],
  );
  const venteId = venteOuverte.rows[0].id;

  const reglementClos = await essai(
    client,
    `insert into public.payments
       (organization_id, sale_id, amount, currency, method, paid_on,
        operation_id)
     values ($1, $2, 1000, 'GNF', 'cash', ${jour(CIBLE, 20)},
             gen_random_uuid())`,
    [ids.orgA, venteId],
  );
  check(
    'un reglement date du mois clos est refuse',
    !reglementClos.ok && reglementClos.code === REFUSED,
    `obtenu ${reglementClos.code ?? 'accepte'}`,
  );

  // ===================================================================
  group('Un mois clos ne se corrige ni ne s alimente par deplacement');
  // ===================================================================

  const depenseClose = await client.query(
    `select id from public.expenses
      where farm_id = $1 and incurred_on = ${jour(CIBLE, 4)}`,
    [FARM],
  );

  const correctionClose = await essai(
    client,
    `update public.expenses set amount = 1 where id = $1`,
    [depenseClose.rows[0].id],
  );
  check(
    'une ecriture du mois clos ne se corrige plus',
    !correctionClose.ok && correctionClose.code === REFUSED,
    `obtenu ${correctionClose.code ?? 'acceptee'}`,
  );

  // ELLE NE S EVADE PAS NON PLUS. Sans le controle de l'ancienne ligne,
  // il suffirait de la redater vers un mois ouvert pour la reprendre.
  const evasion = await essai(
    client,
    `update public.expenses set incurred_on = ${jour(SUIVANT, 1)}
      where id = $1`,
    [depenseClose.rows[0].id],
  );
  check(
    'une ecriture du mois clos ne se redate pas vers un mois ouvert',
    !evasion.ok && evasion.code === REFUSED,
    `obtenu ${evasion.code ?? 'acceptee'}`,
  );

  const depenseOuverte = await client.query(
    `insert into public.expenses
       (organization_id, farm_id, category, amount, currency, incurred_on,
        operation_id)
     values ($1, $2, 'other', 3000, 'GNF', ${jour(SUIVANT, 5)},
             gen_random_uuid())
     returning id`,
    [ids.orgA, FARM],
  );

  const intrusion = await essai(
    client,
    `update public.expenses set incurred_on = ${jour(CIBLE, 25)}
      where id = $1`,
    [depenseOuverte.rows[0].id],
  );
  check(
    'une ecriture d un mois ouvert ne se redate pas vers le mois clos',
    !intrusion.ok && intrusion.code === REFUSED,
    `obtenu ${intrusion.code ?? 'acceptee'}`,
  );

  // ===================================================================
  group('Le mois suivant reste ouvert');
  // ===================================================================

  const suite = await essai(
    client,
    `insert into public.egg_collections
       (organization_id, farm_id, collection_date, trays, units,
        operation_id)
     values ($1, $2, ${jour(SUIVANT, 8)}, 14, 2, gen_random_uuid())`,
    [ids.orgA, FARM],
  );
  check(
    'le mois suivant accepte une saisie',
    suite.ok,
    `obtenu ${suite.code}`,
  );

  const correctionOuverte = await essai(
    client,
    `update public.expenses set amount = 4000 where id = $1`,
    [depenseOuverte.rows[0].id],
  );
  expectEqual(
    'une ecriture du mois suivant se corrige encore',
    correctionOuverte.rowCount,
    1,
  );

  // Une ferme voisine n'est pas concernee : la cloture est prononcee
  // ferme par ferme.
  const voisine = await essai(
    client,
    `insert into public.expenses
       (organization_id, farm_id, category, amount, currency, incurred_on,
        operation_id)
     values ($1, $2, 'other', 1500, 'GNF', ${jour(CIBLE, 20)},
             gen_random_uuid())`,
    [ids.orgA, FARM_ORDRE],
  );
  check(
    'le meme mois reste ouvert sur une ferme non cloturee',
    voisine.ok,
    `obtenu ${voisine.code}`,
  );

  // ===================================================================
  group('Qui lit les mois clos');
  // ===================================================================

  for (const [role, userId] of [
    ['le responsable', ids.aManager],
    ['le gestionnaire', ids.aOperator],
    // Le second gestionnaire est concerne par le verrou : son ecran doit le lui
    // dire avant que le serveur ne refuse.
    ['le second gestionnaire', ids.aOperator2],
  ]) {
    const lecture = await asUser(client, userId, () =>
      essai(
        client,
        `select 1 from public.period_closures where farm_id = $1`,
        [FARM],
      ),
    );
    expectEqual(`${role} lit les mois clos de sa ferme`, lecture.rowCount, 1);
  }

  const fuite = await asUser(client, ids.bManager, () =>
    essai(client, `select 1 from public.period_closures where farm_id = $1`, [
      FARM,
    ]),
  );
  expectEqual(
    'une organisation voisine ne voit pas les cloture d une autre',
    fuite.rowCount,
    0,
  );

  // Aucune policy d'ecriture : la fonction est le seul chemin.
  const ecritureDirecte = await asUser(client, ids.aManager, () =>
    essai(
      client,
      `insert into public.period_closures
         (organization_id, farm_id, period_month)
       values ($1, $2, ${SUIVANT})`,
      [ids.orgA, FARM],
    ),
  );
  check(
    'un responsable ne cloture pas par insertion directe',
    !ecritureDirecte.ok && ecritureDirecte.code === DENIED,
    `obtenu ${ecritureDirecte.code ?? 'acceptee'}`,
  );

  const levee = await asUser(client, ids.aManager, () =>
    essai(client, `delete from public.period_closures where farm_id = $1`, [
      FARM,
    ]),
  );
  expectEqual(
    'une cloture ne se leve pas : aucune reouverture',
    levee.ok ? levee.rowCount : 0,
    0,
  );
}
