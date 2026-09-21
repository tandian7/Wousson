import Link from 'next/link';

import { MobileMenu } from '@/components/mobile-menu';
import { APP_URL, MAIN_NAV, SITE_NAME, TRIAL_URL } from '@/content/site';

const FOCUS =
  'focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-blue-primary';

/**
 * Navigation publique.
 *
 * DEUX ACTIONS À DROITE, ET UNE SEULE EST PLEINE. « Essayer Wousson » est
 * la marche suivante pour qui découvre ; « Se connecter » sert à qui a déjà
 * un compte, et n’a pas besoin d’être criée.
 *
 * Sous 768 px, la navigation passe dans un menu qui s’ouvre sans script ;
 * l’essai reste visible, c’est lui que cherche qui découvre.
 */
export function SiteHeader() {
  return (
    <header className="sticky top-0 z-30 border-b border-blue-light-2 bg-surface/95 backdrop-blur">
      <div className="relative mx-auto w-full max-w-6xl px-4 sm:px-6">
        <div className="flex h-16 items-center justify-between gap-4">
          <Link
            href="/"
            className={`text-lg font-bold tracking-tight ${FOCUS}`}
          >
            {SITE_NAME}
          </Link>

          <nav
            aria-label="Navigation principale"
            className="hidden md:block md:flex-1"
          >
            <ul className="flex items-center gap-6 lg:gap-8">
              {MAIN_NAV.map((link) => (
                <li key={link.href}>
                  <Link
                    href={link.href}
                    className={`relative text-sm whitespace-nowrap text-blue-primary/80 transition-colors after:absolute after:inset-x-0 after:-bottom-1 after:h-0.5 after:origin-left after:scale-x-0 after:bg-blue-primary after:transition-transform after:duration-300 hover:text-blue-primary hover:after:scale-x-100 ${FOCUS}`}
                  >
                    {link.label}
                  </Link>
                </li>
              ))}
            </ul>
          </nav>

          <div className="flex shrink-0 items-center gap-2 sm:gap-3">
            <a
              href={APP_URL}
              className={`hidden min-h-11 items-center rounded-control px-3 text-sm font-medium text-blue-primary transition-colors hover:bg-blue-lightest md:inline-flex ${FOCUS}`}
            >
              Se connecter
            </a>
            <a
              href={TRIAL_URL}
              target="_blank"
              rel="noopener noreferrer"
              className={`inline-flex min-h-11 items-center rounded-control bg-blue-primary px-4 text-sm font-medium whitespace-nowrap text-surface transition-all hover:-translate-y-0.5 hover:bg-blue-primary/90 hover:shadow-raised ${FOCUS}`}
            >
              Essayer Wousson
            </a>

            <MobileMenu>
              <nav aria-label="Navigation principale, mobile">
                <ul className="px-4 py-3">
                  {MAIN_NAV.map((link) => (
                    <li key={link.href}>
                      <Link
                        href={link.href}
                        className="flex min-h-12 items-center border-b border-blue-lightest text-base text-blue-primary"
                      >
                        {link.label}
                      </Link>
                    </li>
                  ))}
                  <li>
                    <a
                      href={APP_URL}
                      className="flex min-h-12 items-center text-base font-medium text-blue-primary"
                    >
                      Se connecter
                    </a>
                  </li>
                </ul>
              </nav>
            </MobileMenu>
          </div>
        </div>
      </div>
    </header>
  );
}
