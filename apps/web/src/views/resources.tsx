import type { Metadata } from 'next';

import {
  ActionLink,
  Card,
  Container,
  LinkCard,
  Section,
  SectionHeading,
} from '@/components/ui';
import { content } from '@/content';
import { type Locale, alternates, localePath } from '@/i18n/locale';

export function resourcesMetadata(locale: Locale): Metadata {
  const t = content(locale).pages.resources;
  return {
    title: t.meta.title,
    description: t.meta.description,
    alternates: alternates(locale, '/ressources'),
  };
}

export function ResourcesPage({ locale }: { locale: Locale }) {
  const c = content(locale);
  const t = c.pages.resources;
  const l = (path: string) => localePath(locale, path);
  const helpArticles = c.helpCategories.reduce(
    (total, category) => total + category.articles.length,
    0,
  );

  return (
    <>
      <section className="border-b border-blue-light-2 bg-blue-lightest py-16 sm:py-20">
        <Container>
          <SectionHeading as="h1" title={t.meta.title} lead={t.lead} />
        </Container>
      </section>

      {/*
        Le choix est présenté AVANT les liens. Réunis sans distinction, un
        guide et une FAQ donnent un endroit où l’on ne trouve ni l’un ni
        l’autre : celui qui cherche comment saisir une vente tombe sur une
        réponse de dépannage, celui dont l’écran refuse quelque chose tombe
        sur un tutoriel.
      */}
      <Section>
        <ul className="grid gap-6 md:grid-cols-2">
          <LinkCard
            href={l('/guide')}
            title={c.pages.guide.title}
            description={t.guideDescription}
            meta={t.guideCount(c.guideJourneys.length)}
          />
          <LinkCard
            href={l('/centre-aide')}
            title={c.pages.help.title}
            description={t.helpDescription}
            meta={t.helpCount(helpArticles)}
          />
        </ul>

        <div className="mt-10 grid gap-6 sm:grid-cols-2">
          <Card>
            <h2 className="font-bold">{t.beginnerTitle}</h2>
            <p className="mt-2 text-sm leading-relaxed text-blue-primary/75">
              {t.beginnerBody}
            </p>
            <div className="mt-4">
              <ActionLink href={l('/guide/bien-demarrer')} variant="secondary">
                {t.beginnerAction}
              </ActionLink>
            </div>
          </Card>
          <Card>
            <h2 className="font-bold">{t.stuckTitle}</h2>
            <p className="mt-2 text-sm leading-relaxed text-blue-primary/75">
              {t.stuckBody}
            </p>
            <div className="mt-4">
              <ActionLink href={l('/centre-aide')} variant="secondary">
                {c.pages.help.title}
              </ActionLink>
            </div>
          </Card>
        </div>
      </Section>

      <Section tone="tinted">
        <SectionHeading title={t.fromAppTitle} lead={t.fromAppLead} />
      </Section>
    </>
  );
}
