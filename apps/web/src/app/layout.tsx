import type { Metadata, Viewport } from 'next';

import './globals.css';

const siteUrl = process.env.NEXT_PUBLIC_SITE_URL ?? 'http://localhost:3000';

/*
 * Next.js detecte automatiquement les fichiers de marque poses a cote de ce
 * fichier : `icon.svg`, `apple-icon.png`, `favicon.ico` et
 * `opengraph-image.png`. Aucune declaration manuelle n'est necessaire, et
 * aucun chemin d'asset n'est ecrit en dur.
 */
export const metadata: Metadata = {
  metadataBase: new URL(siteUrl),
  title: {
    default: 'Wousson',
    template: '%s | Wousson',
  },
  description:
    'Logiciel de gestion de fermes avicoles pondeuses pour la Guinee et l Afrique de l Ouest.',
  applicationName: 'Wousson',
  openGraph: {
    type: 'website',
    locale: 'fr_FR',
    siteName: 'Wousson',
    title: 'Wousson',
    description:
      'Gestion de fermes avicoles pondeuses : cheptel, production, stocks, finances.',
  },
  twitter: {
    card: 'summary_large_image',
    title: 'Wousson',
    description:
      'Gestion de fermes avicoles pondeuses : cheptel, production, stocks, finances.',
  },
};

export const viewport: Viewport = {
  // Bleu Wousson, aligne sur `--color-blue-primary` de globals.css.
  themeColor: '#124483',
  colorScheme: 'light',
};

export default function RootLayout({
  children,
}: Readonly<{ children: React.ReactNode }>) {
  return (
    <html lang="fr">
      <body className="min-h-screen antialiased">{children}</body>
    </html>
  );
}
