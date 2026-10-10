import Link from 'next/link';

import { LanguageSwitch } from '@/components/language-switch';
import { MobileMenu } from '@/components/mobile-menu';
import { NavMenu } from '@/components/nav-menu';
import { content, languageNames } from '@/content';
import { APP_URL, SITE_NAME } from '@/content/site';
import { type Locale, localePath } from '@/i18n/locale';

const FOCUS =
  'focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-blue-primary';

/**
 * Navigation publique. Sous 768 px, elle passe dans un menu qui s’ouvre
 * sans script, avec le choix de la langue.
 */
export function SiteHeader({ locale }: { locale: Locale }) {
  const c = content(locale);
  const t = c.pages.chrome;

  return (
    <header className="site-header sticky top-0 z-30 border-b border-blue-light-2 bg-surface/90 backdrop-blur">
      <div className="relative mx-auto w-full max-w-6xl px-4 sm:px-6">
        <div className="flex h-16 items-center justify-between gap-4">
          <Link
            href={localePath(locale, '/')}
            className={`text-lg font-bold tracking-tight ${FOCUS}`}
          >
            {SITE_NAME}
          </Link>

          <nav aria-label={t.mainNav} className="hidden md:block md:flex-1">
            <ul className="flex items-center gap-6 lg:gap-8">
              {c.mainNav.map((link) => (
                <li key={link.href}>
                  {link.children ? (
                    <NavMenu
                      label={link.label}
                      items={link.children.map((child) => ({
                        ...child,
                        href: localePath(locale, child.href),
                      }))}
                      focus={FOCUS}
                    />
                  ) : (
                    <Link
                      href={localePath(locale, link.href)}
                      className={`relative text-sm whitespace-nowrap text-blue-primary/80 transition-colors after:absolute after:inset-x-0 after:-bottom-1 after:h-0.5 after:origin-left after:scale-x-0 after:bg-blue-primary after:transition-transform after:duration-300 hover:text-blue-primary hover:after:scale-x-100 ${FOCUS}`}
                    >
                      {link.label}
                    </Link>
                  )}
                </li>
              ))}
            </ul>
          </nav>

          <div className="flex shrink-0 items-center gap-2 sm:gap-3">
            <LanguageSwitch
              locale={locale}
              label={t.languageSwitch}
              names={languageNames()}
              className="hidden md:block"
            />
            <a
              href={APP_URL}
              className={`hidden min-h-11 items-center rounded-control px-3 text-sm font-medium text-blue-primary transition-colors hover:bg-blue-lightest md:inline-flex ${FOCUS}`}
            >
              {t.signIn}
            </a>
            {/* L’inscription en libre-service (ADR-023) : l’essai ne passe
                plus par une conversation avec l’éditeur. */}
            <a
              href={c.trialUrl}
              className={`hidden min-h-11 items-center rounded-control bg-blue-primary px-4 text-sm font-medium text-surface transition-[scale,box-shadow] duration-200 ease-out hover:scale-[1.03] hover:shadow-raised active:scale-[0.98] md:inline-flex ${FOCUS}`}
            >
              {t.tryWousson}
            </a>

            <MobileMenu label={t.menu}>
              <nav aria-label={t.mainNavMobile}>
                <ul className="px-4 py-3">
                  {c.mainNav.map((link) => (
                    <li key={link.href}>
                      {link.children ? (
                        <>
                          <p className="flex min-h-12 items-center text-sm font-bold text-blue-primary/80">
                            {link.label}
                          </p>
                          <ul className="border-b border-blue-lightest pb-2 pl-4">
                            {link.children.map((child) => (
                              <li key={child.href}>
                                <Link
                                  href={localePath(locale, child.href)}
                                  className="flex min-h-11 items-center text-base text-blue-primary"
                                >
                                  {child.label}
                                </Link>
                              </li>
                            ))}
                          </ul>
                        </>
                      ) : (
                        <Link
                          href={localePath(locale, link.href)}
                          className="flex min-h-12 items-center border-b border-blue-lightest text-base text-blue-primary"
                        >
                          {link.label}
                        </Link>
                      )}
                    </li>
                  ))}
                  <li>
                    <a
                      href={APP_URL}
                      className="flex min-h-12 items-center border-b border-blue-lightest text-base font-medium text-blue-primary"
                    >
                      {t.signIn}
                    </a>
                  </li>
                  <li>
                    <a
                      href={c.trialUrl}
                      className="flex min-h-12 items-center border-b border-blue-lightest text-base font-bold text-blue-primary"
                    >
                      {t.tryWousson}
                    </a>
                  </li>
                </ul>
              </nav>
              <LanguageSwitch
                locale={locale}
                label={t.languageSwitch}
                names={languageNames()}
                className="px-3 pb-3"
              />
            </MobileMenu>
          </div>
        </div>
      </div>
    </header>
  );
}
