import type { MetadataRoute } from 'next';

import { content, featurePages } from '@/content';
import { SITE_URL } from '@/content/site';
import { LOCALES, localePath } from '@/i18n/locale';

// Sans serveur, ce fichier est produit une fois a la construction.
// Next l’exige explicitement en export statique.
export const dynamic = 'force-static';

/**
 * L’adresse canonique d’un chemin.
 *
 * LE SLASH FINAL VIENT DE `trailingSlash: true`. Next l’applique aux
 * balises canoniques, jamais à `new URL()`. Sans lui, le plan du site
 * annonce `/guide`, le serveur répond 308, et le robot atterrit sur une
 * adresse que le document ne nommait pas.
 */
function canonicalUrl(path: string): string {
  const withSlash = path.endsWith('/') ? path : `${path}/`;
  return new URL(withSlash, SITE_URL).toString();
}

/**
 * Plan du site.
 *
 * IL SE DÉDUIT DU CONTENU. Ajouter une rubrique d’aide ou un parcours de
 * guide l’inscrit ici sans qu’on y pense : une liste tenue à la main
 * finit toujours par mentir.
 *
 * `/informations-legales` y figure depuis que l’éditeur est identifié.
 * Elle porte une priorité basse : on la cherche, on ne tombe pas dessus.
 *
 * CHAQUE PAGE EXISTE DANS LES DEUX LANGUES (ADR-022), et chaque entrée
 * annonce son équivalent. Les slugs étant communs, le contenu français
 * suffit à lister les chemins ; `content/index.ts` garantit que l’anglais
 * a les mêmes.
 */
export default function sitemap(): MetadataRoute.Sitemap {
  const now = new Date();
  const fr = content('fr');

  const paths: {
    path: string;
    priority: number;
    changeFrequency: 'monthly' | 'yearly';
  }[] = [
    { path: '/', priority: 1, changeFrequency: 'monthly' },
    { path: '/fonctionnalites', priority: 0.9, changeFrequency: 'monthly' },
    { path: '/tarifs', priority: 0.9, changeFrequency: 'monthly' },
    { path: '/ressources', priority: 0.8, changeFrequency: 'monthly' },
    { path: '/a-propos', priority: 0.7, changeFrequency: 'monthly' },
    { path: '/centre-aide', priority: 0.8, changeFrequency: 'monthly' },
    { path: '/guide', priority: 0.8, changeFrequency: 'monthly' },
    {
      path: '/informations-legales',
      priority: 0.3,
      changeFrequency: 'monthly',
    },
    ...featurePages(fr).map((group) => ({
      path: `/fonctionnalites/${group.slug}`,
      priority: 0.7,
      changeFrequency: 'monthly' as const,
    })),
    ...fr.legalDocuments.map((doc) => ({
      path: `/informations-legales/${doc.slug}`,
      priority: 0.2,
      changeFrequency: 'yearly' as const,
    })),
    ...fr.helpCategories.map((category) => ({
      path: `/centre-aide/${category.slug}`,
      priority: 0.6,
      changeFrequency: 'monthly' as const,
    })),
    ...fr.guideJourneys.map((journey) => ({
      path: `/guide/${journey.slug}`,
      priority: 0.6,
      changeFrequency: 'monthly' as const,
    })),
  ];

  return paths.flatMap(({ path, priority, changeFrequency }) =>
    LOCALES.map((locale) => ({
      url: canonicalUrl(localePath(locale, path)),
      lastModified: now,
      changeFrequency,
      priority,
      alternates: {
        languages: Object.fromEntries(
          LOCALES.map((other) => [
            other,
            canonicalUrl(localePath(other, path)),
          ]),
        ),
      },
    })),
  );
}
