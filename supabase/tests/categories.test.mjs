// Le cheptel se compte en deux categories (ADR-021).
//
// CE QUE CES TESTS FIGENT : trois chiffres devenaient faux le jour ou des
// poussins entraient en base, sans que rien ne le dise. Le taux de ponte
// les mettait au denominateur, le ratio d'aliment melangeait deux
// rations, et le cout par alveole imputait l'elevage aux oeufs.
//
// Tout se joue sur la ferme A1, ou l'effectif poussins part de zero : ses
// chiffres sont exacts, pas seulement relatifs. Les pondeuses, elles, ont
// ete touchees par les suites precedentes -- on les lit au lieu de les
// supposer.
//
// Une seule suite, dans son propre point de sauvegarde : elle ecrit des
// mouvements, une cloture et une ferme, que les suites suivantes n'ont
// pas a voir.

import { asUser, check, expectEqual, group } from './harness.mjs';
import { ids } from './fixtures.mjs';

const DENIED = '42501';
const REFUSED = '22023';
const CHECK_VIOLATION = '23514';
const UNIQUE_VIOLATION = '23505';

async function callOrCode(client, sql, params = []) {
  await client.query('savepoint call');
  try {
    const result = await client.query(sql, params);
    await client.query('release savepoint call');
    return { ok: true, rows: result.rows, value: result.rows[0] };
  } catch (error) {
    await client.query('rollback to savepoint call');
    await client.query('release savepoint call');
    return { ok: false, code: error.code, message: error.message };
  }
}

const one = async (client, sql, params = []) =>
  (await client.query(sql, params)).rows[0];

const countOf = async (client, farm, category) =>
  Number(
    (
      await one(
        client,
        `select current_count as n from public.farm_populations
          where farm_id = $1 and category = $2`,
        [farm, category],
      )
    )?.n ?? 0,
  );

const totalOf = async (client, farm) =>
  Number(
    (
      await one(
        client,
        'select current_count as n from public.farm_totals where farm_id = $1',
        [farm],
      )
    )?.n ?? 0,
  );

const insertEvent = (client, category, type, quantity, on, extra = {}) =>
  callOrCode(
    client,
    `insert into public.livestock_events
       (organization_id, farm_id, category, event_type, quantity,
        occurred_on, is_initial, hatch_date, breed, operation_id)
     values ($1, $2, $3, $4, $5, $6::date, $7, $8, $9, gen_random_uuid())`,
    [
      ids.orgA,
      extra.farm ?? ids.farmA1,
      category,
      type,
      quantity,
      on,
      extra.isInitial ?? false,
      extra.hatchDate ?? null,
      extra.breed ?? null,
    ],
  );

const layingStart = (client, quantity, on, operationId) =>
  callOrCode(
    client,
    `select public.record_laying_start($1, $2, $3::date, $4) as v`,
    [ids.farmA1, quantity, on, operationId],
  );

export async function run(client) {
  await client.query('savepoint categories');
  try {
    await scenario(client);
  } finally {
    await client.query('rollback to savepoint categories');
    await client.query('release savepoint categories');
  }
}

