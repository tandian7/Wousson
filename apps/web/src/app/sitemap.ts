import type { MetadataRoute } from 'next';

import { FEATURE_PAGES } from '@/content/features';
import { GUIDE_JOURNEYS } from '@/content/guide';
import { LEGAL_DOCUMENTS } from '@/content/legal';
import { HELP_CATEGORIES } from '@/content/help';
import { SITE_URL } from '@/content/site';

// Sans serveur, ce fichier est produit une fois a la construction.
// Next l’exige explicitement en export statique.
export const dynamic = 'force-static';

/**
 * L’adresse canonique d’un chemin.
 *
 * LE SLASH FINAL VIENT DE `trailingSlash: true`. Next l’applique aux
 * balises canoniques, jamais à `new URL()`. Sans lui, le plan du site
 * annonce `/tarifs`, le serveur répond 308, et le robot atterrit sur une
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
 */
export default function sitemap(): MetadataRoute.Sitemap {
  const now = new Date();

  const staticPaths = [
    { path: '/', priority: 1 },
    { path: '/fonctionnalites', priority: 0.9 },
    { path: '/tarifs', priority: 0.9 },
    { path: '/ressources', priority: 0.8 },
    { path: '/a-propos', priority: 0.7 },
    { path: '/centre-aide', priority: 0.8 },
    { path: '/guide', priority: 0.8 },
    { path: '/informations-legales', priority: 0.3 },
  ];

  return [
    ...staticPaths.map(({ path, priority }) => ({
      url: canonicalUrl(path),
      lastModified: now,
      changeFrequency: 'monthly' as const,
      priority,
    })),
    ...FEATURE_PAGES.map((group) => ({
      url: canonicalUrl(`/fonctionnalites/${group.slug}`),
      lastModified: now,
      changeFrequency: 'monthly' as const,
      priority: 0.7,
    })),
    ...LEGAL_DOCUMENTS.map((doc) => ({
      url: canonicalUrl(`/informations-legales/${doc.slug}`),
      lastModified: now,
      changeFrequency: 'yearly' as const,
      priority: 0.2,
    })),
    ...HELP_CATEGORIES.map((category) => ({
      url: canonicalUrl(`/centre-aide/${category.slug}`),
      lastModified: now,
      changeFrequency: 'monthly' as const,
      priority: 0.6,
    })),
    ...GUIDE_JOURNEYS.map((journey) => ({
      url: canonicalUrl(`/guide/${journey.slug}`),
      lastModified: now,
      changeFrequency: 'monthly' as const,
      priority: 0.6,
    })),
  ];
}
