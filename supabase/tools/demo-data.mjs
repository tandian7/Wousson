// Definition du jeu de test.
//
// Partagee par `seed-demo.mjs`, `drop-demo.mjs` et les tests E2E : une
// seule source, donc aucune derive possible entre ce qui est cree, ce qui
// est teste et ce qui est supprime.
//
// LES ADRESSES SONT INJOIGNABLES, ET C'EST LE POINT.
//
// `.invalid` est reserve par la RFC 2606 : aucun domaine ne peut y etre
// enregistre, aucun courriel n'y arrivera jamais. Un « mot de passe
// oublie » ou une invitation declenchee par erreur sur ce jeu ne part
// donc nulle part.
//
// Elles etaient auparavant sur un domaine grand public, donc
// potentiellement REELLES : rien ne disait qu'elles n'appartenaient a
// personne. Un audit de securite l'a releve (SEC-2), et le semis ne cree
// plus d'identite susceptible d'exister.

/**
 * Mot de passe du jeu de demonstration.
 *
 * IL N'EST PLUS DANS LE CODE. Il etait ecrit en clair ici, dans le README
 * et dans un test -- et les comptes correspondants existaient en
 * production, dont celui de l'administrateur plateforme. Un audit l'a
 * releve (CRIT-1) : un mot de passe publie dans un depot est un mot de
 * passe compromis, meme retire ensuite.
 *
 * Le semis le lit desormais dans l'environnement. Sans lui, il refuse de
 * s'executer plutot que de retomber sur une valeur devinable.
 */
export const DEMO_PASSWORD = process.env.WOUSSON_DEMO_PASSWORD ?? '';

/** Reserve par la RFC 2606 : rien n'y est routable. */
export const DEMO_DOMAIN = '@demo.invalid';

/**
 * Administrateur Wousson.
 *
 * IL N'APPARTIENT A AUCUNE ORGANISATION. C'est le niveau d'administration
 * au-dessus des clients : il ouvre les organisations, gere les abonnements
 * et intervient en support. `docs/architecture/ADR-004` lui interdit tout
 * acces RLS aux donnees metier de ses clients -- ni collecte, ni cheptel,
 * ni finance.
 *
 * Il est inscrit dans `app.platform_admins`, pas dans
 * `organization_members`.
 */
export const PLATFORM_ADMIN = {
  id: '33333333-3333-4333-8333-00000000ad01',
  email: `ousmane.sow${DEMO_DOMAIN}`,
  fullName: 'Ousmane Sow',
};

/** Dernier jour semé. Le jeu remonte depuis cette date. */
const TODAY = '2026-09-21';

/**
 * Suite deterministe dans [0, 1[.
 *
 * PAS `Math.random()`. Deux semis doivent produire exactement le meme jeu,
 * sans quoi un test qui verifie « la production de juillet vaut X »
 * echouerait un jour sur deux sans que rien n'ait change.
 */
function pseudoAleatoire(graine) {
  let x = graine * 2654435761 % 2147483647;
  return () => {
    x = (x * 16807) % 2147483647;
    return (x - 1) / 2147483646;
  };
}

function joursAvant(iso, n) {
  const d = new Date(`${iso}T00:00:00Z`);
  d.setUTCDate(d.getUTCDate() - n);
  return d.toISOString().slice(0, 10);
}

/**
 * Une annee de collectes, une par jour.
 *
 * ASSEZ LONGUE POUR QUE LE SUIVI PAR PERIODE AIT UN SENS. Une semaine de
 * donnees ne dit rien d'un agregat mensuel ou annuel : sans profondeur,
 * l'ecran d'indicateurs afficherait des periodes vides et on ne saurait
 * pas si c'est le calcul ou les donnees qui manquent.
 *
 * La production suit une courbe de ponte realiste : montee jusqu'au pic
 * vers 30 semaines, puis declin lent. C'est ce qui rend un graphique
 * lisible et un taux de ponte credible.
 */
