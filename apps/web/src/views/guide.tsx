import type { Metadata } from 'next';
import { notFound } from 'next/navigation';

import { IconMark, guideIcon } from '@/components/icon';
import {
  Breadcrumb,
  LinkCard,
  PageHeader,
  PagerNav,
  Section,
  SectionHeading,
  Screenshot,
} from '@/components/ui';
import { content, findGuideJourney, findHelpCategory } from '@/content';
import {
  GUIDE_RELATED,
  type GuideAudience,
  type GuideJourney,
} from '@/content/guide';
import { guideScreen } from '@/content/screens';
import { type Locale, alternates, localePath } from '@/i18n/locale';

/** Le gestionnaire d’abord, puis le responsable : l’ordre des sections. */
const AUDIENCE_ORDER: readonly GuideAudience[] = ['manager', 'lead'];

/**
 * Le précédent et le suivant d’un parcours, sur le chemin de son rôle. Un
 * parcours de rôle ne mène jamais chez l’autre rôle.
 */
function readingNeighbours(
  journeys: readonly GuideJourney[],
  journey: GuideJourney,
): { previous?: GuideJourney; next?: GuideJourney } {
  const path = journeys.filter((item) => item.audience === journey.audience);
  const position = path.findIndex((item) => item.slug === journey.slug);
  return { previous: path[position - 1], next: path[position + 1] };
}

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
      <PageHeader title={t.title} lead={t.lead} />

      {AUDIENCE_ORDER.map((audience, index) => {
        const journeys = c.guideJourneys.filter(
          (journey) => journey.audience === audience,
        );

        if (journeys.length === 0) {
          return null;
        }

        return (
          <Section key={audience} divided={index > 0}>
            <SectionHeading
              title={t.audiences[audience].label}
              lead={t.audiences[audience].intro}
            />
            <ul className="mt-10 grid gap-6 sm:grid-cols-2">
              {journeys.map((journey) => (
                <LinkCard
                  key={journey.slug}
                  href={localePath(locale, `/guide/${journey.slug}`)}
                  icon={<IconMark name={guideIcon(journey.slug)} />}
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

  const screen = guideScreen(journey.slug, locale);

  const { previous, next } = readingNeighbours(c.guideJourneys, journey);
  const related = GUIDE_RELATED[journey.slug];
  const help = related?.help ? findHelpCategory(c, related.help) : undefined;

  return (
    <>
      <PageHeader
        title={journey.title}
        lead={journey.summary}
        label={t.audiences[journey.audience].label}
        before={
          <Breadcrumb
            label={c.pages.chrome.breadcrumb}
            items={[
              { href: l('/guide'), label: t.title },
              { href: l(`/guide/${journey.slug}`), label: journey.title },
            ]}
          />
        }
      />

      <Section>
        {screen ? <Screenshot src={screen.src} alt={screen.alt} /> : null}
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

        {/* « Tous les parcours » au bout du chemin d’un rôle seulement :
            ailleurs, le fil d’Ariane y mène déjà. */}
        <PagerNav
          label={t.neighbours}
          links={[
            ...(next
              ? [
                  {
                    href: l(`/guide/${next.slug}`),
                    hint: t.next,
                    title: next.title,
                  },
                ]
              : []),
            ...(previous
              ? [
                  {
                    href: l(`/guide/${previous.slug}`),
                    hint: t.previous,
                    title: previous.title,
                  },
                ]
              : []),
            ...(help
              ? [
                  {
                    href: l(`/centre-aide/${help.slug}`),
                    hint: t.ifStuck,
                    title: help.title,
                  },
                ]
              : []),
            ...(!next ? [{ href: l('/guide'), title: t.allJourneys }] : []),
          ]}
        />
      </Section>
    </>
  );
}
