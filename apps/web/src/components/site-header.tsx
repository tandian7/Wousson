import Link from 'next/link';

import { APP_URL, MAIN_NAV, SITE_NAME, TRIAL_PATH } from '@/content/site';

/**
 * Navigation publique.
 *
 * SANS JAVASCRIPT, ET C'EST DÉLIBÉRÉ. Un menu déroulant mobile demanderait
 * un composant client, donc du JavaScript chargé sur chaque page d'un site
 * qui n'est que du texte. Les quatre entrées défilent horizontalement sous
 * le pli : c'est un geste connu, ça fonctionne sans script, et ça ne coûte
 * rien au chargement.
 *
 * DEUX ACTIONS À DROITE, ET UNE SEULE EST PLEINE. « Essayer Wousson » est
 * la marche suivante pour qui découvre ; « Se connecter » sert à qui a déjà
 * un compte, et n'a pas besoin d'être criée. Deux boutons pleins côte à
 * côte ne donneraient aucune direction.
 *
 * La connexion mène ailleurs -- vers l'application métier -- et n'est donc
 * pas une page du site.
 */
export function SiteHeader() {
  return (
    <header className="sticky top-0 z-10 border-b border-blue-light-2 bg-surface/95 backdrop-blur">
      <div className="mx-auto w-full max-w-5xl px-6">
        <div className="flex h-16 items-center justify-between gap-4">
          <Link
            href="/"
            className="text-lg font-bold tracking-tight focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-blue-primary"
          >
            {SITE_NAME}
          </Link>

          {/*
            Sur tablette, la barre garde ses quatre entrées mais les actions
            se resserrent : c'est la largeur qui décide, jamais l'appareil.
          */}
          <nav
            aria-label="Navigation principale"
            className="hidden md:block md:flex-1"
          >
            <ul className="flex items-center gap-5 lg:gap-7">
              {MAIN_NAV.map((link) => (
                <li key={link.href}>
                  <Link
                    href={link.href}
                    className="text-sm whitespace-nowrap text-blue-primary/80 transition-colors hover:text-blue-primary focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-blue-primary"
                  >
                    {link.label}
                  </Link>
                </li>
              ))}
            </ul>
          </nav>

          <div className="flex shrink-0 items-center gap-2 sm:gap-3">
            {/*
              Sous 640 px, le logo et deux actions ne tiennent pas sur une
              ligne de 320 px. « Se connecter » descend alors dans la barre
              qui défile : celui qui a déjà un compte sait le chercher,
              celui qui découvre a besoin de voir l'essai.
            */}
            <a
              href={APP_URL}
              className="hidden min-h-11 items-center rounded-control px-3 text-sm font-medium text-blue-primary transition-colors hover:bg-blue-lightest focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-blue-primary sm:inline-flex"
            >
              Se connecter
            </a>
            <Link
              href={TRIAL_PATH}
              className="inline-flex min-h-11 items-center rounded-control bg-blue-primary px-4 text-sm font-medium whitespace-nowrap text-surface transition-colors hover:bg-blue-primary/90 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-blue-primary"
            >
              Essayer Wousson
            </Link>
          </div>
        </div>

        {/*
          Sous le pli sur mobile : la même liste, qui défile. Elle répète la
          navigation du dessus plutôt que de la cacher derrière un bouton.
        */}
        <nav
          aria-label="Navigation principale, mobile"
          className="-mx-6 border-t border-blue-light-2 md:hidden"
        >
          <ul className="flex gap-5 overflow-x-auto px-6 py-3">
            {MAIN_NAV.map((link) => (
              <li key={link.href} className="shrink-0">
                <Link
                  href={link.href}
                  className="text-sm whitespace-nowrap text-blue-primary/80"
                >
                  {link.label}
                </Link>
              </li>
            ))}
            <li className="shrink-0 sm:hidden">
              <a
                href={APP_URL}
                className="text-sm font-medium whitespace-nowrap text-blue-primary"
              >
                Se connecter
              </a>
            </li>
          </ul>
        </nav>
      </div>
    </header>
  );
}
