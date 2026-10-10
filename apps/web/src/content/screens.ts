import type { StaticImageData } from 'next/image';

import cheptel from '@/assets/screens/cheptel.webp';
import collecte from '@/assets/screens/collecte.webp';
import type { Locale } from '@/i18n/locale';

/**
 * Captures de l’application, fournies par l’éditeur depuis une ferme en
 * service. Elles restent en français dans les deux langues du site ; leur
 * texte alternatif se traduit.
 *
 * Une capture ne montre ni lieu, ni devise, ni chiffre incohérent : celle
 * du cheptel est recadrée pour cette raison.
 */
const SCREENS = {
  collecte: {
    src: collecte,
    alt: {
      fr:
        'L’écran Collecte : les collectes des derniers jours, et la saisie ' +
        'd’une nouvelle collecte en alvéoles, œufs à l’unité, cassés et sales.',
      en:
        'The Collection screen: the last days’ collections, and a new ' +
        'collection being entered in trays, single eggs, broken and dirty.',
    },
  },
  cheptel: {
    src: cheptel,
    alt: {
      fr:
        'L’onglet Cheptel : les poussins présents, la mortalité et les morts ' +
        'du mois.',
      en:
        'The Livestock tab: chicks present, and the month’s mortality and ' +
        'deaths.',
    },
  },
} as const;

type ScreenKey = keyof typeof SCREENS;

/** La capture de chaque parcours du guide qui en a une. */
const GUIDE_SCREENS: Readonly<Record<string, ScreenKey>> = {
  'enregistrer-les-collectes': 'collecte',
  'gerer-le-cheptel': 'cheptel',
};

/** La capture de chaque rubrique du centre d’aide qui en a une. */
const HELP_SCREENS: Readonly<Record<string, ScreenKey>> = {
  collecte: 'collecte',
  cheptel: 'cheptel',
};

export type Screenshot = {
  readonly src: StaticImageData;
  readonly alt: string;
};

function screen(
  map: Readonly<Record<string, ScreenKey>>,
  slug: string,
  locale: Locale,
): Screenshot | undefined {
  const key = map[slug];
  return key
    ? { src: SCREENS[key].src, alt: SCREENS[key].alt[locale] }
    : undefined;
}

export const guideScreen = (slug: string, locale: Locale) =>
  screen(GUIDE_SCREENS, slug, locale);
export const helpScreen = (slug: string, locale: Locale) =>
  screen(HELP_SCREENS, slug, locale);
