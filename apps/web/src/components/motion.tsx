'use client';

import { useEffect } from 'react';

/**
 * L’ombre de l’en-tête, dès qu’on a défilé (`globals.css`). Aucun rendu,
 * un écouteur.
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

  return null;
}
