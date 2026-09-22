import type { Metadata, Viewport } from 'next';
import localFont from 'next/font/local';

import { SiteFooter } from '@/components/site-footer';
import { SiteHeader } from '@/components/site-header';
import { SITE_DESCRIPTION, SITE_NAME, SITE_URL } from '@/content/site';

import './globals.css';

// La police de l’application, servie par le site. Un seul fichier variable
// porte les graisses 400 à 800 ; le sous-ensemble latin couvre le français,
// œ et espace fine compris. Aucune requête vers Google, ni à la
// construction ni chez le visiteur.
const jakarta = localFont({
  src: '../assets/fonts/PlusJakartaSans-latin.woff2',
  weight: '400 800',
  variable: '--font-jakarta',
  display: 'swap',
});

const TITLE = `${SITE_NAME} : gestion de fermes avicoles pondeuses`;

/*
 * Next.js détecte automatiquement les fichiers de marque posés à côté de ce
 * fichier : `icon.svg`, `apple-icon.png`, `favicon.ico` et
 * `opengraph-image.png`. Aucune déclaration manuelle n’est nécessaire, et
 * aucun chemin d’asset n’est écrit en dur.
 */
export const metadata: Metadata = {
  metadataBase: new URL(SITE_URL),
  title: {
    default: TITLE,
    template: `%s | ${SITE_NAME}`,
  },
  description: SITE_DESCRIPTION,
  applicationName: SITE_NAME,
  // Le site public est fait pour être trouvé. L’application, elle, vit sur
  // un autre domaine et n’a rien à indexer.
  robots: { index: true, follow: true },
  alternates: { canonical: '/' },
  openGraph: {
    type: 'website',
    locale: 'fr_FR',
    siteName: SITE_NAME,
    title: TITLE,
    description: SITE_DESCRIPTION,
    url: SITE_URL,
  },
  twitter: {
    card: 'summary_large_image',
    title: TITLE,
    description: SITE_DESCRIPTION,
  },
};

export const viewport: Viewport = {
  // Bleu Wousson, aligné sur `--color-blue-primary` de globals.css.
  themeColor: '#124483',
  colorScheme: 'light',
};

export default function RootLayout({
  children,
}: Readonly<{ children: React.ReactNode }>) {
  return (
    <html lang="fr" className={jakarta.variable}>
      <body className="flex min-h-screen flex-col antialiased">
        {/*
          Le lien d’évitement précède tout : au clavier, on ne traverse pas
          six entrées de menu à chaque page pour atteindre le texte.
        */}
        <a
          href="#contenu"
          className="sr-only focus:not-sr-only focus:absolute focus:z-20 focus:m-3 focus:rounded-control focus:bg-blue-primary focus:px-4 focus:py-2 focus:text-surface"
        >
          Aller au contenu
        </a>
        <SiteHeader />
        <main id="contenu" className="flex-1">
          {children}
        </main>
        <SiteFooter />
      </body>
    </html>
  );
}
