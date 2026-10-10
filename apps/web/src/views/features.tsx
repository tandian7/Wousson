import type { Metadata } from 'next';

import { IconMark, domainIcon } from '@/components/icon';
import { PageHeader, Section } from '@/components/ui';
import { content } from '@/content';
import { type Locale, alternates } from '@/i18n/locale';

export function featuresMetadata(locale: Locale): Metadata {
  const t = content(locale).pages.features;
  return {
    title: t.meta.title,
    description: t.meta.description,
    alternates: alternates(locale, '/fonctionnalites'),
  };
}

/**
 * Les six domaines sur une seule page : une icône, un titre, une phrase.
 *
 * Chaque bloc porte l’ancre de son domaine, que l’accueil et les anciennes
 * pages de domaine (`public/_redirects`) visent.
 */
export function FeaturesPage({ locale }: { locale: Locale }) {
  const c = content(locale);
  const t = c.pages.features;

  return (
    <>
      <PageHeader title={t.meta.title} lead={t.lead} />

      <Section>
        <ul className="grid gap-x-12 gap-y-14 md:grid-cols-2 lg:grid-cols-3">
          {c.featureGroups.map((group) => (
            <li
              key={group.slug}
              id={group.slug}
              className="group appear scroll-mt-24"
            >
              <IconMark name={domainIcon(group.slug)} />
              <h2 className="mt-4 text-2xl font-bold tracking-tight text-balance">
                {group.title}
              </h2>
              <p className="mt-3 leading-relaxed text-pretty text-blue-primary/80">
                {group.intro}
              </p>
            </li>
          ))}
        </ul>
      </Section>
    </>
  );
}
