import type { Metadata } from 'next';
import { notFound } from 'next/navigation';

import {
  ActionLink,
  Breadcrumb,
  Card,
  Container,
  LinkCard,
  Section,
  SectionHeading,
} from '@/components/ui';
import { content, findHelpCategory } from '@/content';
import { GUIDE_RELATED } from '@/content/guide';
import { type Locale, alternates, localePath } from '@/i18n/locale';

export function helpMetadata(locale: Locale): Metadata {
  const t = content(locale).pages.help;
  return {
    title: t.meta.title,
    description: t.meta.description,
    alternates: alternates(locale, '/centre-aide'),
  };
}

export function HelpPage({ locale }: { locale: Locale }) {
  const c = content(locale);
  const t = c.pages.help;
  const articleCount = c.helpCategories.reduce(
    (total, category) => total + category.articles.length,
    0,
  );

  return (
    <>
      <section className="border-b border-blue-light-2 bg-blue-lightest py-16 sm:py-20">
        <Container>
          <SectionHeading as="h1" title={t.title} lead={t.lead(articleCount)} />
        </Container>
      </section>

      <Section>
        {/*
          Pas de champ de recherche : il exigerait du JavaScript et un index,
          pour parcourir dix catégories qu’un œil balaie plus vite. La
          recherche du navigateur suffit sur une page de détail.
        */}
        <ul className="grid gap-6 sm:grid-cols-2" data-reveal-group="">
          {c.helpCategories.map((category) => (
            <LinkCard
              key={category.slug}
              href={localePath(locale, `/centre-aide/${category.slug}`)}
              title={category.title}
              description={category.summary}
              meta={t.answers(category.articles.length)}
            />
          ))}
        </ul>
      </Section>

      <Section tone="tinted">
        <SectionHeading title={t.notFoundTitle} lead={t.notFoundLead} />
        <div className="mt-8 flex flex-wrap gap-3">
          <ActionLink href={localePath(locale, '/guide')} variant="secondary">
            {c.pages.guide.title}
          </ActionLink>
          <ActionLink href={c.whatsappUrl} variant="secondary" external>
            {c.pages.chrome.footerWhatsapp}
          </ActionLink>
        </div>
      </Section>
    </>
  );
}

/**
 * Les dix catégories sont connues à la compilation.
 *
 * Le site est donc entièrement statique : aucune requête au chargement,
 * ce qui compte sur une connexion mobile lente.
 */
export function helpCategoryParams(locale: Locale) {
  return content(locale).helpCategories.map((category) => ({
    categorie: category.slug,
  }));
}

export function helpCategoryMetadata(locale: Locale, slug: string): Metadata {
  const c = content(locale);
  const category = findHelpCategory(c, slug);

  if (!category) {
    return { title: c.pages.help.notFound };
  }

  return {
    title: category.title,
    description: category.summary,
    alternates: alternates(locale, `/centre-aide/${category.slug}`),
  };
}

export function HelpCategoryPage({
  locale,
  slug,
}: {
  locale: Locale;
  slug: string;
}) {
  const c = content(locale);
  const t = c.pages.help;
  const l = (path: string) => localePath(locale, path);
  const category = findHelpCategory(c, slug);

  if (!category) {
    notFound();
  }

  const journeys = c.guideJourneys.filter(
    (journey) => GUIDE_RELATED[journey.slug]?.help === category.slug,
  );

  return (
    <>
      <section className="border-b border-blue-light-2 bg-blue-lightest py-12 sm:py-16">
        <Container>
          <Breadcrumb
            label={c.pages.chrome.breadcrumb}
            items={[
              { href: l('/ressources'), label: c.pages.resources.meta.title },
              { href: l('/centre-aide'), label: t.title },
              {
                href: l(`/centre-aide/${category.slug}`),
                label: category.title,
              },
            ]}
          />
          <h1 className="mt-4 text-3xl font-bold tracking-tight sm:text-4xl">
            {category.title}
          </h1>
          <p className="mt-4 max-w-3xl text-lg leading-relaxed text-blue-primary/75">
            {category.summary}
          </p>
        </Container>
      </section>

      <Section>
        <div className="space-y-6">
          {category.articles.map((article) => (
            <Card key={article.slug} as="article">
              <div id={article.slug} className="scroll-mt-24">
                <h2 className="text-lg font-bold">{article.question}</h2>
                <div className="mt-3 space-y-3 leading-relaxed text-blue-primary/80">
                  {article.answer.map((paragraph) => (
                    <p key={paragraph}>{paragraph}</p>
                  ))}
                </div>
              </div>
            </Card>
          ))}
        </div>

        {/* Le parcours qui apprend le geste, plutôt que l’accueil du guide.
            Sans parcours lié, le retour aux rubriques. */}
        <div className="mt-10 flex flex-wrap gap-3">
          {journeys.map((journey) => (
            <ActionLink
              key={journey.slug}
              href={l(`/guide/${journey.slug}`)}
              variant="secondary"
            >
              {c.pages.chrome.labelled(c.pages.chrome.inGuide, journey.title)}
            </ActionLink>
          ))}
          {journeys.length === 0 ? (
            <ActionLink href={l('/centre-aide')} variant="secondary">
              {t.allCategories}
            </ActionLink>
          ) : null}
        </div>
      </Section>
    </>
  );
}
