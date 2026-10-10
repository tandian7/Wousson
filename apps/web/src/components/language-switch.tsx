'use client';

import { usePathname } from 'next/navigation';

import { LOCALES, type Locale, basePath, localePath } from '@/i18n/locale';

/**
 * « FR | EN » : la même page, dans l’autre langue.
 *
 * Un lien ordinaire, pas un script : il fonctionne sans JavaScript, se
 * partage, et un robot le suit. Les deux langues ont les mêmes chemins,
 * donc la page d’en face existe toujours (`content/index.ts` y veille).
 *
 * Le chemin vient de l’adresse courante : ce composant est le seul du site
 * à dépendre de la page où il est affiché, d’où `use client`.
 */
export function LanguageSwitch({
  locale,
  label,
  names,
  className = '',
}: {
  locale: Locale;
  /** Le nom du sélecteur, pour un lecteur d’écran. */
  label: string;
  /** Chaque langue écrite dans sa propre langue. */
  names: Readonly<Record<Locale, string>>;
  className?: string;
}) {
  const path = basePath(usePathname() ?? '/');

  return (
    <nav aria-label={label} className={className}>
      <ul className="flex items-center gap-1 text-sm">
        {LOCALES.map((target, index) => {
          const current = target === locale;
          const href = withSlash(localePath(target, path));
          const name = names[target];

          return (
            <li key={target} className="flex items-center gap-1">
              {index > 0 ? (
                <span aria-hidden="true" className="text-blue-light">
                  |
                </span>
              ) : null}
              <a
                href={href}
                hrefLang={target}
                lang={target}
                aria-label={name}
                aria-current={current ? 'true' : undefined}
                className={`inline-flex min-h-11 min-w-8 items-center justify-center rounded-control px-1.5 uppercase transition-colors focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-blue-primary ${
                  current
                    ? 'font-bold text-blue-primary'
                    : 'text-blue-primary/80 hover:bg-blue-lightest hover:text-blue-primary'
                }`}
              >
                {target}
              </a>
            </li>
          );
        })}
      </ul>
    </nav>
  );
}

/** `trailingSlash: true` : sans lui, chaque changement passe par un 308. */
function withSlash(path: string): string {
  return path.endsWith('/') ? path : `${path}/`;
}
