import type { Metadata } from 'next';

import { Container, LinkCard, Section, SectionHeading } from '@/components/ui';
import { HELP_CATEGORIES } from '@/content/help';

export const metadata: Metadata = {
  title: "Centre d'aide",
  description:
    'Réponses aux questions qui reviennent : connexion, cheptel, ' +
    'collecte, stocks, finances, utilisateurs.',
  alternates: { canonical: '/centre-aide' },
};

export default function HelpPage() {
  const articleCount = HELP_CATEGORIES.reduce(
    (total, category) => total + category.articles.length,
    0,
  );

  return (
    <>
      <section className="border-b border-blue-light-2 bg-blue-lightest py-16 sm:py-20">
        <Container>
          <SectionHeading
            as="h1"
            title="Centre d'aide"
            lead={`${articleCount} réponses, classées par situation. Chacune décrit ce que le produit fait réellement, y compris quand il refuse une opération.`}
          />
        </Container>
      </section>

      <Section>
        {/*
          Pas de champ de recherche : il exigerait du JavaScript et un index,
          pour parcourir dix catégories qu'un œil balaie plus vite. La
          recherche du navigateur suffit sur une page de détail.
        */}
        <ul className="grid gap-6 sm:grid-cols-2">
          {HELP_CATEGORIES.map((category) => (
            <LinkCard
              key={category.slug}
              href={`/centre-aide/${category.slug}`}
              title={category.title}
              description={category.summary}
              meta={`${category.articles.length} réponse${
                category.articles.length > 1 ? 's' : ''
              }`}
            />
          ))}
        </ul>
      </Section>

      <Section tone="tinted">
        <SectionHeading
          title="Vous ne trouvez pas votre réponse ?"
          lead="Le guide d'utilisation décrit les parcours complets, étape par étape. Depuis l'application, l'écran Centre d'aide permet de signaler un problème à l'administrateur de la plateforme."
        />
      </Section>
    </>
  );
}
