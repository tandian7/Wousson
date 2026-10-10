import type { Metadata } from 'next';
import { notFound } from 'next/navigation';

import { IconMark, helpIcon } from '@/components/icon';
import {
  ActionLink,
  Breadcrumb,
  Faq,
  LinkCard,
  PageHeader,
  PagerNav,
  Section,
  SectionHeading,
  Screenshot,
} from '@/components/ui';
import { content, findHelpCategory } from '@/content';
import { GUIDE_RELATED } from '@/content/guide';
import { helpScreen } from '@/content/screens';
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
      <PageHeader title={t.title} lead={t.lead(articleCount)} />

      <Section>
        {/*
          Pas de champ de recherche : il exigerait du JavaScript et un index,
          pour parcourir dix catégories qu’un œil balaie plus vite. La
          recherche du navigateur suffit sur une page de détail.
        */}
        <ul className="grid gap-6 sm:grid-cols-2">
          {c.helpCategories.map((category) => (
            <LinkCard
              key={category.slug}
              href={localePath(locale, `/centre-aide/${category.slug}`)}
              icon={<IconMark name={helpIcon(category.slug)} />}
              title={category.title}
              description={category.summary}
              meta={t.answers(category.articles.length)}
            />
          ))}
        </ul>
      </Section>

      <Section divided>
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

  const screen = helpScreen(category.slug, locale);

  const journeys = c.guideJourneys.filter(
    (journey) => GUIDE_RELATED[journey.slug]?.help === category.slug,
  );

  return (
    <>
      <PageHeader
        title={category.title}
        lead={category.summary}
        before={
          <Breadcrumb
            label={c.pages.chrome.breadcrumb}
            items={[
              { href: l('/centre-aide'), label: t.title },
              {
                href: l(`/centre-aide/${category.slug}`),
                label: category.title,
              },
            ]}
          />
        }
      />

      <Section>
        {screen ? <Screenshot src={screen.src} alt={screen.alt} /> : null}
        <Faq
          items={category.articles.map((article) => ({
            id: article.slug,
            question: article.question,
            answer: article.answer,
          }))}
        />

        {/* Le parcours qui apprend le geste, plutôt que l’accueil du guide.
            Sans parcours lié, le retour aux rubriques. */}
        <PagerNav
          label={t.title}
          links={
            journeys.length > 0
              ? journeys.map((journey) => ({
                  href: l(`/guide/${journey.slug}`),
                  hint: c.pages.chrome.inGuide,
                  title: journey.title,
                }))
              : [{ href: l('/centre-aide'), title: t.allCategories }]
          }
        />
      </Section>
    </>
  );
}
