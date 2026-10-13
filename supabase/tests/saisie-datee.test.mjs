// La saisie datee : le passe est ouvert, demain est ferme.
//
// CE QUE CES TESTS FIGENT : aucune date passee n'est refusee, sur aucune
// des six tables datees, par aucun chemin, et une date future l'est,
// toujours, y compris par un appel direct a l'API.
//
// LA FENETRE DE SAISIE A DISPARU (ADR-015). Elle refusait le cahier
// veritable d'une ferme qui arrive aussi surement que le souvenir
// approximatif : une base ne voit qu'une date. Ces tests verifient qu'il
// n'en reste rien, et qu'une reprise de dix ans passe.
//
// DEMAIN RESTE FERME, ET C'EST LA SEULE BORNE. Une vente datee de demain
// fait apparaitre dans le selecteur de periode un mois qui n'a pas
// commence. La regle ne vivait que dans le calendrier ; un appel direct
// posait une collecte en 2030.

import { asUser, check, group } from './harness.mjs';
import { ids } from './fixtures.mjs';

const DATE_FUTURE = '22023';

/** Tente une ecriture. Rend `null` si elle passe, le code SQL sinon. */
async function tenter(client, sql, params) {
  try {
    await client.query('savepoint essai');
    await client.query(sql, params);
    await client.query('release savepoint essai');
    return null;
  } catch (error) {
    await client.query('rollback to savepoint essai');
    return error.code ?? 'inconnu';
  }
}

/** Une date exprimee en jours revolus depuis aujourd'hui. */
const ilYA = (jours) => `current_date - ${jours}`;

/** Une date a venir, en jours. */
const dans = (jours) => `current_date + ${jours}`;

