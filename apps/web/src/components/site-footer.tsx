import Link from 'next/link';

import { PUBLISHER } from '@/content/legal';
import { APP_URL, FOOTER_COLUMNS, SITE_NAME } from '@/content/site';

/**
 * Pied de page.
 *
 * QUATRE COLONNES : le produit, les ressources, l'entreprise, le légal.
 * Une liste plate obligeait à lire dix libellés pour en trouver un ; des
 * en-têtes permettent de viser la bonne colonne d'abord.
 *
 * LE CONTACT N'EST PAS INVENTÉ. Aucune adresse n'est affichée tant que
 * l'éditeur n'en a pas fourni une : un courriel qui ne répond pas est pire
 * qu'un lien vers la page qui explique à qui s'adresser.
 */
export function SiteFooter() {
  const year = new Date().getFullYear();

  return (
    <footer className="border-t border-blue-light-2 bg-blue-lightest">
      <div className="mx-auto w-full max-w-5xl px-6 py-12">
        <div className="grid gap-10 sm:grid-cols-2 lg:grid-cols-5">
          <div className="lg:col-span-1">
            <p className="text-lg font-bold">{SITE_NAME}</p>
            <p className="mt-2 text-sm leading-relaxed text-blue-primary/75">
              Gestion de fermes avicoles pondeuses, conçue pour les
              exploitations avicoles.
            </p>
            <a
              href={APP_URL}
              className="mt-4 inline-block text-sm font-medium text-blue-primary underline"
            >
              Se connecter
            </a>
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
          {year} {SITE_NAME}, édité par {PUBLISHER.name} — {PUBLISHER.place}.
          Produit en construction : les fonctionnalités sont présentées avec
          leur état réel.
        </p>
      </div>
    </footer>
  );
}
