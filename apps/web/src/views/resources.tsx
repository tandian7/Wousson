import type { Metadata } from 'next';
import type { ReactNode } from 'react';

import {
  ActionLink,
  Card,
  Container,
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
        <div className="grid gap-6 md:grid-cols-2" data-reveal-group="">
          <ResourceCard
            title={c.pages.guide.title}
            tagline={t.guideTagline(c.guideJourneys.length)}
            body={t.guideDescription}
            action={<ActionLink href={l('/guide')}>{t.guideAction}</ActionLink>}
          />
          <ResourceCard
            title={c.pages.help.title}
            tagline={t.helpTagline}
            body={t.helpDescription(helpArticles)}
            action={
              <ActionLink href={l('/centre-aide')}>{t.helpAction}</ActionLink>
            }
          />
          <ResourceCard
            title={t.beginnerTitle}
            body={
              <>
                {t.beginnerBody[0]}
                <strong>{t.beginnerBody[1]}</strong>
                {t.beginnerBody[2]}
              </>
            }
            action={
              <ActionLink href={l('/guide/bien-demarrer')}>
                {t.beginnerAction}
              </ActionLink>
            }
          />
          <ResourceCard
            title={t.stuckTitle}
            body={t.stuckBody}
            action={
              <ActionLink href={c.whatsappUrl} external>
                {c.pages.chrome.footerWhatsapp}
              </ActionLink>
            }
          />
        </div>
      </Section>
    </>
  );
}

/** Une ressource : ce qu’elle est, ce qu’on y trouve, et comment y aller. */
function ResourceCard({
  title,
  tagline,
  body,
  action,
}: {
  title: string;
  tagline?: string;
  body: ReactNode;
  action: ReactNode;
}) {
  return (
    <Card>
      <div className="flex h-full flex-col">
        <h2 className="text-xl font-bold">{title}</h2>
        {tagline ? <p className="mt-2 font-semibold">{tagline}</p> : null}
        <p className="mt-2 flex-1 text-sm leading-relaxed text-blue-primary/75">
          {body}
        </p>
        <div className="mt-6">{action}</div>
      </div>
    </Card>
  );
}
