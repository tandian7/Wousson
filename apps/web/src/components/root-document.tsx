import type { Metadata, Viewport } from 'next';
import localFont from 'next/font/local';
import type { ReactNode } from 'react';

import { Motion, REVEAL_BOOTSTRAP } from '@/components/motion';
import { SiteFooter } from '@/components/site-footer';
import { SiteHeader } from '@/components/site-header';
import { content } from '@/content';
import { SITE_NAME, SITE_URL } from '@/content/site';
import { type Locale, alternates, localePath } from '@/i18n/locale';

import '@/app/globals.css';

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

/*
 * Next.js détecte automatiquement les fichiers de marque posés à la racine
 * de `app/` : `icon.svg`, `apple-icon.png`, `favicon.ico` et
 * `opengraph-image.png`. Aucune déclaration manuelle n’est nécessaire, et
 * aucun chemin d’asset n’est écrit en dur.
 */
export function rootMetadata(locale: Locale): Metadata {
  const c = content(locale);
  const title = c.pages.chrome.siteTitle;

  return {
    metadataBase: new URL(SITE_URL),
    title: { default: title, template: `%s | ${SITE_NAME}` },
    description: c.description,
    applicationName: SITE_NAME,
    // Le site public est fait pour être trouvé. L’application, elle, vit
    // sur un autre domaine et n’a rien à indexer.
    robots: { index: true, follow: true },
    alternates: alternates(locale, '/'),
    openGraph: {
      type: 'website',
      locale: c.pages.chrome.ogLocale,
      siteName: SITE_NAME,
      title,
      description: c.description,
      url: new URL(localePath(locale, '/'), SITE_URL).toString(),
    },
    twitter: { card: 'summary_large_image', title, description: c.description },
  };
}

export const rootViewport: Viewport = {
  // Bleu Wousson, aligné sur `--color-blue-primary` de globals.css.
  themeColor: '#124483',
  colorScheme: 'light',
};

/**
 * Le document d’une langue.
 *
 * DEUX MISES EN PAGE RACINES, UNE PAR LANGUE (ADR-022). C’est la seule
 * façon, dans un site statique, que `<html lang>` soit juste : un lecteur
 * d’écran lit une page anglaise avec une voix anglaise, et un moteur de
 * recherche sait ce qu’il indexe.
 */
export function RootDocument({
  locale,
  children,
}: {
  locale: Locale;
  children: ReactNode;
}) {
  const t = content(locale).pages.chrome;

  return (
    // `suppressHydrationWarning` : le script d’amorçage ajoute une classe
    // à <html> avant que React ne l’hydrate.
    <html lang={locale} className={jakarta.variable} suppressHydrationWarning>
      {/* La règle vise le routeur `pages/`. Ici, `<head>` est la seule place
          d’un script qui doit s’exécuter avant le premier affichage :
          `next/script` le différerait jusqu’à l’hydratation. */}
      {/* eslint-disable-next-line @next/next/no-head-element */}
      <head>
        <script dangerouslySetInnerHTML={{ __html: REVEAL_BOOTSTRAP }} />
      </head>
      <body className="flex min-h-screen flex-col antialiased">
        {/*
          Le lien d’évitement précède tout : au clavier, on ne traverse pas
          six entrées de menu à chaque page pour atteindre le texte.
        */}
        <a
          href="#contenu"
          className="sr-only focus:not-sr-only focus:absolute focus:z-20 focus:m-3 focus:rounded-control focus:bg-blue-primary focus:px-4 focus:py-2 focus:text-surface"
        >
          {t.skipLink}
        </a>
        <SiteHeader locale={locale} />
        <main id="contenu" className="flex-1">
          {children}
        </main>
        <SiteFooter locale={locale} />
        <Motion />
      </body>
    </html>
  );
}
