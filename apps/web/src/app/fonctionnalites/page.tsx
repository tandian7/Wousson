import type { Metadata } from 'next';

import { FeatureCard } from '@/components/feature-card';
import { LinkCard, PageHeader, Section, SectionHeading } from '@/components/ui';
import { FEATURE_GROUPS, FEATURE_PAGES } from '@/content/features';
import { PHOTOS } from '@/content/photos';

export const metadata: Metadata = {
  title: 'Fonctionnalités',
  description:
    "Cheptel, production d'œufs, aliment et stocks, dépenses et ventes, " +
    'créances, pièces, indicateurs et marges : ce que Wousson suit ' +
    'réellement.',
  alternates: { canonical: '/fonctionnalites' },
};

export default function FeaturesPage() {
  // Les domaines sans page propre restent affichés ici, en entier : ils
  // n’ont pas assez de matière pour une page, pas assez peu pour être tus.
  const inlineGroups = FEATURE_GROUPS.filter((group) => !group.page);

  return (
    <>
      <PageHeader
        title="Fonctionnalités"
        lead="Sept domaines, reliés entre eux : la ponte se lit rapportée au cheptel, la marge rapportée à l’aliment consommé."
        photo={PHOTOS.poulailler}
      />

      <Section>
        <SectionHeading
          title="Ce que vous suivez"
          lead="L’ordre suit la journée d’une ferme : le cheptel d’abord, ce qu’il produit, ce qu’il consomme, puis l’argent."
        />
        <ul
          className="mt-10 grid gap-6 md:grid-cols-2 lg:grid-cols-3"
          data-reveal-group=""
        >
          {FEATURE_PAGES.map((group) => (
            <LinkCard
              key={group.slug}
              href={`/fonctionnalites/${group.slug}`}
              title={group.title}
              description={group.intro}
              meta={`${group.features.length} fonctionnalités`}
            />
          ))}
        </ul>
      </Section>

      {inlineGroups.map((group, index) => (
        <Section key={group.slug} tone={index % 2 === 0 ? 'tinted' : 'plain'}>
          <div id={group.slug} className="scroll-mt-24">
            <SectionHeading title={group.title} lead={group.intro} />
            <div
              className="mt-10 grid gap-6 md:grid-cols-2 lg:grid-cols-3"
              data-reveal-group=""
            >
              {group.features.map((feature) => (
                <FeatureCard key={feature.slug} feature={feature} />
              ))}
            </div>
          </div>
        </Section>
      ))}
    </>
  );
}
