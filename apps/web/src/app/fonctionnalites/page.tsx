import type { Metadata } from 'next';

import {
  Card,
  Container,
  LinkCard,
  Section,
  SectionHeading,
  StatusBadge,
} from '@/components/ui';
import {
  FEATURE_GROUPS,
  FEATURE_PAGES,
  STATUS_LABEL,
} from '@/content/features';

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
  // n'ont pas assez de matière pour une page, pas assez peu pour être tus.
  const inlineGroups = FEATURE_GROUPS.filter((group) => !group.page);

  return (
    <>
      <section className="border-b border-blue-light-2 bg-blue-lightest py-16 sm:py-20">
        <Container>
          <SectionHeading
            as="h1"
            title="Fonctionnalités"
            lead="Sept domaines, reliés entre eux : la ponte se lit rapportée au cheptel, la marge rapportée à l'aliment consommé. Chaque fonctionnalité porte son état réel."
          />
        </Container>
      </section>

      {/* --- Les sept domaines métier ------------------------------------ */}
      <Section>
        <SectionHeading
          title="Ce que vous suivez"
          lead="L'ordre suit la journée d'une ferme : le cheptel d'abord, ce qu'il produit, ce qu'il consomme, puis l'argent."
        />
        <ul className="mt-10 grid gap-6 md:grid-cols-2">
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

      {/* --- Organisation, et ce qui arrive ------------------------------ */}
      {inlineGroups.map((group, index) => (
        <Section key={group.slug} tone={index % 2 === 0 ? 'tinted' : 'plain'}>
          <div id={group.slug} className="scroll-mt-24">
            <SectionHeading title={group.title} lead={group.intro} />
            <div className="mt-10 grid gap-6 md:grid-cols-2">
              {group.features.map((feature) => (
                <Card key={feature.slug} as="article">
                  <StatusBadge
                    label={STATUS_LABEL[feature.status]}
                    tone={feature.status}
                  />
                  <h3 className="mt-3 text-lg font-bold">{feature.title}</h3>
                  <p className="mt-2 leading-relaxed text-blue-primary/75">
                    {feature.summary}
                  </p>
                  <ul className="mt-4 space-y-2">
                    {feature.details.map((detail) => (
                      <li
                        key={detail}
                        className="flex gap-2 text-sm leading-relaxed text-blue-primary/75"
                      >
                        <span
                          aria-hidden="true"
                          className="mt-2 h-1 w-1 shrink-0 rounded-full bg-blue-primary/40"
                        />
                        <span>{detail}</span>
                      </li>
                    ))}
                  </ul>
                </Card>
              ))}
            </div>
          </div>
        </Section>
      ))}
    </>
  );
}
