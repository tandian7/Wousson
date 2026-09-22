import type { Metadata } from 'next';

/**
 * Les deux langues du site (ADR-022).
 *
 * LE FRANÇAIS RESTE À LA RACINE : les adresses déjà indexées ne bougent
 * pas. L’anglais vit sous `/en`, avec les mêmes chemins. Passer d’une
 * langue à l’autre ne demande donc aucune table de correspondance, et
 * l’application Flutter n’a qu’un préfixe à ajouter.
 */
export const LOCALES = ['fr', 'en'] as const;

export type Locale = (typeof LOCALES)[number];

export const DEFAULT_LOCALE: Locale = 'fr';

const PREFIX = '/en';

/** Le chemin d’une page dans une langue. `path` est le chemin français. */
export function localePath(locale: Locale, path: string): string {
  if (locale === DEFAULT_LOCALE) return path;
  return path === '/' ? PREFIX : `${PREFIX}${path}`;
}

/** Le chemin français d’une adresse, quelle que soit sa langue. */
export function basePath(pathname: string): string {
  if (pathname === PREFIX || pathname === `${PREFIX}/`) return '/';
  return pathname.startsWith(`${PREFIX}/`)
    ? pathname.slice(PREFIX.length)
    : pathname;
}

export function localeOf(pathname: string): Locale {
  return basePath(pathname) === pathname ? 'fr' : 'en';
}

/**
 * Canonique et équivalents d’une page.
 *
 * Chaque page déclare sa version dans l’autre langue (`hreflang`) ; un
 * moteur de recherche sert alors la bonne à chacun, au lieu de les tenir
 * pour deux copies concurrentes. `x-default` désigne le français.
 */
export function alternates(
  locale: Locale,
  path: string,
): NonNullable<Metadata['alternates']> {
  return {
    canonical: localePath(locale, path),
    languages: {
      fr: localePath('fr', path),
      en: localePath('en', path),
      'x-default': localePath('fr', path),
    },
  };
}
