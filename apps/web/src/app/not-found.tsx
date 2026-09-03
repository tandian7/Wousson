import type { Metadata } from 'next';

import { ActionLink, Section, SectionHeading } from '@/components/ui';

export const metadata: Metadata = {
  title: 'Page introuvable',
  robots: { index: false, follow: true },
};

/**
 * Page introuvable.
 *
 * ELLE PROPOSE UNE SUITE. Une adresse fausse vient presque toujours d'un
 * lien ancien ou d'une faute de frappe : les trois portes d'entrée du site
 * valent mieux qu'un message d'erreur seul.
 */
export default function NotFound() {
  return (
    <Section>
      <SectionHeading
        as="h1"
        title="Cette page n'existe pas"
        lead="L'adresse demandée est introuvable. Elle a peut-être changé, ou le lien qui vous a mené ici est ancien."
      />
      <div className="mt-8 flex flex-wrap gap-3">
        <ActionLink href="/">Accueil</ActionLink>
        <ActionLink href="/centre-aide" variant="secondary">
          Centre d&apos;aide
        </ActionLink>
        <ActionLink href="/guide" variant="secondary">
          Guide d&apos;utilisation
        </ActionLink>
      </div>
    </Section>
  );
}
