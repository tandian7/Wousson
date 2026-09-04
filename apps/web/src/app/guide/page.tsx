import type { Metadata } from 'next';

import { Container, LinkCard, Section, SectionHeading } from '@/components/ui';
import { GUIDE_JOURNEYS, type GuideAudience } from '@/content/guide';

export const metadata: Metadata = {
  title: "Guide d'utilisation",
  description:
    'Les parcours de Wousson, étape par étape : démarrer, saisir la ' +
    'collecte, suivre les stocks, lire les indicateurs.',
  alternates: { canonical: '/guide' },
};

/**
 * L'ordre de lecture.
 *
 * PAR RÔLE, ET DANS CET ORDRE. On commence par ce que tout le monde fait,
 * puis on descend vers ce qui est réservé. Un agent trouve sa section sans
 * traverser des écrans auxquels il n'a pas accès.
 */
const AUDIENCE_ORDER: readonly GuideAudience[] = [
  'Tous',
  'Agent terrain',
  'Gestionnaire',
  'Responsable',
];

const AUDIENCE_INTRO: Record<GuideAudience, string> = {
  Tous: 'À lire en premier, quel que soit votre rôle.',
  'Agent terrain': 'La saisie quotidienne, sur le terrain.',
  Gestionnaire: 'Le suivi d’une ferme : stocks, ventes et dépenses.',
  Responsable: "Le pilotage de l'organisation et de ses fermes.",
};

export default function GuidePage() {
  return (
    <>
      <section className="border-b border-blue-light-2 bg-blue-lightest py-16 sm:py-20">
        <Container>
          <SectionHeading
            as="h1"
            title="Guide d'utilisation"
            lead="Treize parcours, chacun mené du premier écran au résultat. Ils décrivent le produit tel qu'il fonctionne, pas tel qu'il devrait fonctionner."
          />
        </Container>
      </section>

      {AUDIENCE_ORDER.map((audience, index) => {
        const journeys = GUIDE_JOURNEYS.filter(
          (journey) => journey.audience === audience,
        );

        if (journeys.length === 0) {
          return null;
        }

        return (
          <Section key={audience} tone={index % 2 === 1 ? 'tinted' : 'plain'}>
            <SectionHeading title={audience} lead={AUDIENCE_INTRO[audience]} />
            <ul className="mt-10 grid gap-6 sm:grid-cols-2">
              {journeys.map((journey) => (
                <LinkCard
                  key={journey.slug}
                  href={`/guide/${journey.slug}`}
                  title={journey.title}
                  description={journey.summary}
                  meta={`${journey.steps.length} étapes`}
                />
              ))}
            </ul>
          </Section>
        );
      })}
    </>
  );
}
