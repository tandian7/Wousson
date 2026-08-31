import type { Metadata } from 'next';
import { notFound } from 'next/navigation';

import { ActionLink, Breadcrumb, Container, Section } from '@/components/ui';
import { GUIDE_JOURNEYS, findGuideJourney } from '@/content/guide';

type PageProps = {
  params: Promise<{ parcours: string }>;
};

export function generateStaticParams() {
  return GUIDE_JOURNEYS.map((journey) => ({ parcours: journey.slug }));
}

export async function generateMetadata({
  params,
}: PageProps): Promise<Metadata> {
  const { parcours } = await params;
  const journey = findGuideJourney(parcours);

  if (!journey) {
    return { title: 'Parcours introuvable' };
  }

  return {
    title: journey.title,
    description: journey.summary,
    alternates: { canonical: `/guide/${journey.slug}` },
  };
}

export default async function GuideJourneyPage({ params }: PageProps) {
  const { parcours } = await params;
  const journey = findGuideJourney(parcours);

  if (!journey) {
    notFound();
  }

  const position = GUIDE_JOURNEYS.findIndex(
    (item) => item.slug === journey.slug,
  );
  const previous = position > 0 ? GUIDE_JOURNEYS[position - 1] : undefined;
  const next =
    position < GUIDE_JOURNEYS.length - 1
      ? GUIDE_JOURNEYS[position + 1]
      : undefined;

  return (
    <>
      <section className="border-b border-blue-light-2 bg-blue-lightest py-12 sm:py-16">
        <Container>
          <Breadcrumb
            items={[
              { href: '/ressources', label: 'Ressources' },
              { href: '/guide', label: "Guide d'utilisation" },
              { href: `/guide/${journey.slug}`, label: journey.title },
            ]}
          />
          <p className="mt-4 text-xs font-medium tracking-wide text-blue-primary/60 uppercase">
            {journey.audience}
          </p>
          <h1 className="mt-1 text-3xl font-bold tracking-tight sm:text-4xl">
            {journey.title}
          </h1>
          <p className="mt-4 max-w-3xl text-lg leading-relaxed text-blue-primary/75">
            {journey.summary}
          </p>
        </Container>
      </section>

      <Section>
        {/*
          Une liste ordonnée, et pas des cartes : ces étapes se suivent dans
          l'ordre. Le numéro est porté par le balisage, donc lu à voix haute
          par un lecteur d'écran comme il est vu à l'œil.
        */}
        <ol className="max-w-3xl space-y-8">
          {journey.steps.map((step, index) => (
            <li key={step.title} className="flex gap-4">
              <span
                aria-hidden="true"
                className="flex h-8 w-8 shrink-0 items-center justify-center rounded-full bg-blue-primary text-sm font-bold text-surface"
              >
                {index + 1}
              </span>
              <div>
                <h2 className="text-lg font-bold">{step.title}</h2>
                <div className="mt-2 space-y-3 leading-relaxed text-blue-primary/80">
                  {step.body.map((paragraph) => (
                    <p key={paragraph}>{paragraph}</p>
                  ))}
                </div>
              </div>
            </li>
          ))}
        </ol>

        <nav
          aria-label="Parcours voisins"
          className="mt-12 flex flex-wrap gap-3 border-t border-blue-light-2 pt-8"
        >
          {previous ? (
            <ActionLink href={`/guide/${previous.slug}`} variant="secondary">
              {previous.title}
            </ActionLink>
          ) : null}
          {next ? (
            <ActionLink href={`/guide/${next.slug}`} variant="secondary">
              {next.title}
            </ActionLink>
          ) : null}
          <ActionLink href="/guide" variant="secondary">
            Tous les parcours
          </ActionLink>
        </nav>
      </Section>
    </>
  );
}
