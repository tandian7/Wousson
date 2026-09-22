import Link from 'next/link';

import { LanguageSwitch } from '@/components/language-switch';
import { content, languageNames } from '@/content';
import { PUBLISHER } from '@/content/legal';
import { APP_URL, SITE_NAME } from '@/content/site';
import { type Locale, localePath } from '@/i18n/locale';

/**
 * Pied de page.
 *
 * QUATRE COLONNES : le produit, les ressources, l’entreprise, le légal.
 * Une liste plate obligeait à lire dix libellés pour en trouver un ; des
 * en-têtes permettent de viser la bonne colonne d’abord.
 */
export function SiteFooter({ locale }: { locale: Locale }) {
  const year = new Date().getFullYear();
  const c = content(locale);
  const t = c.pages.chrome;

  return (
    <footer className="border-t border-blue-light-2 bg-blue-lightest">
      <div className="mx-auto w-full max-w-6xl px-4 py-12 sm:px-6">
        <div className="grid gap-10 sm:grid-cols-2 lg:grid-cols-5">
          <div className="lg:col-span-1">
            <p className="text-lg font-bold">{SITE_NAME}</p>
            <p className="mt-2 text-sm leading-relaxed text-blue-primary/75">
              {t.footerTagline}
            </p>
            <ul className="mt-4 space-y-2 text-sm font-medium">
              <li>
                <a
                  href={c.trialUrl}
                  target="_blank"
                  rel="noopener noreferrer"
                  className="text-blue-primary underline underline-offset-4 hover:no-underline"
                >
                  {t.footerWhatsapp}
                </a>
              </li>
              <li>
                <a
                  href={APP_URL}
                  className="text-blue-primary underline underline-offset-4 hover:no-underline"
                >
                  {t.signIn}
                </a>
              </li>
            </ul>
          </div>

          {c.footerColumns.map((column) => (
            <nav key={column.title} aria-label={column.title}>
              <h2 className="text-sm font-semibold text-blue-primary/70">
                {column.title}
              </h2>
              <ul className="mt-3 space-y-2">
                {column.links.map((link) => (
                  <li key={link.href}>
                    <Link
                      href={localePath(locale, link.href)}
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

        <div className="mt-10 flex flex-wrap items-center justify-between gap-4 border-t border-blue-light-2 pt-6">
          <p className="text-xs text-blue-primary/60">
            © {year} {SITE_NAME}, {t.publishedBy} {PUBLISHER.name}
          </p>
          <LanguageSwitch
            locale={locale}
            label={t.languageSwitch}
            names={languageNames()}
          />
        </div>
      </div>
    </footer>
  );
}
