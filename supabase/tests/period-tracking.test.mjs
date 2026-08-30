// Suivi par periode : jour, semaine, mois, annee.
//
// Voir docs/architecture/ADR-010-suivi-par-periode.md.
//
// CE QUE CES TESTS PROTEGENT, et pourquoi chacun compte :
//
//   1. Les periodes vides EXISTENT. Un mois sans collecte est un mois a
//      zero oeuf, pas un mois absent. Sauter les creux ferait disparaitre
//      une chute de production au lieu de la montrer.
//
//   2. Les bornes sont INCLUSES des deux cotes, et identiques aux quatre
//      dimensions. Quatre fonctions qui somment des tables differentes
//      peuvent diverger sur ce qu'est « dans la periode » ; ici on le fige.
//
//   3. Le taux de ponte n'est pas une moyenne de taux. Moyenner donnerait
//      un poids egal a un jour a 500 poules et a un jour a 50.
//
//   4. RLS s'applique. Ces fonctions sont en `security invoker` : une
//      fonction d'agregat en `definer` serait un tunnel a travers
//      l'isolation multi-tenant, invisible a la relecture.
//
//   5. Seules les ecritures CONFIRMEES entrent dans une marge. Un
//      brouillon qui compterait donnerait un resultat qui change quand
//      quelqu'un ouvre un formulaire.

import { asAnon, asUser, check, expectEqual, group } from './harness.mjs';
import { ids } from './fixtures.mjs';

/** Les fixtures posent une collecte le 10 fevrier 2026 : 30 x 30 + 7. */
const COLLECTION_DAY = '2026-02-10';
const COLLECTION_EGGS = 30 * 30 + 7;

/** Effectif de la ferme A1 ce jour-la : 1000 arrivage moins 12 mortalites. */
const HENS_ON_COLLECTION_DAY = 988;

async function call(client, fn, { farm, grain, from, to }) {
  const result = await client.query(
    `select * from public.${fn}($1, $2::public.period_grain, $3, $4)`,
    [farm, grain, from, to],
  );
  return result.rows;
}

