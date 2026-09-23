'use client';

import { useEffect } from 'react';

/** Écart entre deux éléments qui entrent à l’écran ensemble. */
const STAGGER_MS = 90;

const HIDDEN =
  '[data-reveal]:not(.is-visible), [data-reveal-group] > :not(.is-visible)';

/**
 * Posé en tête de page, avant le premier rendu : le contenu à révéler est
 * caché dès l’affichage, au lieu d’apparaître puis de disparaître. Rien
 * n’est caché si le visiteur a demandé moins de mouvement.
 */
export const REVEAL_BOOTSTRAP =
  "try{if(!matchMedia('(prefers-reduced-motion: reduce)').matches)" +
  "document.documentElement.classList.add('js-reveal')}catch(e){}";

/**
 * Le mouvement du site : l’apparition au défilement et l’ombre de
 * l’en-tête. Aucun rendu, deux écouteurs.
 */
export function Motion() {
  useEffect(() => {
    const root = document.documentElement;
    const onScroll = () =>
      root.toggleAttribute('data-scrolled', window.scrollY > 8);
    onScroll();
    window.addEventListener('scroll', onScroll, { passive: true });
    return () => window.removeEventListener('scroll', onScroll);
  }, []);

  useEffect(() => {
    const root = document.documentElement;
    if (!root.classList.contains('js-reveal')) return;

    const observer = new IntersectionObserver(
      (entries) => {
        let order = 0;
        for (const entry of entries) {
          if (!entry.isIntersecting) continue;
          const target = entry.target as HTMLElement;
          if (target.parentElement?.hasAttribute('data-reveal-group')) {
            target.style.setProperty(
              '--reveal-delay',
              `${order++ * STAGGER_MS}ms`,
            );
          }
          target.classList.add('is-visible');
          observer.unobserve(target);
        }
      },
      { rootMargin: '0px 0px -8% 0px' },
    );

    // Observer deux fois le même élément ne fait rien : on peut rebalayer.
    const scan = () =>
      document
        .querySelectorAll<HTMLElement>(HIDDEN)
        .forEach((target) => observer.observe(target));

    // L’en-tête ne se recharge pas d’une page à l’autre, le contenu si :
    // une page arrivée après ce balayage resterait cachée pour toujours.
    const mutations = new MutationObserver(scan);
    mutations.observe(document.body, { childList: true, subtree: true });

    scan();
    root.classList.add('reveal-ready');
    return () => {
      mutations.disconnect();
      observer.disconnect();
    };
  }, []);

  return null;
}
