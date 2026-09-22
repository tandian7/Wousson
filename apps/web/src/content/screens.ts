import type { StaticImageData } from 'next/image';

import collecte from '@/assets/screens/collecte.webp';
import connexion from '@/assets/screens/connexion.webp';
import historique from '@/assets/screens/historique.webp';

/**
 * Captures de l’application, telle qu’elle s’affiche dans un navigateur.
 *
 * Fournies par l’éditeur, depuis une ferme en service. Les sources pleine
 * taille restent hors dépôt ; ici, des WebP de 1600 px de large au plus.
 *
 * Les captures sont en français, dans les deux langues du site : elles
 * montrent l’application telle qu’elle a été photographiée. Le texte
 * alternatif et la légende, eux, se traduisent (`en/screens.ts`).
 */
export type Screenshot = {
  readonly src: StaticImageData;
  readonly alt: string;
  /** Ce que la capture montre, en une ligne sous l’image. */
  readonly caption: string;
};

const SOURCES = { collecte, historique, connexion } as const;

export type ScreenKey = keyof typeof SOURCES;

export type ScreenSet = Readonly<Record<ScreenKey, Screenshot>>;

export function screenSet(
  texts: Readonly<Record<ScreenKey, { alt: string; caption: string }>>,
): ScreenSet {
  const set = {} as Record<ScreenKey, Screenshot>;
  for (const key of Object.keys(SOURCES) as ScreenKey[]) {
    set[key] = { src: SOURCES[key], ...texts[key] };
  }
  return set;
}

export const SCREENSHOTS = screenSet({
  collecte: {
    alt:
      'Écran Collecte de Wousson : la liste des collectes des derniers ' +
      'jours et la fenêtre Nouvelle collecte, avec des compteurs pour les ' +
      'alvéoles de 30 œufs, les œufs à l’unité, les cassés et les sales.',
    caption: 'La collecte du jour, en alvéoles puis à l’unité.',
  },
  historique: {
    alt:
      'Écran Historique de Wousson : le total du mois en alvéoles, puis ' +
      'chaque collecte datée, modifiable.',
    caption: 'L’historique du mois, collecte par collecte.',
  },
  connexion: {
    alt:
      'Page de connexion de Wousson : adresse électronique, mot de passe, ' +
      'et l’accès par invitation.',
    caption: 'Un compte par personne, sur invitation du responsable.',
  },
});
