'use client';

import { usePathname } from 'next/navigation';
import { type ReactNode, useEffect, useRef } from 'react';

/**
 * Menu mobile : un `<details>`, qui s’ouvre et se ferme sans script.
 *
 * Le script ne fait qu’une chose : refermer le menu après une navigation.
 * L’en-tête ne se recharge pas d’une page à l’autre, et un menu resté
 * ouvert cacherait la page qu’on vient de demander.
 */
export function MobileMenu({
  label,
  children,
}: {
  label: string;
  children: ReactNode;
}) {
  const pathname = usePathname();
  const ref = useRef<HTMLDetailsElement>(null);

  useEffect(() => {
    if (ref.current) ref.current.open = false;
  }, [pathname]);

  return (
    <details ref={ref} className="mobile-menu group md:hidden">
      <summary
        aria-label={label}
        className="inline-flex size-11 cursor-pointer items-center justify-center rounded-control text-blue-primary transition-colors hover:bg-blue-lightest focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-blue-primary"
      >
        <svg
          aria-hidden="true"
          viewBox="0 0 24 24"
          className="size-6 fill-none stroke-current stroke-2"
          strokeLinecap="round"
        >
          <path
            className="origin-center transition-transform duration-300 group-open:translate-y-[5px] group-open:rotate-45"
            d="M4 7h16"
          />
          <path
            className="transition-opacity duration-300 group-open:opacity-0"
            d="M4 12h16"
          />
          <path
            className="origin-center transition-transform duration-300 group-open:-translate-y-[5px] group-open:-rotate-45"
            d="M4 17h16"
          />
        </svg>
      </summary>
      <div className="absolute inset-x-0 top-full border-b border-blue-light-2 bg-surface shadow-raised">
        {children}
      </div>
    </details>
  );
}