function collectesSurUneAnnee(jours, effectifNominal, graine) {
  const suivant = pseudoAleatoire(graine);
  const collectes = [];

  for (let i = jours - 1; i >= 0; i -= 1) {
    const jour = joursAvant(TODAY, i);
    const semaineDeVie = 24 + (jours - 1 - i) / 7;

    // Courbe de ponte : montee rapide jusqu'au pic, declin lent ensuite.
    const taux =
      semaineDeVie < 30
        ? 0.62 + (semaineDeVie - 24) * 0.035
        : Math.max(0.62, 0.83 - (semaineDeVie - 30) * 0.004);

    const oeufs = Math.round(effectifNominal * taux * (0.94 + suivant() * 0.12));

    collectes.push({
      on: jour,
      trays: Math.floor(oeufs / 30),
      units: oeufs % 30,
      broken: suivant() < 0.35 ? Math.ceil(suivant() * 4) : 0,
      dirty: suivant() < 0.5 ? Math.ceil(suivant() * 6) : 0,
    });
  }

  return collectes;
}

/**
 * L'organisation cliente et ses trois roles.
 *
 * Un seul locataire. Les tests d'isolation qui ont besoin d'un second en
 * ouvrent un eux-memes, le temps de leur verification, et le retirent :
 * voir `supabase/tests/e2e.mjs`.
 *
 * LA FERME PORTE LE CHEPTEL. Ni lot ni batiment : voir
 * `docs/architecture/ADR-009-la-ferme-porte-le-cheptel.md`.
 */
export const DEMO_ORG = {
  id: '11111111-1111-4111-8111-111111111111',
  slug: 'ferme-de-coyah',
  name: 'Ferme avicole de Coyah',
  farms: [
    {
      id: '11111111-1111-4111-8111-0000000000f1',
      name: 'Site de Coyah',

      // L'effectif n'est PAS une colonne : `docs/architecture/ADR-003`
      // impose qu'il se reconstruise depuis les evenements. La ferme
      // porte donc son arrivage, marque `is_initial`.
      arrival: {
        on: joursAvant(TODAY, 364),
        quantity: 800,
        breed: 'Isa Brown',
        hatchDate: joursAvant(TODAY, 532),
      },

      // Etalees sur l'annee, pour qu'un taux de mortalite mensuel varie.
      mortalities: [
        { on: joursAvant(TODAY, 330), quantity: 6, cause: 'Maladie' },
        { on: joursAvant(TODAY, 281), quantity: 4, cause: 'Chaleur' },
        { on: joursAvant(TODAY, 232), quantity: 9, cause: 'Maladie' },
        { on: joursAvant(TODAY, 188), quantity: 3, cause: 'Écrasement' },
        { on: joursAvant(TODAY, 141), quantity: 5, cause: 'Inconnue' },
        { on: joursAvant(TODAY, 96), quantity: 7, cause: 'Chaleur' },
        { on: joursAvant(TODAY, 54), quantity: 4, cause: 'Prédateur' },
        { on: joursAvant(TODAY, 19), quantity: 3, cause: 'Maladie' },
      ],

      cullings: [{ on: joursAvant(TODAY, 120), quantity: 25 }],

      collections: collectesSurUneAnnee(365, 760, 7),

      // Un article d'aliment et ses mouvements : sans eux, le suivi de la
      // consommation par poule et par jour n'aurait rien a montrer.
      inventory: {
        id: '11111111-1111-4111-8111-00000000d001',
        name: 'Aliment ponte',
        category: 'feed',
        unit: 'kg',
        dailyRationPerHen: 0.12,
        reorderThreshold: 500,
        // Un achat par mois, une consommation par mois. Le detail
        // journalier viendra de la deduction automatique, pas du semis.
        movements: monthlyFeedMovements(),
      },

      // Depenses et ventes : la marge et le cout par alveole ne se
      // calculent pas sans elles.
      expenses: monthlyExpenses(),
      sales: monthlySales(),
    },
    {
      id: '11111111-1111-4111-8111-0000000000f2',
      name: 'Site de Kindia',
      // Volontairement vide : c'est ainsi qu'une ferme neuve se presente,
      // et les ecrans vides doivent tenir la route eux aussi.
    },
  ],
  members: [
    {
      id: '11111111-1111-4111-8111-00000000aa01',
      email: `mariama.diallo${DEMO_DOMAIN}`,
      fullName: 'Mariama Diallo',
      role: 'farm_manager',
      // Un responsable voit toute son organisation : aucun rattachement
      // explicite n'est necessaire.
      farms: [],
    },
    {
      id: '11111111-1111-4111-8111-00000000aa02',
      email: `ibrahima.bah${DEMO_DOMAIN}`,
      fullName: 'Ibrahima Bah',
      role: 'farm_operator',
      farms: ['11111111-1111-4111-8111-0000000000f1'],
    },
    {
      id: '11111111-1111-4111-8111-00000000aa03',
      email: `fatoumata.camara${DEMO_DOMAIN}`,
      fullName: 'Fatoumata Camara',
      // Agent terrain jusqu'a l'ADR-020, qui a retire le role. Second
      // gestionnaire de la ferme : `field_agent` serait refuse en base.
      role: 'farm_operator',
      farms: ['11111111-1111-4111-8111-0000000000f1'],
    },
  ],
};

