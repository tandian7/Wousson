import type { Metadata } from 'next';
import { notFound } from 'next/navigation';

import {
  ActionLink,
  Breadcrumb,
  Container,
  LinkCard,
  Section,
  SectionHeading,
} from '@/components/ui';
import { content, findGuideJourney } from '@/content';
import type { GuideAudience } from '@/content/guide';
import { type Locale, alternates, localePath } from '@/i18n/locale';

/**
 * L’ordre de lecture.
 *
 * PAR RÔLE, ET DANS CET ORDRE. On commence par ce que tout le monde fait,
 * puis on descend vers ce qui est réservé. Un gestionnaire trouve sa section
 * sans traverser des écrans auxquels il n’a pas accès.
 */
const AUDIENCE_ORDER: readonly GuideAudience[] = ['all', 'manager', 'lead'];

export function guideMetadata(locale: Locale): Metadata {
  const t = content(locale).pages.guide;
  return {
    title: t.meta.title,
    description: t.meta.description,
    alternates: alternates(locale, '/guide'),
  };
}

export function GuidePage({ locale }: { locale: Locale }) {
  const c = content(locale);
  const t = c.pages.guide;

  return (
    <>
      <section className="border-b border-blue-light-2 bg-blue-lightest py-16 sm:py-20">
        <Container>
          <SectionHeading as="h1" title={t.title} lead={t.lead} />
        </Container>
      </section>

      {AUDIENCE_ORDER.map((audience, index) => {
        const journeys = c.guideJourneys.filter(
          (journey) => journey.audience === audience,
        );

        if (journeys.length === 0) {
          return null;
        }

        return (
          <Section key={audience} tone={index % 2 === 1 ? 'tinted' : 'plain'}>
            <SectionHeading
              title={t.audiences[audience].label}
              lead={t.audiences[audience].intro}
            />
            <ul className="mt-10 grid gap-6 sm:grid-cols-2">
              {journeys.map((journey) => (
                <LinkCard
                  key={journey.slug}
                  href={localePath(locale, `/guide/${journey.slug}`)}
                  title={journey.title}
                  description={journey.summary}
                  meta={t.steps(journey.steps.length)}
                />
              ))}
            </ul>
          </Section>
        );
      })}
    </>
  );
}

export function guideJourneyParams(locale: Locale) {
  return content(locale).guideJourneys.map((journey) => ({
    parcours: journey.slug,
  }));
}

export function guideJourneyMetadata(locale: Locale, slug: string): Metadata {
  const c = content(locale);
  const journey = findGuideJourney(c, slug);

  if (!journey) {
    return { title: c.pages.guide.notFound };
  }

  return {
    title: journey.title,
    description: journey.summary,
    alternates: alternates(locale, `/guide/${journey.slug}`),
  };
}

export function GuideJourneyPage({
  locale,
  slug,
}: {
  locale: Locale;
  slug: string;
}) {
  const c = content(locale);
  const t = c.pages.guide;
  const l = (path: string) => localePath(locale, path);
  const journey = findGuideJourney(c, slug);

  if (!journey) {
    notFound();
  }

  const journeys = c.guideJourneys;
  const position = journeys.findIndex((item) => item.slug === journey.slug);
  const previous = position > 0 ? journeys[position - 1] : undefined;
  const next =
    position < journeys.length - 1 ? journeys[position + 1] : undefined;

  return (
    <>
      <section className="border-b border-blue-light-2 bg-blue-lightest py-12 sm:py-16">
        <Container>
          <Breadcrumb
            label={c.pages.chrome.breadcrumb}
            items={[
              { href: l('/ressources'), label: c.pages.resources.meta.title },
              { href: l('/guide'), label: t.title },
              { href: l(`/guide/${journey.slug}`), label: journey.title },
            ]}
          />
          <p className="mt-4 text-sm font-semibold text-blue-primary/70">
            {t.audiences[journey.audience].label}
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
          l’ordre. Le numéro est porté par le balisage, donc lu à voix haute
          par un lecteur d’écran comme il est vu à l’œil.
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
          aria-label={t.neighbours}
          className="mt-12 flex flex-wrap gap-3 border-t border-blue-light-2 pt-8"
        >
          {previous ? (
            <ActionLink href={l(`/guide/${previous.slug}`)} variant="secondary">
              {previous.title}
            </ActionLink>
          ) : null}
          {next ? (
            <ActionLink href={l(`/guide/${next.slug}`)} variant="secondary">
              {next.title}
            </ActionLink>
          ) : null}
          <ActionLink href={l('/guide')} variant="secondary">
            {t.allJourneys}
          </ActionLink>
        </nav>
      </Section>
    </>
  );
}
