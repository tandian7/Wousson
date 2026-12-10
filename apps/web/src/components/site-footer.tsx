import Link from 'next/link';

import { LanguageSwitch } from '@/components/language-switch';
import { content, languageNames } from '@/content';
import { PUBLISHER, WHATSAPP_DISPLAY } from '@/content/legal';
import { SITE_NAME } from '@/content/site';
import { type Locale, localePath } from '@/i18n/locale';

/** Pied de page : la marque et les contacts, puis le plan du site. */
export function SiteFooter({ locale }: { locale: Locale }) {
  const year = new Date().getFullYear();
  const c = content(locale);
  const t = c.pages.chrome;

  return (
    <footer className="border-t border-blue-light-2">
      <div className="mx-auto w-full max-w-6xl px-4 py-12 sm:px-6">
        <div className="grid gap-10 sm:grid-cols-2 lg:grid-cols-4">
          <div>
            <p className="text-lg font-bold">{SITE_NAME}</p>
            <p className="mt-2 text-sm leading-relaxed text-blue-primary/80">
              {t.footerTagline}
            </p>
            <ul className="mt-4 space-y-2 text-sm font-medium">
              <li>
                <a
                  href={c.whatsappUrl}
                  target="_blank"
                  rel="noopener noreferrer"
                  className="text-blue-primary underline underline-offset-4 hover:no-underline"
                >
                  {t.footerWhatsapp}
                </a>
              </li>
              <li>
                <a
                  href={`mailto:${PUBLISHER.email}`}
                  className="text-blue-primary underline underline-offset-4 hover:no-underline"
                >
                  {PUBLISHER.email}
                </a>
              </li>
              <li>
                <a
                  href={`tel:${PUBLISHER.whatsapp}`}
                  className="text-blue-primary underline underline-offset-4 hover:no-underline"
                >
                  {WHATSAPP_DISPLAY}
                </a>
              </li>
            </ul>
          </div>

          {c.footerColumns.map((column) => (
            <nav key={column.title} aria-label={column.title}>
              <h2 className="text-sm font-bold">{column.title}</h2>
              <ul className="mt-3 space-y-2">
                {column.links.map((link) => (
                  <li key={link.href}>
                    <Link
                      href={localePath(locale, link.href)}
                      className="link-trace text-sm text-blue-primary/80 transition-colors hover:text-blue-primary"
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
          <p className="text-xs text-blue-primary/80">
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