export async function run(client) {
  // ===================================================================
  group('Le passe n a plus de borne');
  // ===================================================================

  // LES DATES SONT DISTINCTES A DESSEIN : une collecte est unique par
  // ferme et par jour. Un doublon ferait echouer l'insertion pour une
  // raison qui n'a rien a voir avec la date.
  for (const [libelle, jours] of [
    ['aujourd hui', 0],
    ['la semaine derniere', 6],
    ['il y a trois mois et un jour', 92],
    ['il y a un an', 365],
    ['il y a dix ans', 3650],
    ['il y a vingt ans', 7300],
  ]) {
    const code = await tenter(
      client,
      `insert into public.egg_collections
         (organization_id, farm_id, collection_date, trays, units,
          operation_id, created_by)
       values ($1, $2, ${ilYA(jours)}, 10, 0, gen_random_uuid(), $3)`,
      [ids.orgA, ids.farmA1, ids.aOperator2],
    );
    check(`${libelle} : acceptee`, code === null, `obtenu ${code}`);
  }

  // TROIS MOIS ETAIT LE DEFAUT SUPPRIME. Ce cas le nomme : si une fenetre
  // revenait, une migration rejouee, un declencheur ressuscite,
  // c'est ici qu'elle se verrait.
  const troisMois = await tenter(
    client,
    `insert into public.egg_collections
       (organization_id, farm_id, collection_date, trays, units,
        operation_id, created_by)
     values ($1, $2, ${ilYA(200)}, 10, 0, gen_random_uuid(), $3)`,
    [ids.orgA, ids.farmA2, ids.aOperator2],
  );
  check(
    'une reprise de cahier ne bute plus sur trois mois',
    troisMois === null,
    `obtenu ${troisMois}`,
  );

  // ===================================================================
  group('Demain est refuse, sur les six tables datees');
  // ===================================================================

  // C'EST LA SEULE REGLE QUI RESTE, et elle vaut pour toute ecriture
  // datee : collecte, cheptel, stock, depense, vente, encaissement. Elle
  // ne vivait qu'a l'ecran, dans le `lastDate` de chaque calendrier.
  const ecritures = [
    [
      'une collecte',
      [ids.orgA, ids.farmA2, ids.aOperator2],
      `insert into public.egg_collections
         (organization_id, farm_id, collection_date, trays, units,
          operation_id, created_by)
       values ($1, $2, DATE_DU_JOUR, 10, 0, gen_random_uuid(), $3)`,
    ],
    [
      'une depense',
      [ids.orgA, ids.farmA1, ids.aOperator2],
      `insert into public.expenses
         (organization_id, farm_id, category, amount, currency, incurred_on,
          operation_id, created_by)
       values ($1, $2, 'feed', 50000, 'GNF', DATE_DU_JOUR,
               gen_random_uuid(), $3)`,
    ],
    [
      'une vente',
      [ids.orgA, ids.farmA1],
      `insert into public.sales
         (organization_id, farm_id, sale_type, quantity, unit, unit_price,
          currency, status, occurred_on, operation_id)
       values ($1, $2, 'eggs', 10, 'alveole', 30000, 'GNF', 'draft',
               DATE_DU_JOUR, gen_random_uuid())`,
    ],
    [
      'un mouvement de stock',
      [ids.orgA, ids.farmA1, ids.aOperator2, ids.itemA1],
      `insert into public.inventory_movements
         (organization_id, farm_id, item_id, movement_type, quantity,
          occurred_on, notes, operation_id, created_by)
       values ($1, $2, $4, 'transfer_in', 10, DATE_DU_JOUR,
               'sonde', gen_random_uuid(), $3)`,
    ],
    [
      'un evenement de cheptel',
      [ids.orgA, ids.farmA1, ids.aOperator2],
      `insert into public.livestock_events
         (organization_id, farm_id, category, event_type, quantity, occurred_on,
          operation_id, created_by)
       values ($1, $2, 'layer', 'mortality', 1, DATE_DU_JOUR,
               gen_random_uuid(), $3)`,
    ],
  ];

  for (const [libelle, parametres, sql] of ecritures) {
    const demain = await tenter(
      client,
      sql.replace('DATE_DU_JOUR', dans(1)),
      parametres,
    );
    check(
      `${libelle} datee de demain : refusee`,
      demain === DATE_FUTURE,
      `obtenu ${demain ?? 'accepte'}`,
    );

    // LE REFUS PORTE BIEN SUR LA DATE : la meme ligne passe une fois
    // ramenee dans le passe. Sans ce cas, un refus constant, une
    // colonne mal nommee, une contrainte oubliee, passerait pour une
    // regle qui marche.
    const ancienne = await tenter(
      client,
      sql.replace('DATE_DU_JOUR', ilYA(500)),
      parametres,
    );
    check(
      `${libelle} datee de l an dernier : acceptee`,
      ancienne === null,
      `obtenu ${ancienne}`,
    );
  }

  // Un encaissement se rattache a une vente : il se teste a part.
  const venteReglee = await client.query(
    `insert into public.sales
       (organization_id, farm_id, sale_type, quantity, unit, unit_price,
        currency, status, occurred_on, operation_id)
     values ($1, $2, 'eggs', 10, 'alveole', 30000, 'GNF', 'confirmed',
             ${ilYA(600)}, gen_random_uuid())
     returning id`,
    [ids.orgA, ids.farmA1],
  );
  const venteRegleeId = venteReglee.rows[0].id;

  const encaissementFutur = await tenter(
    client,
    `insert into public.payments
       (organization_id, sale_id, amount, currency, method, paid_on,
        operation_id)
     values ($1, $2, 1000, 'GNF', 'cash', ${dans(1)}, gen_random_uuid())`,
    [ids.orgA, venteRegleeId],
  );
  check(
    'un encaissement date de demain : refuse',
    encaissementFutur === DATE_FUTURE,
    `obtenu ${encaissementFutur ?? 'accepte'}`,
  );

  const encaissementAncien = await tenter(
    client,
    `insert into public.payments
       (organization_id, sale_id, amount, currency, method, paid_on,
        operation_id)
     values ($1, $2, 1000, 'GNF', 'cash', ${ilYA(590)}, gen_random_uuid())`,
    [ids.orgA, venteRegleeId],
  );
  check(
    'un encaissement de l an dernier : accepte',
    encaissementAncien === null,
    `obtenu ${encaissementAncien}`,
  );

  // ===================================================================
  group('Une correction qui ne touche pas la date reste possible');
  // ===================================================================

  // SANS CE CAS, une ligne datee de demain, posee avant ce declencheur,
  // quand rien ne l'arretait, deviendrait immodifiable : plus moyen de
  // la confirmer, de la solder, ni de corriger le nom du client.
  const vieilleVente = await client.query(
    `insert into public.sales
       (organization_id, farm_id, sale_type, quantity, unit, unit_price,
        currency, status, occurred_on, operation_id)
     values ($1, $2, 'eggs', 10, 'alveole', 30000, 'GNF', 'draft',
             ${ilYA(4000)}, gen_random_uuid())
     returning id`,
    [ids.orgA, ids.farmA1],
  );
  const venteId = vieilleVente.rows[0].id;

  const sansToucherLaDate = await tenter(
    client,
    "update public.sales set customer_name = 'Fatoumata' where id = $1",
    [venteId],
  );
  check(
    'le nom du client se corrige encore',
    sansToucherLaDate === null,
    `obtenu ${sansToucherLaDate}`,
  );

  const enReculantLaDate = await tenter(
    client,
    `update public.sales set occurred_on = ${ilYA(4001)} where id = $1`,
    [venteId],
  );
  check(
    'la reculer davantage est accepte',
    enReculantLaDate === null,
    `obtenu ${enReculantLaDate}`,
  );

  const enLaDeplacantDemain = await tenter(
    client,
    `update public.sales set occurred_on = ${dans(1)} where id = $1`,
    [venteId],
  );
  check(
    'la deplacer a demain est refuse',
    enLaDeplacantDemain === DATE_FUTURE,
    `obtenu ${enLaDeplacantDemain ?? 'accepte'}`,
  );

  // ===================================================================
  group('La regle ne depend ni de l organisation ni de l appelant');
  // ===================================================================

  // Il n'y a plus de reglage a interroger, donc plus d'organisation dont
  // la valeur pourrait diverger de celle de la voisine.
  const chezB = await tenter(
    client,
    `insert into public.sales
       (organization_id, farm_id, sale_type, quantity, unit, unit_price,
        currency, status, occurred_on, operation_id)
     values ($1, $2, 'eggs', 10, 'alveole', 30000, 'GNF', 'draft',
             ${dans(1)}, gen_random_uuid())`,
    [ids.orgB, ids.farmB1],
  );
  check(
    'l organisation voisine ne date pas non plus de demain',
    chezB === DATE_FUTURE,
    `obtenu ${chezB ?? 'accepte'}`,
  );

  // LE VRAI CHEMIN DU CLIENT. Les insertions precedentes passent par le
  // role de la suite ; celle-ci passe par un gestionnaire, avec ses policies.
  const parLeGestionnaire = await asUser(client, ids.aOperator2, () =>
    tenter(
      client,
      `insert into public.egg_collections
         (organization_id, farm_id, collection_date, trays, units,
          operation_id, created_by)
       values ($1, $2, ${dans(2)}, 10, 0, gen_random_uuid(), $3)`,
      [ids.orgA, ids.farmA1, ids.aOperator2],
    ),
  );
  check(
    'un gestionnaire ne date pas de demain, meme en appelant l API',
    parLeGestionnaire === DATE_FUTURE,
    `obtenu ${parLeGestionnaire ?? 'accepte'}`,
  );

  const rattrapageParLeGestionnaire = await asUser(client, ids.aOperator2, () =>
    tenter(
      client,
      `insert into public.egg_collections
         (organization_id, farm_id, collection_date, trays, units,
          operation_id, created_by)
       values ($1, $2, ${ilYA(900)}, 10, 0, gen_random_uuid(), $3)`,
      [ids.orgA, ids.farmA1, ids.aOperator2],
    ),
  );
  check(
    'un gestionnaire reprend un cahier de plus de deux ans',
    rattrapageParLeGestionnaire === null,
    `obtenu ${rattrapageParLeGestionnaire}`,
  );
}
