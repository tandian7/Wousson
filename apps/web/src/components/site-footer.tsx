import Link from 'next/link';

import { PUBLISHER } from '@/content/legal';
import { APP_URL, FOOTER_COLUMNS, SITE_NAME, TRIAL_URL } from '@/content/site';

/**
 * Pied de page.
 *
 * QUATRE COLONNES : le produit, les ressources, l’entreprise, le légal.
 * Une liste plate obligeait à lire dix libellés pour en trouver un ; des
 * en-têtes permettent de viser la bonne colonne d’abord.
 */
export function SiteFooter() {
  const year = new Date().getFullYear();

  return (
    <footer className="border-t border-blue-light-2 bg-blue-lightest">
      <div className="mx-auto w-full max-w-6xl px-4 py-12 sm:px-6">
        <div className="grid gap-10 sm:grid-cols-2 lg:grid-cols-5">
          <div className="lg:col-span-1">
            <p className="text-lg font-bold">{SITE_NAME}</p>
            <p className="mt-2 text-sm leading-relaxed text-blue-primary/75">
              Gestion de fermes avicoles pondeuses, pour la Guinée et l’Afrique
              de l’Ouest.
            </p>
            <ul className="mt-4 space-y-2 text-sm font-medium">
              <li>
                <a
                  href={TRIAL_URL}
                  target="_blank"
                  rel="noopener noreferrer"
                  className="text-blue-primary underline underline-offset-4 hover:no-underline"
                >
                  Nous écrire sur WhatsApp
                </a>
              </li>
              <li>
                <a
                  href={APP_URL}
                  className="text-blue-primary underline underline-offset-4 hover:no-underline"
                >
                  Se connecter
                </a>
              </li>
            </ul>
          </div>

          {FOOTER_COLUMNS.map((column) => (
            <nav key={column.title} aria-label={column.title}>
              <h2 className="text-xs font-medium tracking-wide text-blue-primary/60 uppercase">
                {column.title}
              </h2>
              <ul className="mt-3 space-y-2">
                {column.links.map((link) => (
                  <li key={link.href}>
                    <Link
                      href={link.href}
                      className="text-sm text-blue-primary/80 transition-colors hover:text-blue-primary"
                    >
                      {link.label}
                    </Link>
                  </li>
                ))}
              </ul>
            </nav>
          ))}
        </div>

        <p className="mt-10 border-t border-blue-light-2 pt-6 text-xs text-blue-primary/60">
          © {year} {SITE_NAME}, édité par {PUBLISHER.name} — {PUBLISHER.place}.
        </p>
      </div>
    </footer>
  );
}
