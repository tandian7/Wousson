import type { Metadata } from 'next';

import { RootDocument, rootViewport } from '@/components/root-document';
import { NotFoundContent } from '@/views/not-found';

export const metadata: Metadata = {
  title: 'Page introuvable | Page not found',
  robots: { index: false, follow: true },
};

export const viewport = rootViewport;

/**
 * La page 404 du site entier.
 *
 * Deux mises en page racines (une par langue) ne laissent pas de place à
 * un `not-found.tsx` commun : Next demande alors ce fichier, qui porte son
 * propre document. Le cadre est français, langue par défaut du site ; le
 * contenu parle aux deux langues.
 */
export default function GlobalNotFound() {
  return (
    <RootDocument locale="fr">
      <NotFoundContent />
    </RootDocument>
  );
}
