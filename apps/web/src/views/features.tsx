import type { Metadata } from 'next';
import { notFound } from 'next/navigation';

import { FeatureCard } from '@/components/feature-card';
import {
  ActionLink,
  Breadcrumb,
  Card,
  LinkCard,
  PageHeader,
  Section,
  SectionHeading,
} from '@/components/ui';
import { content, featurePages, findFeatureGroup } from '@/content';
import { GUIDE_RELATED } from '@/content/guide';
import { type Locale, alternates, localePath } from '@/i18n/locale';

export function featuresMetadata(locale: Locale): Metadata {
  const t = content(locale).pages.features;
  return {
    title: t.meta.title,
    description: t.meta.description,
    alternates: alternates(locale, '/fonctionnalites'),
  };
}

export function FeaturesPage({ locale }: { locale: Locale }) {
  const c = content(locale);
  const t = c.pages.features;
  // Les domaines sans page propre restent affichés ici, en entier : ils
  // n’ont pas assez de matière pour une page, pas assez peu pour être tus.
  const inlineGroups = c.featureGroups.filter((group) => !group.page);

  return (
    <>
      <PageHeader title={t.meta.title} lead={t.lead} />

      <Section>
        <SectionHeading title={t.trackTitle} />
        <ul
          className="mt-10 grid gap-6 md:grid-cols-2 lg:grid-cols-3"
          data-reveal-group=""
        >
          {featurePages(c).map((group) => (
            <LinkCard
              key={group.slug}
              href={localePath(locale, `/fonctionnalites/${group.slug}`)}
              title={group.title}
              description={group.intro}
              meta={t.count(group.features.length)}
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

/** Les domaines qui ont leur page. Les mêmes dans les deux langues. */
export function featureDomainParams(locale: Locale) {
  return featurePages(content(locale)).map((group) => ({
    domaine: group.slug,
  }));
}

export function featureDomainMetadata(locale: Locale, slug: string): Metadata {
  const c = content(locale);
  const group = findFeatureGroup(c, slug);

  if (!group?.page) {
    return { title: c.pages.features.notFound };
  }

  return {
    title: group.title,
    description: group.intro,
    alternates: alternates(locale, `/fonctionnalites/${group.slug}`),
  };
}

export function FeatureDomainPage({
  locale,
  slug,
}: {
  locale: Locale;
  slug: string;
}) {
  const c = content(locale);
  const t = c.pages.features;
  const l = (path: string) => localePath(locale, path);
  const group = findFeatureGroup(c, slug);

  // `page` absent signifie « ce domaine n’a pas de sous-page » : le servir
  // ici produirait une page maigre, indexée, qui répète la page mère.
  if (!group?.page) {
    notFound();
  }

  // Le domaine suivant, en boucle : on parcourt les sept sans cul-de-sac.
  const pages = featurePages(c);
  const position = pages.findIndex((item) => item.slug === group.slug);
  const next = pages.at((position + 1) % pages.length);
  // Comment s’en servir : les parcours du guide qui mettent ce domaine en
  // œuvre.
  const journeys = c.guideJourneys.filter(
    (journey) => GUIDE_RELATED[journey.slug]?.feature === group.slug,
  );

  return (
    <>
      <PageHeader
        title={group.title}
        lead={group.intro}
        before={
          <Breadcrumb
            label={c.pages.chrome.breadcrumb}
            items={[
              { href: l('/fonctionnalites'), label: t.meta.title },
              {
                href: l(`/fonctionnalites/${group.slug}`),
                label: group.title,
              },
            ]}
          />
        }
      />

      <Section>
        <SectionHeading title={t.doTitle} />
        <div
          className="mt-10 grid gap-6 md:grid-cols-2 lg:grid-cols-3"
          data-reveal-group=""
        >
          {group.features.map((feature) => (
            <FeatureCard key={feature.slug} feature={feature} />
          ))}
        </div>
      </Section>

      <Section tone="tinted">
        <SectionHeading title={t.rulesTitle} lead={t.rulesLead} />
        <ul className="mt-10 grid gap-6 md:grid-cols-2" data-reveal-group="">
          {group.page.rules.map((rule) => (
            <Card key={rule.title} as="li">
              <h3 className="text-lg font-bold">{rule.title}</h3>
              <p className="mt-2 leading-relaxed text-blue-primary/75">
                {rule.body}
              </p>
            </Card>
          ))}
        </ul>
      </Section>

      <Section>
        <div className="flex flex-wrap gap-3" data-reveal="">
          <ActionLink href={c.trialUrl}>{c.pages.chrome.tryWousson}</ActionLink>
          {journeys.map((journey) => (
            <ActionLink
              key={journey.slug}
              href={l(`/guide/${journey.slug}`)}
              variant="secondary"
            >
              {c.pages.chrome.labelled(c.pages.chrome.inGuide, journey.title)}
            </ActionLink>
          ))}
          {next ? (
            <ActionLink
              href={l(`/fonctionnalites/${next.slug}`)}
              variant="secondary"
            >
              {c.pages.chrome.labelled(t.nextDomain, next.title)}
            </ActionLink>
          ) : null}
        </div>
      </Section>
    </>
  );
}