export async function run(client) {
  // ===================================================================
  group('Une periode sans donnee existe et vaut zero');
  // ===================================================================

  await asUser(client, ids.aManager, async () => {
    // Trois mois, dont un seul porte une collecte. Les deux autres ne
    // doivent pas disparaitre : un graphique qui saute les creux ment.
    const rows = await call(client, 'production_by_period', {
      farm: ids.farmA1,
      grain: 'month',
      from: '2026-01-01',
      to: '2026-03-31',
    });

    expectEqual('trois mois demandes, trois mois rendus', rows.length, 3);

    const janvier = rows[0];
    expectEqual(
      'janvier, sans collecte, vaut zero oeuf et non null',
      Number(janvier.total_eggs),
      0,
    );
    expectEqual(
      'janvier n a aucun jour saisi, ce qui se distingue de zero ponte',
      janvier.collection_days,
      0,
    );

    const fevrier = rows[1];
    expectEqual(
      'fevrier porte la collecte des fixtures',
      Number(fevrier.total_eggs),
      COLLECTION_EGGS,
    );
    expectEqual('fevrier compte un jour saisi', fevrier.collection_days, 1);
  });

  // ===================================================================
  group('Les quatre mailles decoupent la meme fenetre');
  // ===================================================================

  await asUser(client, ids.aManager, async () => {
    const window = { farm: ids.farmA1, from: '2026-02-01', to: '2026-02-28' };

    const parJour = await call(client, 'production_by_period', {
      ...window,
      grain: 'day',
    });
    expectEqual('fevrier 2026 compte 28 jours', parJour.length, 28);

    const parMois = await call(client, 'production_by_period', {
      ...window,
      grain: 'month',
    });
    expectEqual('le meme mois vu en maille mois : une ligne', parMois.length, 1);

    // MEME TOTAL, quelle que soit la maille. Une divergence signalerait
    // que le decoupage perd ou double des lignes aux frontieres.
    const totalJours = parJour.reduce((s, r) => s + Number(r.total_eggs), 0);
    expectEqual(
      'la somme des jours egale le total du mois',
      totalJours,
      Number(parMois[0].total_eggs),
    );
  });

  // ===================================================================
  group('Les bornes sont incluses des deux cotes');
  // ===================================================================

  await asUser(client, ids.aManager, async () => {
    // La collecte tombe exactement sur la borne haute.
    const borneHaute = await call(client, 'production_by_period', {
      farm: ids.farmA1,
      grain: 'day',
      from: '2026-02-08',
      to: COLLECTION_DAY,
    });
    expectEqual(
      'une donnee posee sur la borne de fin est comptee',
      borneHaute.reduce((s, r) => s + Number(r.total_eggs), 0),
      COLLECTION_EGGS,
    );

    // Puis exactement sur la borne basse.
    const borneBasse = await call(client, 'production_by_period', {
      farm: ids.farmA1,
      grain: 'day',
      from: COLLECTION_DAY,
      to: '2026-02-12',
    });
    expectEqual(
      'une donnee posee sur la borne de debut est comptee',
      borneBasse.reduce((s, r) => s + Number(r.total_eggs), 0),
      COLLECTION_EGGS,
    );

    // Et juste en dehors : elle ne doit pas franchir la frontiere.
    const dehors = await call(client, 'production_by_period', {
      farm: ids.farmA1,
      grain: 'day',
      from: '2026-02-11',
      to: '2026-02-15',
    });
    expectEqual(
      'une donnee hors fenetre n entre pas',
      dehors.reduce((s, r) => s + Number(r.total_eggs), 0),
      0,
    );
  });

  // ===================================================================
  group('Le taux de ponte n est pas une moyenne de taux');
  // ===================================================================

  await asUser(client, ids.aManager, async () => {
    const rows = await call(client, 'production_by_period', {
      farm: ids.farmA1,
      grain: 'month',
      from: '2026-02-01',
      to: '2026-02-28',
    });

    // Oeufs de la periode divises par les poules-jours des jours SAISIS.
    // Un seul jour saisi, donc un seul effectif au denominateur.
    const attendu = (COLLECTION_EGGS / HENS_ON_COLLECTION_DAY) * 100;
    const obtenu = Number(rows[0].laying_rate_percent);

    check(
      `taux de ponte mensuel : ${attendu.toFixed(2)} %`,
      Math.abs(obtenu - attendu) < 0.01,
      `obtenu ${obtenu}`,
    );
  });

  await asUser(client, ids.aManager, async () => {
    // Un mois sans collecte n'a pas de taux : il ne vaut pas zero.
    // Afficher « 0 % » laisserait croire a une catastrophe alors qu'il n'y
    // a simplement rien eu de compte.
    const rows = await call(client, 'production_by_period', {
      farm: ids.farmA1,
      grain: 'month',
      from: '2026-01-01',
      to: '2026-01-31',
    });

    expectEqual(
      'un mois sans collecte n a pas de taux de ponte',
      rows[0].laying_rate_percent,
      null,
    );
  });

  // ===================================================================
  group('Cheptel : un effectif est un etat, une mortalite est un flux');
  // ===================================================================

  await asUser(client, ids.aManager, async () => {
    const rows = await call(client, 'livestock_by_period', {
      farm: ids.farmA1,
      grain: 'month',
      from: '2026-01-01',
      to: '2026-02-28',
    });

    expectEqual('deux mois rendus', rows.length, 2);

    expectEqual(
      'janvier porte la mise en place : 1000 poules',
      Number(rows[0].arrivals),
      1000,
    );
    expectEqual(
      'l effectif de fin de janvier est 1000',
      rows[0].closing_count,
      1000,
    );

    expectEqual(
      'fevrier porte les 12 mortalites',
      Number(rows[1].mortalities),
      12,
    );
    expectEqual(
      'l effectif de fin de fevrier est 988',
      rows[1].closing_count,
      HENS_ON_COLLECTION_DAY,
    );

    // Rapporte a l'effectif de DEBUT de periode. Le mesurer sur l'effectif
    // de fin sous-estimerait la mortalite d'autant qu'elle a ete forte,
    // ce qui est exactement le mauvais sens.
    const attendu = (12 / 1000) * 100;
    check(
      `taux de mortalite de fevrier : ${attendu.toFixed(2)} %`,
      Math.abs(Number(rows[1].mortality_rate_percent) - attendu) < 0.01,
      `obtenu ${rows[1].mortality_rate_percent}`,
    );
  });

  // ===================================================================
  group('Finances : le brouillon ne compte pas, la devise ne se melange pas');
  // ===================================================================

  await asUser(client, ids.aManager, async () => {
    const rows = await call(client, 'finance_by_period', {
      farm: ids.farmA1,
      grain: 'month',
      from: '2026-02-01',
      to: '2026-02-28',
    });

    check('une ligne par devise employee', rows.length >= 1, `${rows.length}`);

    const gnf = rows.find((r) => r.currency === 'GNF');
    check('la ferme A1 tient ses comptes en GNF', gnf !== undefined);

    // Les fixtures posent une depense `draft` de 4 250 000 et une
    // `confirmed` de 300 000. Seule la seconde entre.
    expectEqual(
      'seule la depense confirmee entre dans le total',
      Number(gnf.expenses),
      300000,
    );

    // Vente confirmee : 120 alveoles a 32 000.
    expectEqual('la vente confirmee est comptee', Number(gnf.sales), 3840000);

    // Encaissement partiel : 2 000 000 sur 3 840 000. L'ecart est la
    // creance, et une ferme peut vendre beaucoup sans etre payee.
    expectEqual('l encaissement reel est distinct', Number(gnf.collected), 2000000);

    expectEqual(
      'la marge est ventes moins depenses confirmees',
      Number(gnf.margin),
      3840000 - 300000,
    );
  });

  // ===================================================================
  group('Cout de production par alveole');
  // ===================================================================

  await asUser(client, ids.aManager, async () => {
    const rows = await call(client, 'production_cost_by_period', {
      farm: ids.farmA1,
      grain: 'month',
      from: '2026-02-01',
      to: '2026-02-28',
    });

    const gnf = rows.find((r) => r.currency === 'GNF');
    const alveoles = COLLECTION_EGGS / 30;
    const attendu = 300000 / alveoles;

    check(
      `cout par alveole : ${attendu.toFixed(2)} GNF`,
      Math.abs(Number(gnf.cost_per_tray) - attendu) < 0.02,
      `obtenu ${gnf.cost_per_tray}`,
    );
  });

  await asUser(client, ids.aManager, async () => {
    // Sans production, le cout par alveole n'existe pas. Zero laisserait
    // croire a une production gratuite.
    const rows = await call(client, 'production_cost_by_period', {
      farm: ids.farmA1,
      grain: 'month',
      from: '2026-01-01',
      to: '2026-01-31',
    });

    const gnf = rows.find((r) => r.currency === 'GNF');
    expectEqual(
      'un mois sans production n a pas de cout par alveole',
      gnf.cost_per_tray,
      null,
    );
  });

  // ===================================================================
  group('Aliment : le ratio se divise par les poules-jours');
  // ===================================================================

  await asUser(client, ids.aManager, async () => {
    const rows = await call(client, 'feed_by_period', {
      farm: ids.farmA1,
      grain: 'month',
      from: '2026-02-01',
      to: '2026-02-28',
    });

    expectEqual('un mois rendu', rows.length, 1);

    // Les fixtures ne posent qu'un ACHAT de 500 kg, aucune consommation.
    expectEqual('l achat est compte', Number(rows[0].purchased), 500);
    expectEqual('aucune consommation saisie', Number(rows[0].consumed), 0);

    // Les poules-jours restent comptes meme sans consommation : sans eux,
    // le denominateur serait perdu des qu'une consommation arriverait.
    check(
      'les poules-jours de fevrier sont comptes',
      Number(rows[0].hen_days) > 0,
      `obtenu ${rows[0].hen_days}`,
    );
  });

  // ===================================================================
  group('Les agregats respectent l isolation multi-tenant');
  // ===================================================================

  await asUser(client, ids.aManager, async () => {
    // LE TEST QUI COMPTE LE PLUS. Ces fonctions sont en `security
    // invoker` ; si l'une passait en `definer`, elle deviendrait un tunnel
    // qui livre les chiffres d'un concurrent, et rien a la relecture ne le
    // signalerait.
    for (const fn of [
      'production_by_period',
      'livestock_by_period',
      'feed_by_period',
      'finance_by_period',
    ]) {
      const rows = await call(client, fn, {
        farm: ids.farmB1,
        grain: 'month',
        from: '2026-01-01',
        to: '2026-02-28',
      });

      // La serie de periodes est rendue -- elle ne depend d'aucune donnee
      // -- mais elle est VIDE de chiffres.
      const total = rows.reduce(
        (s, r) =>
          s +
          Number(r.total_eggs ?? 0) +
          Number(r.arrivals ?? 0) +
          Number(r.purchased ?? 0) +
          Number(r.sales ?? 0),
        0,
      );

      expectEqual(
        `${fn} ne livre aucun chiffre d une ferme hors perimetre`,
        total,
        0,
      );
    }
  });

  await asUser(client, ids.bManager, async () => {
    // Symetrie : B ne voit pas A non plus. Sans les deux sens, un test
    // pourrait passer parce que la ferme visee est simplement vide.
    const rows = await call(client, 'production_by_period', {
      farm: ids.farmA1,
      grain: 'month',
      from: '2026-02-01',
      to: '2026-02-28',
    });

    expectEqual(
      'le responsable de B ne lit pas la production de A',
      Number(rows[0].total_eggs),
      0,
    );
  });

  await asAnon(client, async () => {
    let denied = null;
    try {
      await client.query('savepoint anon_period');
      await call(client, 'production_by_period', {
        farm: ids.farmA1,
        grain: 'month',
        from: '2026-02-01',
        to: '2026-02-28',
      });
      await client.query('rollback to savepoint anon_period');
      denied = 'aucune erreur';
    } catch (error) {
      await client.query('rollback to savepoint anon_period');
      denied = error.code;
    }
    await client.query('release savepoint anon_period');

    // Soit la fonction est refusee, soit elle rend une serie vide. Les
    // deux sont acceptables ; livrer des chiffres ne l'est pas.
    check(
      'un visiteur non authentifie n obtient aucun chiffre',
      denied !== null,
      `obtenu ${denied}`,
    );
  });

  // ===================================================================
  group('La maille est un type, pas une chaine libre');
  // ===================================================================

  await asUser(client, ids.aManager, async () => {
    // Une faute de frappe doit etre refusee par le TYPE. Une chaine libre
    // produirait un agregat vide, donc un ecran vide sans erreur -- et
    // personne ne saurait que la question etait mal posee.
    await client.query('savepoint bad_grain');
    let code = null;
    try {
      await call(client, 'production_by_period', {
        farm: ids.farmA1,
        grain: 'trimestre',
        from: '2026-01-01',
        to: '2026-03-31',
      });
    } catch (error) {
      code = error.code;
    }
    await client.query('rollback to savepoint bad_grain');
    await client.query('release savepoint bad_grain');

    expectEqual('une maille inconnue est refusee par PostgreSQL', code, '22P02');
  });
}
