'use client';

import Link from 'next/link';
import { usePathname } from 'next/navigation';
import { useEffect, useRef } from 'react';

import type { NavLink } from '@/content/site';

/**
 * Une entrée de la barre qui ouvre une liste au lieu d’une page :
 * « Ressources » mène directement au guide ou au centre d’aide.
 *
 * Un `<details>`, comme le menu mobile : il s’ouvre sans script. Le script
 * le referme après une navigation, sur un clic ailleurs et sur Échap.
 */
export function NavMenu({
  label,
  items,
  focus,
}: {
  label: string;
  /** Les chemins sont déjà dans la langue de la page. */
  items: readonly NavLink[];
  focus: string;
}) {
  const pathname = usePathname();
  const ref = useRef<HTMLDetailsElement>(null);

  useEffect(() => {
    if (ref.current) ref.current.open = false;
  }, [pathname]);

  useEffect(() => {
    const close = (event: Event) => {
      const menu = ref.current;
      if (!menu?.open) return;
      if (event instanceof KeyboardEvent) {
        if (event.key !== 'Escape') return;
        menu.open = false;
        menu.querySelector('summary')?.focus();
        return;
      }
      if (!menu.contains(event.target as Node)) menu.open = false;
    };
    document.addEventListener('click', close);
    document.addEventListener('keydown', close);
    return () => {
      document.removeEventListener('click', close);
      document.removeEventListener('keydown', close);
    };
  }, []);

  return (
    <details ref={ref} className="nav-menu group relative">
      <summary
        className={`flex cursor-pointer items-center gap-1.5 text-sm whitespace-nowrap text-blue-primary/80 transition-colors hover:text-blue-primary ${focus}`}
      >
        {label}
        <svg
          aria-hidden="true"
          viewBox="0 0 12 12"
          className="size-3 fill-none stroke-current stroke-2 transition-transform duration-200 group-open:rotate-180"
        >
          <path d="M2.5 4.5 6 8l3.5-3.5" />
        </svg>
      </summary>
      <ul className="absolute top-full left-0 z-40 mt-4 w-56 rounded-card border border-blue-light-2 bg-surface py-2 shadow-raised">
        {items.map((item) => (
          <li key={item.href}>
            <Link
              href={item.href}
              className="block px-5 py-2.5 text-sm text-blue-primary transition-colors hover:bg-blue-lightest focus-visible:outline-2 focus-visible:-outline-offset-2 focus-visible:outline-blue-primary"
            >
              {item.label}
            </Link>
          </li>
        ))}
      </ul>
    </details>
  );
}