async function scenario(client) {
  // ===================================================================
  group('Deux populations dans une meme ferme');
  // ===================================================================

  const layersBefore = await countOf(client, ids.farmA1, 'layer');
  const totalBefore = await totalOf(client, ids.farmA1);
  expectEqual('la ferme A1 ne compte encore aucun poussin',
    await countOf(client, ids.farmA1, 'chick'), 0);

  // UNE MISE EN PLACE PAR CATEGORIE. A1 a deja la sienne en pondeuses ;
  // l'index par ferme l'aurait refusee.
  const arrivee = await asUser(client, ids.aOperator, () =>
    insertEvent(client, 'chick', 'arrival', 500, '2026-06-05', {
      isInitial: true,
      hatchDate: '2026-06-04',
      breed: 'ISA Brown',
    }),
  );
  check('une ferme de pondeuses recoit sa premiere bande de poussins',
    arrivee.ok, arrivee.message ?? '');

  const secondeMiseEnPlace = await asUser(client, ids.aOperator, () =>
    insertEvent(client, 'chick', 'arrival', 10, '2026-06-06', {
      isInitial: true,
    }),
  );
  check('mais une seule mise en place par categorie',
    !secondeMiseEnPlace.ok && secondeMiseEnPlace.code === UNIQUE_VIOLATION,
    secondeMiseEnPlace.code ?? 'acceptee');

  const mortalite = await asUser(client, ids.aOperator, () =>
    insertEvent(client, 'chick', 'mortality', 50, '2026-06-20'),
  );
  check('le gestionnaire declare une mortalite de poussins',
    mortalite.ok, mortalite.message ?? '');

  expectEqual('les poussins se comptent a part',
    await countOf(client, ids.farmA1, 'chick'), 450);
  expectEqual('les pondeuses n ont pas bouge',
    await countOf(client, ids.farmA1, 'layer'), layersBefore);
  expectEqual('le total porte les deux',
    await totalOf(client, ids.farmA1), totalBefore + 450);

  // Sans categorie, la fonction d'effectif rend le total, comme avant
  // l'ADR-021 : ses appelants existants n'ont rien a changer.
  const sansCategorie = await one(client,
    `select public.farm_population_at($1, current_date) as n`, [ids.farmA1]);
  expectEqual('farm_population_at sans categorie rend le total',
    Number(sansCategorie.n), totalBefore + 450);

  const age = await one(client,
    `select hatch_date::text as d from public.farm_populations
      where farm_id = $1 and category = 'chick'`, [ids.farmA1]);
  expectEqual('chaque categorie porte son age', age.d, '2026-06-04');

  // ===================================================================
  group('Le taux de ponte ne compte que les pondeuses');
  // ===================================================================

  const collecte = await asUser(client, ids.aOperator, () =>
    callOrCode(
      client,
      `insert into public.egg_collections
         (organization_id, farm_id, collection_date, trays, units,
          operation_id)
       values ($1, $2, date '2026-06-25', 10, 0, gen_random_uuid())`,
      [ids.orgA, ids.farmA1],
    ),
  );
  check('la collecte du 25 juin s enregistre', collecte.ok,
    collecte.message ?? '');

  const pondeusesLe25 = Number((await one(client,
    `select public.farm_population_at($1, date '2026-06-25', 'layer') as n`,
    [ids.farmA1])).n);
  const totalLe25 = Number((await one(client,
    `select public.farm_population_at($1, date '2026-06-25') as n`,
    [ids.farmA1])).n);

  const jour = await one(client,
    `select hens_present, laying_rate_percent::text as taux
       from public.daily_laying_rates
      where farm_id = $1 and collection_date = date '2026-06-25'`,
    [ids.farmA1]);
  expectEqual('le denominateur du jour est l effectif pondeuses',
    Number(jour.hens_present), pondeusesLe25);
  // 500 arrives le 5, 50 morts le 20 : 450 poussins presents le 25.
  check('et non le total, qui porte 450 poussins de plus',
    totalLe25 - pondeusesLe25 === 450,
    `total ${totalLe25}, pondeuses ${pondeusesLe25}`);
  expectEqual('300 oeufs sur les seules pondeuses',
    jour.taux, (Math.round((300 * 10000) / pondeusesLe25) / 100).toFixed(2));

  const collectesDeJuin = Number((await one(client,
    `select count(*) as n from public.egg_collections
      where farm_id = $1
        and collection_date between date '2026-06-01' and date '2026-06-30'`,
    [ids.farmA1])).n);
  expectEqual('juin ne porte que cette collecte', collectesDeJuin, 1);

  const juin = await one(client,
    `select laying_rate_percent::text as taux
       from public.production_by_period(
         $1, 'month', date '2026-06-01', date '2026-06-30')`,
    [ids.farmA1]);
  expectEqual('le taux du mois suit la meme regle', juin.taux, jour.taux);

  // ===================================================================
  group('La mortalite se rapporte au debut de periode plus les entrees');
  // ===================================================================

  // LE MOIS D'ARRIVEE DES POUSSINS. Avec l'ancienne formule, l'effectif au
  // 31 mai valait zero : pas de taux, precisement le mois ou la mortalite
  // est la plus forte.
  const mortaliteJuin = await one(client,
    `select mortalities, closing_count,
            mortality_rate_percent::text as taux
       from public.livestock_by_period(
         $1, 'month', date '2026-06-01', date '2026-06-30', 'chick')`,
    [ids.farmA1]);
  expectEqual('50 poussins morts en juin', Number(mortaliteJuin.mortalities), 50);
  expectEqual('sur 0 au debut et 500 entres : 10 %', mortaliteJuin.taux, '10.00');
  expectEqual('450 poussins en fin de mois',
    Number(mortaliteJuin.closing_count), 450);

  // ===================================================================
  group('La mise en ponte ne s ecrit que par sa fonction');
  // ===================================================================

  // SANS CE REFUS, une entree seule fabriquerait des pondeuses a partir de
  // rien.
  const direct = await asUser(client, ids.aOperator, () =>
    callOrCode(
      client,
      `insert into public.livestock_events
         (organization_id, farm_id, category, event_type, quantity,
          occurred_on, transfer_group_id, operation_id)
       values ($1, $2, 'layer', 'laying_start_in', 100, date '2026-07-01',
               gen_random_uuid(), gen_random_uuid())`,
      [ids.orgA, ids.farmA1],
    ),
  );
  check('une entree en ponte inseree directement est refusee',
    !direct.ok && direct.code === DENIED, direct.code ?? 'acceptee');

  // Meme sans la policy : une mise en ponte ne va que dans un sens.
  const aLEnvers = await callOrCode(
    client,
    `insert into public.livestock_events
       (organization_id, farm_id, category, event_type, quantity,
        occurred_on, transfer_group_id, operation_id)
     values ($1, $2, 'chick', 'laying_start_in', 100, date '2026-07-01',
             gen_random_uuid(), gen_random_uuid())`,
    [ids.orgA, ids.farmA1],
  );
  check('des poussins n entrent jamais en ponte cote poussins',
    !aLEnvers.ok && aLEnvers.code === CHECK_VIOLATION
      && aLEnvers.message.includes('livestock_events_laying_start_direction'),
    aLEnvers.message ?? 'acceptee');

  // ===================================================================
  group('Qui met en ponte');
  // ===================================================================

  const parLeResponsable = await asUser(client, ids.aManager, () =>
    layingStart(client, 10, '2026-07-01', crypto.randomUUID()),
  );
  check('le responsable ne met pas en ponte',
    !parLeResponsable.ok && parLeResponsable.code === DENIED,
    parLeResponsable.code ?? 'accepte');

  const parLeSuspendu = await asUser(client, ids.aSuspended, () =>
    layingStart(client, 10, '2026-07-01', crypto.randomUUID()),
  );
  check('un gestionnaire suspendu non plus',
    !parLeSuspendu.ok && parLeSuspendu.code === DENIED,
    parLeSuspendu.code ?? 'accepte');

  const parLAutreOrg = await asUser(client, ids.bManager, () =>
    layingStart(client, 10, '2026-07-01', crypto.randomUUID()),
  );
  check('une autre organisation ne touche pas au cheptel du voisin',
    !parLAutreOrg.ok && parLAutreOrg.code === DENIED,
    parLAutreOrg.code ?? 'accepte');

  // ===================================================================
  group('On ne met pas en ponte des poussins qui n y sont plus');
  // ===================================================================

  // LE PIEGE DE LA SAISIE DATEE. Le 15 juin, la ferme comptait bien 500
  // poussins ; mais 50 sont morts le 20. Mettre 480 en ponte au 15
  // laisserait l'effectif poussins a -30 a partir du 20.
  const tropTard = await asUser(client, ids.aOperator, () =>
    layingStart(client, 480, '2026-06-15', crypto.randomUUID()),
  );
  check('480 au 15 juin est refuse, 50 etant morts le 20',
    !tropTard.ok && tropTard.code === REFUSED,
    tropTard.code ?? 'accepte');
  check('le refus dit le chiffre reel',
    (tropTard.message ?? '').includes('450 poussins'),
    tropTard.message ?? '');

  const nulle = await asUser(client, ids.aOperator, () =>
    layingStart(client, 0, '2026-07-01', crypto.randomUUID()),
  );
  check('une quantite nulle est refusee',
    !nulle.ok && nulle.code === REFUSED, nulle.code ?? 'acceptee');

  // ===================================================================
  group('Une mise en ponte deplace les betes sans en creer');
  // ===================================================================

  const totalAvantPonte = await totalOf(client, ids.farmA1);
  const pondeusesAvantPonte = await countOf(client, ids.farmA1, 'layer');

  const operation = '21212121-2121-4121-8121-212121212121';
  const ponte = await asUser(client, ids.aOperator, () =>
    layingStart(client, 400, '2026-07-01', operation),
  );
  check('le gestionnaire met 400 poussins en ponte', ponte.ok,
    ponte.message ?? '');
  expectEqual('et la fonction le dit', ponte.value?.v?.created, true);

  const groupe = ponte.value?.v?.group_id;
  const cotes = (await client.query(
    `select category::text, event_type::text, quantity, counterpart_farm_id
       from public.livestock_events
      where transfer_group_id = $1
      order by event_type`,
    [groupe])).rows;
  expectEqual('deux evenements sous un meme groupe', cotes.length, 2);
  check('une entree cote pondeuses, une sortie cote poussins',
    cotes[0]?.event_type === 'laying_start_in' && cotes[0]?.category === 'layer'
      && cotes[1]?.event_type === 'laying_start_out'
      && cotes[1]?.category === 'chick',
    JSON.stringify(cotes));
  check('aucune ferme en vis-a-vis : tout reste dans A1',
    cotes.every((c) => c.counterpart_farm_id === null), JSON.stringify(cotes));

  expectEqual('les poussins passent de 450 a 50',
    await countOf(client, ids.farmA1, 'chick'), 50);
  expectEqual('les pondeuses gagnent 400',
    await countOf(client, ids.farmA1, 'layer'), pondeusesAvantPonte + 400);
  expectEqual('le total ne bouge pas', await totalOf(client, ids.farmA1),
    totalAvantPonte);

  // RESEAU COUPE, BOUTON TOUCHE DEUX FOIS.
  const rejeu = await asUser(client, ids.aOperator, () =>
    layingStart(client, 400, '2026-07-01', operation),
  );
  check('un rejeu est accepte', rejeu.ok, rejeu.message ?? '');
  expectEqual('sans rien creer', rejeu.value?.v?.created, false);
  expectEqual('il rend le meme groupe', rejeu.value?.v?.group_id, groupe);
  expectEqual('les poussins sont toujours 50',
    await countOf(client, ids.farmA1, 'chick'), 50);

  const juillet = async (categorie) => one(client,
    `select laying_starts from public.livestock_by_period(
       $1, 'month', date '2026-07-01', date '2026-07-31', $2)`,
    [ids.farmA1, categorie]);
  expectEqual('juillet compte 400 mises en ponte cote poussins',
    Number((await juillet('chick')).laying_starts), 400);
  expectEqual('autant cote pondeuses',
    Number((await juillet('layer')).laying_starts), 400);
  expectEqual('et autant sans categorie, pas le double',
    Number((await juillet(null)).laying_starts), 400);

  // ===================================================================
  group('Un transfert ne change pas une bete de categorie');
  // ===================================================================

  // LE DEFAUT QUE LA CATEGORIE CORRIGE. L'effectif lu etait le total :
  // A1 compte des centaines de pondeuses, et on aurait pu envoyer 60
  // poussins qu'elle n'a pas.
  const tropDePoussins = await asUser(client, ids.aOperator, () =>
    callOrCode(client,
      `select public.record_farm_transfer(
         $1, $2, 60, current_date, gen_random_uuid(), null, 'chick') as v`,
      [ids.farmA1, ids.farmA2]),
  );
  check('60 poussins refuses quand il n y en a que 50',
    !tropDePoussins.ok && tropDePoussins.code === REFUSED,
    tropDePoussins.code ?? 'accepte');

  const poussinsAvantKindia = await countOf(client, ids.farmA2, 'chick');
  const envoi = await asUser(client, ids.aOperator, () =>
    callOrCode(client,
      `select public.record_farm_transfer(
         $1, $2, 20, current_date, gen_random_uuid(), null, 'chick') as v`,
      [ids.farmA1, ids.farmA2]),
  );
  check('20 poussins partent vers Kindia', envoi.ok, envoi.message ?? '');
  expectEqual('ils arrivent poussins',
    await countOf(client, ids.farmA2, 'chick'), poussinsAvantKindia + 20);
  expectEqual('et quittent les poussins d A1',
    await countOf(client, ids.farmA1, 'chick'), 30);

  // ===================================================================
  group('L aliment declare ce qu il nourrit');
  // ===================================================================

  const sansCategorieAliment = await callOrCode(client,
    `insert into public.inventory_items
       (organization_id, farm_id, name, category, unit)
     values ($1, $2, 'Aliment sans destinataire', 'feed', 'kg')`,
    [ids.orgA, ids.farmA1]);
  check('un aliment sans categorie est refuse',
    !sansCategorieAliment.ok && sansCategorieAliment.code === CHECK_VIOLATION,
    sansCategorieAliment.code ?? 'accepte');

  const materielCategorise = await callOrCode(client,
    `insert into public.inventory_items
       (organization_id, farm_id, name, category, unit, livestock_category)
     values ($1, $2, 'Abreuvoir', 'equipment', 'unite', 'chick')`,
    [ids.orgA, ids.farmA1]);
  check('un materiel ne nourrit personne',
    !materielCategorise.ok && materielCategorise.code === CHECK_VIOLATION,
    materielCategorise.code ?? 'accepte');

  const demarrage = await one(client,
    `insert into public.inventory_items
       (organization_id, farm_id, name, category, unit,
        daily_ration_per_hen, livestock_category)
     values ($1, $2, 'Aliment demarrage', 'feed', 'kg', 0.045, 'chick')
     returning id`,
    [ids.orgA, ids.farmA1]);

  await client.query(
    `insert into public.inventory_movements
       (organization_id, farm_id, item_id, movement_type, quantity,
        occurred_on, operation_id)
     values
       ($1, $2, $3, 'purchase', 100, date '2026-06-06', gen_random_uuid()),
       ($1, $2, $3, 'consumption', 20, date '2026-06-10', gen_random_uuid())`,
    [ids.orgA, ids.farmA1, demarrage.id]);

  const alimentJuin = async (categorie) => one(client,
    `select consumed::numeric as consumed, hen_days,
            per_hen_per_day::text as ratio
       from public.feed_by_period(
         $1, 'month', date '2026-06-01', date '2026-06-30', $2)`,
    [ids.farmA1, categorie]);

  const poussinsJuin = await alimentJuin('chick');
  expectEqual('les poussins ont consomme 20 kg en juin',
    Number(poussinsJuin.consumed), 20);
  // 500 poussins du 5 au 19 juin (15 jours), 450 du 20 au 30 (11 jours).
  expectEqual('sur 12 450 poussins-jours',
    Number(poussinsJuin.hen_days), 500 * 15 + 450 * 11);
  expectEqual('soit 1,6 g par poussin et par jour',
    poussinsJuin.ratio, '0.0016');

  const pondeusesJuin = await alimentJuin('layer');
  const toutJuin = await alimentJuin(null);
  expectEqual('l aliment poussin n entre pas dans le ratio des pondeuses',
    Number(toutJuin.consumed) - Number(pondeusesJuin.consumed), 20);
  expectEqual('les poules-jours se partagent sans reste',
    Number(toutJuin.hen_days),
    Number(pondeusesJuin.hen_days) + Number(poussinsJuin.hen_days));

  // ===================================================================
  group('L elevage sort du cout par alveole');
  // ===================================================================

  const coutJuin = async () => one(client,
    `select expenses::numeric as expenses, rearing_cost::numeric as rearing,
            trays_produced::numeric as trays, cost_per_tray::numeric as unit
       from public.production_cost_by_period(
         $1, 'month', date '2026-06-01', date '2026-06-30')
      where currency = 'GNF'`,
    [ids.farmA1]);

  // Une depense commune, pour que la ligne GNF de juin existe et porte un
  // cout par alveole avant que l'elevage n'entre en jeu.
  await client.query(
    `insert into public.expenses
       (organization_id, farm_id, category, amount, currency, status,
        incurred_on, operation_id)
     values ($1, $2, 'energy', 300000, 'GNF', 'confirmed',
             date '2026-06-12', gen_random_uuid())`,
    [ids.orgA, ids.farmA1]);

  const avant = await coutJuin();
  expectEqual('sans depense poussins, aucun cout d elevage',
    Number(avant.rearing), 0);

  const vaccin = await callOrCode(client,
    `insert into public.expenses
       (organization_id, farm_id, category, livestock_category, amount,
        currency, status, incurred_on, operation_id)
     values ($1, $2, 'health', 'chick', 900000, 'GNF', 'confirmed',
             date '2026-06-12', gen_random_uuid())`,
    [ids.orgA, ids.farmA1]);
  check('une depense se rattache aux poussins', vaccin.ok,
    vaccin.message ?? '');

  const apres = await coutJuin();
  expectEqual('le total des depenses la compte',
    Number(apres.expenses) - Number(avant.expenses), 900000);
  expectEqual('elle sort en cout d elevage', Number(apres.rearing), 900000);
  expectEqual('et ne touche pas au cout par alveole',
    Number(apres.unit), Number(avant.unit));

  const communes = Number((await one(client,
    `select count(*) as n from public.expenses
      where farm_id = $1 and livestock_category is null
        and incurred_on = date '2026-06-12'`,
    [ids.farmA1])).n);
  expectEqual('une depense sans categorie reste commune', communes, 1);

  // ===================================================================
  group('Une poussiniere n est pas relancee pour des oeufs');
  // ===================================================================

  const poussiniere = 'a0000000-0000-4000-8000-0000000000f9';
  await client.query(
    `insert into public.farms (id, organization_id, name)
     values ($1, $2, 'Poussiniere de test')`,
    [poussiniere, ids.orgA]);
  await client.query(
    `insert into public.farm_members (organization_id, farm_id, user_id)
     values ($1, $2, $3)`,
    [ids.orgA, poussiniere, ids.aOperator]);
  await client.query(
    `insert into public.livestock_events
       (organization_id, farm_id, category, event_type, quantity,
        occurred_on, is_initial, operation_id)
     values ($1, $2, 'chick', 'arrival', 200, current_date - 10, true,
             gen_random_uuid())`,
    [ids.orgA, poussiniere]);

  await asUser(client, ids.aOperator, () =>
    client.query('select public.refresh_notifications()'));

  const relances = async (farm) => Number((await one(client,
    `select count(*) as n from public.notifications
      where user_id = $1 and farm_id = $2 and kind = 'collection_missing'`,
    [ids.aOperator, farm])).n);

  expectEqual('aucune collecte reclamee a une ferme sans pondeuse',
    await relances(poussiniere), 0);
  check('A1, qui a des pondeuses, reste relancee : le test peut echouer',
    (await relances(ids.farmA1)) > 0, 'aucune relance pour A1');

  // ===================================================================
  group('Les refus que la base porte deja');
  // ===================================================================

  // Ni ecrits ni reecrits par la fonction : ce sont les declencheurs de
  // toute insertion dans le cheptel qui les portent (ADR-015, ADR-016).
  const demain = await asUser(client, ids.aOperator, () =>
    callOrCode(client,
      `select public.record_laying_start($1, 1, current_date + 1,
                                         gen_random_uuid()) as v`,
      [ids.farmA1]),
  );
  check('une mise en ponte datee de demain est refusee',
    !demain.ok && demain.code === REFUSED
      && (demain.message ?? '').includes('date future'),
    demain.message ?? 'acceptee');

  // EN DERNIER : aout clos, plus rien n'y entre.
  await client.query(
    `insert into public.period_closures
       (organization_id, farm_id, period_month, closed_by)
     values ($1, $2, date '2026-08-01', $3)`,
    [ids.orgA, ids.farmA1, ids.aManager]);

  const moisClos = await asUser(client, ids.aOperator, () =>
    layingStart(client, 1, '2026-08-10', crypto.randomUUID()),
  );
  check('une mise en ponte dans un mois clos est refusee',
    !moisClos.ok && moisClos.code === REFUSED
      && (moisClos.message ?? '').includes('période close'),
    moisClos.message ?? 'acceptee');
  expectEqual('et rien n a bouge', await countOf(client, ids.farmA1, 'chick'), 30);
}
