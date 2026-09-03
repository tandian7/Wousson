// La fenetre de saisie retroactive, tenue par le serveur.
//
// CE QUE CES TESTS FIGENT : une ecriture datee au-dela de la fenetre de
// l'organisation est refusee, quelle que soit la table et quel que soit le
// chemin. La regle vivait dans l'interface ; un appel direct a l'API posait
// une vente en 2016, et l'annee 2016 restait pour toujours dans le
// selecteur de periode.
//
// LA FENETRE COMPTE AUJOURD'HUI. Sept jours signifie « cette journee et les
// six precedentes ». Les deux bornes sont verifiees ici : un decalage d'un
// jour ne se voit pas a la lecture, et se voit tres bien le lundi ou
// l'agent ne peut plus rattraper son dimanche.

import { asUser, check, group } from './harness.mjs';
import { ids } from './fixtures.mjs';

const HORS_FENETRE = '22023';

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

async function fenetre(client, jours) {
  await client.query(
    'update public.organizations set backfill_days = $2 where id = $1',
    [ids.orgA, jours],
  );
}

export async function run(client) {
  const LARGE = 3650;

  // ===================================================================
  group('La fenetre compte aujourd hui');
  // ===================================================================

  await fenetre(client, 7);

  for (const [libelle, jours, accepte] of [
    ['aujourd hui', 0, true],
    ['il y a six jours, dernier jour ouvert', 6, true],
    ['il y a sept jours, un de trop', 7, false],
    ['il y a un an', 365, false],
  ]) {
    const code = await tenter(
      client,
      `insert into public.egg_collections
         (organization_id, farm_id, collection_date, trays, units,
          operation_id, created_by)
       values ($1, $2, ${ilYA(jours)}, 10, 0, gen_random_uuid(), $3)`,
      [ids.orgA, ids.farmA1, ids.aAgent],
    );
    check(
      `${libelle} : ${accepte ? 'accepte' : 'refuse'}`,
      accepte ? code === null : code === HORS_FENETRE,
      `obtenu ${code ?? 'accepte'}`,
    );
  }

  // ===================================================================
  group('Toutes les ecritures datees, pas seulement la collecte');
  // ===================================================================

  // C'EST LE POINT DE DEPART DE CE CHANGEMENT : depense, vente,
  // encaissement et mouvement de stock vivaient sous une fenetre de 365
  // jours ecrite en dur, que le reglage de l'organisation ne touchait pas.
  // Une ferme qui reprenait deux ans de cahier saisissait sa production
  // sans pouvoir saisir ce qu'elle avait coute.
  await fenetre(client, 30);

  const ecritures = [
    [
      'une depense',
      [ids.orgA, ids.farmA1, ids.aAgent],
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
      [ids.orgA, ids.farmA1, ids.aAgent, ids.itemA1],
      `insert into public.inventory_movements
         (organization_id, farm_id, item_id, movement_type, quantity,
          occurred_on, operation_id, created_by)
       values ($1, $2, $4, 'purchase', 10, DATE_DU_JOUR,
               gen_random_uuid(), $3)`,
    ],
    [
      'un evenement de cheptel',
      [ids.orgA, ids.farmA1, ids.aAgent],
      `insert into public.livestock_events
         (organization_id, farm_id, event_type, quantity, occurred_on,
          operation_id, created_by)
       values ($1, $2, 'mortality', 1, DATE_DU_JOUR,
               gen_random_uuid(), $3)`,
    ],
  ];

  for (const [libelle, parametres, sql] of ecritures) {
    const dedans = await tenter(
      client,
      sql.replace('DATE_DU_JOUR', ilYA(10)),
      parametres,
    );
    check(
      `${libelle} dans la fenetre : acceptee`,
      dedans === null,
      `obtenu ${dedans}`,
    );

    const dehors = await tenter(
      client,
      sql.replace('DATE_DU_JOUR', ilYA(400)),
      parametres,
    );
    check(
      `${libelle} hors fenetre : refusee`,
      dehors === HORS_FENETRE,
      `obtenu ${dehors ?? 'accepte'}`,
    );
  }

  // LE REGLAGE GOUVERNE BIEN LE REFUS : la meme ligne passe une fois la
  // fenetre ouverte. Sans cela, un refus constant -- une colonne mal
  // nommee, une contrainte oubliee -- passerait pour une regle qui marche.
  await fenetre(client, LARGE);
  const apresOuverture = await tenter(
    client,
    ecritures[1][2].replace('DATE_DU_JOUR', ilYA(400)),
    ecritures[1][1],
  );
  check(
    'la meme vente passe une fois la fenetre ouverte',
    apresOuverture === null,
    `obtenu ${apresOuverture}`,
  );

  // ===================================================================
  group('Une correction qui ne touche pas la date reste possible');
  // ===================================================================

  // SANS CE CAS, une vente sortie de la fenetre deviendrait immodifiable :
  // plus moyen de la confirmer, de la solder, ni de corriger le nom du
  // client. C'est justement quand une creance vieillit qu'on y revient.
  const ancienne = await client.query(
    `insert into public.sales
       (organization_id, farm_id, sale_type, quantity, unit, unit_price,
        currency, status, occurred_on, operation_id)
     values ($1, $2, 'eggs', 10, 'alveole', 30000, 'GNF', 'draft',
             ${ilYA(400)}, gen_random_uuid())
     returning id`,
    [ids.orgA, ids.farmA1],
  );
  const venteId = ancienne.rows[0].id;

  await fenetre(client, 30);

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

  const enDeplacantLaDate = await tenter(
    client,
    `update public.sales set occurred_on = ${ilYA(401)} where id = $1`,
    [venteId],
  );
  check(
    'la reculer davantage est refuse',
    enDeplacantLaDate === HORS_FENETRE,
    `obtenu ${enDeplacantLaDate ?? 'accepte'}`,
  );

  // ===================================================================
  group('La fenetre suit l organisation, pas l appelant');
  // ===================================================================

  // Une fenetre serree chez A ne ferme pas celle de B : le declencheur lit
  // l'organisation de la ligne, jamais un reglage global.
  const chezB = await tenter(
    client,
    `insert into public.sales
       (organization_id, farm_id, sale_type, quantity, unit, unit_price,
        currency, status, occurred_on, operation_id)
     values ($1, $2, 'eggs', 10, 'alveole', 30000, 'GNF', 'draft',
             ${ilYA(400)}, gen_random_uuid())`,
    [ids.orgB, ids.farmB1],
  );
  check(
    'l organisation B garde sa fenetre large',
    chezB === null,
    `obtenu ${chezB}`,
  );

  // ===================================================================
  group('Le declencheur ne se contourne pas par l API');
  // ===================================================================

  // LE VRAI CHEMIN DU CLIENT. Les insertions precedentes passent par le
  // role de la suite ; celle-ci passe par l'agent, avec ses policies.
  await fenetre(client, 7);
  const parLAgent = await asUser(client, ids.aAgent, () =>
    tenter(
      client,
      `insert into public.egg_collections
         (organization_id, farm_id, collection_date, trays, units,
          operation_id, created_by)
       values ($1, $2, ${ilYA(200)}, 10, 0, gen_random_uuid(), $3)`,
      [ids.orgA, ids.farmA1, ids.aAgent],
    ),
  );
  check(
    'un agent ne saisit pas hors fenetre, meme en appelant l API',
    parLAgent === HORS_FENETRE,
    `obtenu ${parLAgent ?? 'accepte'}`,
  );

  // LA FENETRE REVIENT GRANDE OUVERTE pour les suites qui suivent.
  await fenetre(client, LARGE);
}
