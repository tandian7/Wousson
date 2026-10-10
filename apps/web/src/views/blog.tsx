import type { Metadata } from 'next';
import { notFound } from 'next/navigation';

import { IconMark, blogIcon } from '@/components/icon';
import {
  ActionLink,
  Breadcrumb,
  LinkCard,
  PageHeader,
  PagerNav,
  Section,
} from '@/components/ui';
import { content, findBlogArticle } from '@/content';
import { type Locale, alternates, localePath } from '@/i18n/locale';

export function blogMetadata(locale: Locale): Metadata {
  const t = content(locale).pages.blog;
  return {
    title: t.meta.title,
    description: t.meta.description,
    alternates: alternates(locale, '/blog'),
  };
}

/** « 27 septembre 2026 », « 27 September 2026 ». */
function formatDate(iso: string, dateLocale: string): string {
  return new Intl.DateTimeFormat(dateLocale, {
    day: 'numeric',
    month: 'long',
    year: 'numeric',
    timeZone: 'UTC',
  }).format(new Date(`${iso}T00:00:00Z`));
}

export function BlogPage({ locale }: { locale: Locale }) {
  const c = content(locale);
  const t = c.pages.blog;

  return (
    <>
      <PageHeader title={t.title} lead={t.lead} />

      <Section>
        <ul className="grid gap-6 md:grid-cols-3">
          {c.blogArticles.map((article) => (
            <LinkCard
              key={article.slug}
              href={localePath(locale, `/blog/${article.slug}`)}
              icon={<IconMark name={blogIcon(article.slug)} />}
              title={article.title}
              description={article.summary}
              meta={formatDate(article.published, t.dateLocale)}
            />
          ))}
        </ul>
      </Section>
    </>
  );
}

/** Les articles publiés. Les mêmes dans les deux langues. */
export function blogArticleParams(locale: Locale) {
  return content(locale).blogArticles.map((article) => ({
    article: article.slug,
  }));
}

export function blogArticleMetadata(locale: Locale, slug: string): Metadata {
  const c = content(locale);
  const article = findBlogArticle(c, slug);

  if (!article) {
    return { title: c.pages.blog.notFound };
  }

  return {
    title: article.title,
    description: article.summary,
    alternates: alternates(locale, `/blog/${article.slug}`),
  };
}

export function BlogArticlePage({
  locale,
  slug,
}: {
  locale: Locale;
  slug: string;
}) {
  const c = content(locale);
  const t = c.pages.blog;
  const l = (path: string) => localePath(locale, path);
  const article = findBlogArticle(c, slug);

  if (!article) {
    notFound();
  }

  return (
    <>
      <PageHeader
        title={article.title}
        lead={article.summary}
        before={
          <Breadcrumb
            label={c.pages.chrome.breadcrumb}
            items={[
              { href: l('/blog'), label: t.title },
              { href: l(`/blog/${article.slug}`), label: article.title },
            ]}
          />
        }
      >
        <p className="mt-4 text-sm text-blue-primary/80">
          {t.published(formatDate(article.published, t.dateLocale))}
        </p>
      </PageHeader>

      <Section>
        <article className="max-w-3xl space-y-10">
          {article.sections.map((section, index) => (
            <section key={section.title ?? index}>
              {section.title ? (
                <h2 className="text-2xl font-bold tracking-tight text-balance">
                  {section.title}
                </h2>
              ) : null}
              {section.body.map((paragraph) => (
                <p
                  key={paragraph}
                  className={`${section.title ? 'mt-4' : ''} text-lg leading-relaxed text-pretty text-blue-primary/80`}
                >
                  {paragraph}
                </p>
              ))}
            </section>
          ))}
        </article>

        <div className="mt-14">
          <ActionLink href={c.trialUrl}>{c.pages.chrome.tryWousson}</ActionLink>
        </div>

        <PagerNav
          label={t.otherArticles}
          links={c.blogArticles
            .filter((item) => item.slug !== article.slug)
            .map((item) => ({
              href: l(`/blog/${item.slug}`),
              hint: t.otherArticles,
              title: item.title,
            }))}
        />
      </Section>
    </>
  );
}
