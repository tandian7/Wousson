/**
 * Les écrans d’exemple dessinés sur le site.
 *
 * DES DONNÉES INVENTÉES, MAIS COHÉRENTES : 9 460 pondeuses à 86 % donnent
 * bien 271 alvéoles, et 1 135 kg d’aliment par jour (120 g par pondeuse)
 * vident 12 500 kg en onze jours. Un prospect qui refait le calcul doit
 * tomber juste. Aucune ne vient d’une ferme réelle.
 *
 * Les libellés reprennent ceux de l’application : un écran du site qui ne
 * ressemble pas à l’écran réel déçoit au premier lancement.
 */

export type MockStat = {
  readonly label: string;
  readonly value: string;
  readonly hint?: string;
};

export type MockRow = {
  readonly label: string;
  readonly detail?: string;
  readonly value: string;
  /** Mis en évidence, comme l’application le fait d’un seuil franchi. */
  readonly alert?: boolean;
};

export type MockScreen = {
  readonly title: string;
  readonly subtitle: string;
  /** Résumé lu par un lecteur d’écran, à la place du dessin. */
  readonly summary: string;
  readonly stats: readonly MockStat[];
  /** Valeurs relatives d’une courte série, la plus récente à droite. */
  readonly chart?: { readonly label: string; readonly values: number[] };
  readonly rowsTitle?: string;
  readonly rows: readonly MockRow[];
};

const FARM = 'Ferme de Kindia';

export const HOME_SCREEN: MockScreen = {
  title: 'Aujourd’hui',
  subtitle: FARM,
  summary:
    'Exemple d’écran d’accueil : taux de ponte de 86 %, 271 alvéoles ' +
    'collectées, un stock d’aliment à onze jours et une créance en retard.',
  stats: [
    { label: 'Taux de ponte', value: '86 %', hint: '9 460 pondeuses' },
    { label: 'Alvéoles', value: '271', hint: '+ 6 œufs' },
  ],
  chart: {
    label: 'Taux de ponte, 7 jours',
    values: [84, 85, 83, 86, 87, 85, 86],
  },
  rowsTitle: 'À surveiller',
  rows: [
    { label: 'Aliment ponte', detail: '12 500 kg', value: '11 jours' },
    {
      label: 'Mamadou B.',
      detail: 'Créance',
      value: '45 jours',
      alert: true,
    },
  ],
};

