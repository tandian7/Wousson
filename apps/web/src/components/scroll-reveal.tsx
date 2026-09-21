'use client';

import { usePathname } from 'next/navigation';
import { useEffect } from 'react';

const SELECTOR = '[data-reveal], [data-reveal-group]';

/**
 * Fait apparaître au défilement les éléments marqués `data-reveal`.
 *
 * Ce qui est déjà à l’écran au chargement est marqué visible AVANT que le
 * masquage ne s’active : le haut de page ne clignote jamais. Relancé à
 * chaque changement de page, puisque le layout, lui, ne se recharge pas.
 */
export function ScrollReveal() {
  const pathname = usePathname();

  useEffect(() => {
    const elements = Array.from(
      document.querySelectorAll<HTMLElement>(SELECTOR),
    ).filter((element) => !element.hasAttribute('data-revealed'));

    const reveal = (element: Element) =>
      element.setAttribute('data-revealed', '');

    for (const element of elements) {
      if (element.getBoundingClientRect().top < window.innerHeight) {
        reveal(element);
      }
    }
    document.documentElement.classList.add('reveal-ready');

    const observer = new IntersectionObserver(
      (entries) => {
        for (const entry of entries) {
          if (entry.isIntersecting) {
            reveal(entry.target);
            observer.unobserve(entry.target);
          }
        }
      },
      { rootMargin: '0px 0px -10% 0px' },
    );
    for (const element of elements) {
      if (!element.hasAttribute('data-revealed')) observer.observe(element);
    }
    return () => observer.disconnect();
  }, [pathname]);

  return null;
}
