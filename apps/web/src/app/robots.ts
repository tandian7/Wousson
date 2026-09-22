import type { MetadataRoute } from 'next';

import { SITE_URL } from '@/content/site';

// Sans serveur, ce fichier est produit une fois a la construction.
// Next l’exige explicitement en export statique.
export const dynamic = 'force-static';

/**
 * Le site public est fait pour être trouvé, entièrement.
 *
 * Aucune page n’est bloquée ici. Seule la page 404 porte son propre
 * `robots: { index: false }`.
 */
export default function robots(): MetadataRoute.Robots {
  return {
    rules: { userAgent: '*', allow: '/' },
    sitemap: new URL('/sitemap.xml', SITE_URL).toString(),
  };
}