export const DOMAIN_SCREENS: Readonly<Record<string, MockScreen>> = {
  cheptel: {
    title: 'Cheptel',
    subtitle: FARM,
    summary:
      'Exemple d’écran du cheptel : 9 460 pondeuses et 1 200 poussins, avec ' +
      'la mortalité du mois et les derniers mouvements.',
    stats: [
      { label: 'Pondeuses', value: '9 460', hint: '42 semaines' },
      { label: 'Poussins', value: '1 200', hint: '6 semaines' },
    ],
    rowsTitle: 'Mouvements',
    rows: [
      { label: 'Mortalité ce mois-ci', detail: 'Pondeuses', value: '0,4 %' },
      { label: 'Arrivage', detail: '12 août', value: '+ 1 200' },
      { label: 'Réforme', detail: '3 septembre', value: '− 150' },
    ],
  },
  production: {
    title: 'Collecte',
    subtitle: `${FARM} · aujourd’hui`,
    summary:
      'Exemple de collecte : 271 alvéoles et 6 œufs, soit un taux de ponte ' +
      'de 86 %, avec les œufs cassés et sales comptés à part.',
    stats: [
      { label: 'Alvéoles', value: '271', hint: '+ 6 œufs' },
      { label: 'Taux de ponte', value: '86 %', hint: '9 460 pondeuses' },
    ],
    chart: {
      label: 'Taux de ponte, 7 jours',
      values: [84, 85, 83, 86, 87, 85, 86],
    },
    rows: [
      { label: 'Œufs cassés', value: '14' },
      { label: 'Œufs sales', value: '22' },
    ],
  },
  'aliment-stocks': {
    title: 'Stocks',
    subtitle: FARM,
    summary:
      'Exemple d’écran des stocks : l’aliment ponte tient onze jours, ' +
      'l’aliment démarrage passe sous son seuil.',
    stats: [
      { label: 'Consommation', value: '1 135 kg', hint: 'par jour' },
      { label: 'Autonomie', value: '11 jours', hint: 'aliment ponte' },
    ],
    rowsTitle: 'Stock actuel',
    rows: [
      { label: 'Aliment ponte', detail: '12 500 kg', value: '11 jours' },
      {
        label: 'Aliment démarrage',
        detail: '180 kg',
        value: 'Sous le seuil',
        alert: true,
      },
      { label: 'Coquilles', detail: '350 kg', value: '30 jours' },
    ],
  },
  'depenses-ventes': {
    title: 'Finances',
    subtitle: `${FARM} · septembre`,
    summary:
      'Exemple d’écran des finances du mois : 280 millions de francs ' +
      'guinéens de ventes pour 212 millions de dépenses.',
    stats: [
      { label: 'Ventes', value: '280 M', hint: 'GNF' },
      { label: 'Dépenses', value: '212 M', hint: 'GNF' },
    ],
    rowsTitle: 'Dernières écritures',
    rows: [
      {
        label: 'Marché de Madina',
        detail: '40 alvéoles',
        value: '1 400 000',
      },
      { label: 'Aliment ponte', detail: '25 sacs', value: '− 1 250 000' },
      { label: 'Vétérinaire', detail: 'Vaccins', value: '− 480 000' },
    ],
  },
  creances: {
    title: 'Créances',
    subtitle: FARM,
    summary:
      'Exemple de liste des créances : 3 500 000 GNF restent dus par trois ' +
      'clients, le plus ancien depuis 45 jours.',
    stats: [
      { label: 'Total dû', value: '3,5 M', hint: 'GNF' },
      { label: 'Clients', value: '3', hint: 'à relancer' },
    ],
    rowsTitle: 'De la plus ancienne à la plus récente',
    rows: [
      {
        label: 'Mamadou B.',
        detail: 'Restant',
        value: '45 jours',
        alert: true,
      },
      { label: 'Aïssatou D.', detail: 'Restant', value: '21 jours' },
      { label: 'Boutique Kaloum', detail: 'Restant', value: '6 jours' },
    ],
  },
  pieces: {
    title: 'Facture n° 2026-0142',
    subtitle: 'Marché de Madina',
    summary:
      'Exemple de facture : 40 alvéoles pour 1 400 000 GNF, dont la moitié ' +
      'déjà réglée.',
    stats: [
      { label: 'Total', value: '1,4 M', hint: 'GNF' },
      { label: 'Reste dû', value: '700 000', hint: 'GNF' },
    ],
    rows: [
      {
        label: 'Alvéoles de 30 œufs',
        detail: '40 × 35 000',
        value: '1 400 000',
      },
      { label: 'Déjà réglé', value: '700 000' },
      { label: 'Imprimer en PDF', value: '→' },
    ],
  },
  indicateurs: {
    title: 'Marges',
    subtitle: `${FARM} · septembre`,
    summary:
      'Exemple d’écran des marges : 68 millions de francs guinéens de marge ' +
      'nette et un coût de production de 25 200 GNF par alvéole.',
    stats: [
      { label: 'Marge nette', value: '68 M', hint: 'GNF' },
      { label: 'Coût par alvéole', value: '25 200', hint: 'GNF' },
    ],
    chart: { label: 'Marge, 6 mois', values: [48, 52, 57, 55, 63, 68] },
    rows: [
      { label: 'Dépenses pondeuses', value: '188 M' },
      { label: 'Dépenses communes', value: '17 M' },
      { label: 'Élevage des poussins', detail: 'à part', value: '7 M' },
    ],
  },
};
