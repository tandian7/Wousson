/**
 * Ce que Wousson fait.
 *
 * SEUL CE QUI EST EN SERVICE FIGURE ICI. Une fonctionnalité qui n’existe
 * pas encore n’a pas d’entrée : on ne vend pas ce qu’on ne livre pas.
 *
 * Le découpage suit le métier, pas l’organisation du code.
 */

export type FeatureGroup = {
  readonly slug: string;
  readonly title: string;
  readonly intro: string;
};

export const FEATURE_GROUPS: readonly FeatureGroup[] = [
  {
    slug: 'cheptel',
    title: 'Gestion du cheptel',
    intro:
      'L’effectif se déduit des mouvements enregistrés : arrivages, ' +
      'mortalités, réformes et transferts.',
  },

  {
    slug: 'production',
    title: 'Production d’œufs',
    intro: 'Une collecte par ferme et par jour, sans contrainte d’horaire.',
  },

  {
    slug: 'aliment-stocks',
    title: 'Aliment et stocks',
    intro: 'Les sorties, les réceptions et le stock restant de chaque article.',
  },

  {
    slug: 'depenses-ventes',
    title: 'Ventes, dépenses et créances',
    intro:
      'Les ventes et les dépenses, saisies au moment où elles ont lieu, ' +
      'avec les justificatifs, et ce qui reste à encaisser, client par ' +
      'client.',
  },

  {
    slug: 'pieces',
    title: 'Pièces et documents',
    intro:
      'Facture, reçu, bon d’entrée et bon de sortie, numérotés ' +
      'automatiquement et imprimés depuis l’écran où l’écriture existe ' +
      'déjà.',
  },

  {
    slug: 'indicateurs',
    title: 'Indicateurs et marges',
    intro:
      'Le coût de production réel par alvéole et la marge nette se lisent ' +
      'en moins de trois clics.',
  },
];
