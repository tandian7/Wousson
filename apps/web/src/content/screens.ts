import type { StaticImageData } from 'next/image';

import cheptel from '@/assets/screens/cheptel.webp';
import collecte from '@/assets/screens/collecte.webp';
import connexion from '@/assets/screens/connexion.webp';
import historique from '@/assets/screens/historique.webp';
import ponte from '@/assets/screens/ponte.webp';

/**
 * Captures de l’application, telle qu’elle s’affiche dans un navigateur.
 *
 * Fournies par l’éditeur, depuis une ferme en service. Les sources pleine
 * taille restent hors dépôt ; ici, des WebP de 1600 px de large au plus.
 */
export type Screenshot = {
  readonly src: StaticImageData;
  readonly alt: string;
  /** Ce que la capture montre, en une ligne sous l’image. */
  readonly caption: string;
};

export const SCREENSHOTS = {
  collecte: {
    src: collecte,
    alt:
      'Écran Collecte de Wousson : la liste des collectes des derniers ' +
      'jours et la fenêtre Nouvelle collecte, avec des compteurs pour les ' +
      'alvéoles de 30 œufs, les œufs à l’unité, les cassés et les sales.',
    caption: 'La collecte du jour, en alvéoles puis à l’unité.',
  },
  historique: {
    src: historique,
    alt:
      'Écran Historique de Wousson : le total du mois en alvéoles, puis ' +
      'chaque collecte datée, modifiable.',
    caption: 'L’historique du mois, collecte par collecte.',
  },
  cheptel: {
    src: cheptel,
    alt:
      'Écran Cheptel de Wousson : le nombre de poussins présents, la ' +
      'mortalité du mois, et les mouvements d’entrée et de sortie.',
    caption: 'L’effectif, calculé depuis les arrivages et les sorties.',
  },
  ponte: {
    src: ponte,
    alt:
      'Écran Production de Wousson : les œufs produits, les alvéoles et les ' +
      'œufs cassés du mois, et un graphique de la production mois par mois.',
    caption: 'La production par jour, par mois ou par année.',
  },
  connexion: {
    src: connexion,
    alt:
      'Page de connexion de Wousson : adresse électronique, mot de passe, ' +
      'et l’accès par invitation.',
    caption: 'Un compte par personne, sur invitation du responsable.',
  },
} as const satisfies Record<string, Screenshot>;

/** La capture de chaque domaine qui en a une. */
export const DOMAIN_SCREENSHOTS: Readonly<Record<string, Screenshot>> = {
  cheptel: SCREENSHOTS.cheptel,
  production: SCREENSHOTS.ponte,
};