/** Douze achats et douze consommations d'aliment, un par mois. */
function monthlyFeedMovements() {
  const suivant = pseudoAleatoire(11);
  const mouvements = [];

  for (let mois = 11; mois >= 0; mois -= 1) {
    const jour = joursAvant(TODAY, mois * 30 + 2);
    mouvements.push({
      type: 'purchase',
      on: jour,
      quantity: 3000,
      unitCost: 6000,
    });
    mouvements.push({
      type: 'consumption',
      on: joursAvant(TODAY, mois * 30),
      // ~0,12 kg/jour/poule sur 30 jours pour ~760 poules, bruite.
      quantity: Math.round(2700 * (0.95 + suivant() * 0.1)),
    });
  }

  return mouvements;
}

/** Depenses mensuelles confirmees : aliment, sante, personnel. */
function monthlyExpenses() {
  const suivant = pseudoAleatoire(23);
  const depenses = [];

  for (let mois = 11; mois >= 0; mois -= 1) {
    depenses.push({
      on: joursAvant(TODAY, mois * 30 + 2),
      category: 'feed',
      amount: 18000000,
      description: 'Aliment ponte, 3000 kg a 6000 GNF',
    });
    depenses.push({
      on: joursAvant(TODAY, mois * 30 + 5),
      category: 'staff',
      amount: 3500000,
      description: 'Salaires',
    });
    if (suivant() < 0.4) {
      depenses.push({
        on: joursAvant(TODAY, mois * 30 + 9),
        category: 'health',
        amount: Math.round(400000 + suivant() * 600000),
        description: 'Vaccins et traitements',
      });
    }
  }

  return depenses;
}

/** Ventes hebdomadaires d'alveoles.
 *
 * CALEES SUR LA PRODUCTION. La ferme produit ~16 000 oeufs par mois, soit
 * ~530 alveoles, soit ~123 par semaine. Une premiere version vendait 150 a
 * 190 alveoles par semaine : la ferme ecoulait plus d'oeufs qu'elle n'en
 * ramassait. Un jeu de demonstration incoherent apprend a se mefier des
 * chiffres, ce qui est l'inverse du but.
 *
 * Un leger deficit de vente est volontaire : casses, sales et
 * autoconsommation ne partent pas au marche.
 */
function monthlySales() {
  const suivant = pseudoAleatoire(37);
  const ventes = [];

  for (let semaine = 51; semaine >= 0; semaine -= 1) {
    const alveoles = Math.round(108 + suivant() * 14);
    ventes.push({
      on: joursAvant(TODAY, semaine * 7 + 1),
      type: 'eggs',
      quantity: alveoles,
      unit: 'alveole',
      unitPrice: 42000,
      customerName: suivant() < 0.5 ? 'Marche Madina' : 'Grossiste Kaloum',
      // Toutes les ventes ne sont pas soldees : les creances font partie
      // du produit, et un jeu ou tout est paye ne les montrerait jamais.
      paidRatio: suivant() < 0.8 ? 1 : 0.6,
    });
  }

  return ventes;
}

/** Une seule organisation cliente. */
export const DEMO_ORGS = [DEMO_ORG];

/** Tous les comptes du jeu, a plat. Le compte plateforme y compris. */
export const DEMO_ACCOUNTS = [
  ...DEMO_ORGS.flatMap((org) =>
    org.members.map((member) => ({
      ...member,
      organizationId: org.id,
      organizationName: org.name,
    })),
  ),
  { ...PLATFORM_ADMIN, organizationId: null, organizationName: null },
];

/** Retrouve un compte par son role et son organisation. */
export function accountFor(organizationId, role) {
  const account = DEMO_ACCOUNTS.find(
    (a) => a.organizationId === organizationId && a.role === role,
  );
  if (!account) {
    throw new Error(`aucun compte de test ${role} pour ${organizationId}`);
  }
  return account;
}
