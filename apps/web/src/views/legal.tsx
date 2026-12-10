import type { Metadata } from 'next';
import { notFound } from 'next/navigation';

import { PageHeader, PagerNav, Pending, Section } from '@/components/ui';
import { content, findLegalDocument } from '@/content';
import type { LegalBlock } from '@/content/legal';
import { type Locale, alternates, localePath } from '@/i18n/locale';

export function legalDocumentParams(locale: Locale) {
  return content(locale).legalDocuments.map((doc) => ({ document: doc.slug }));
}

export function legalDocumentMetadata(locale: Locale, slug: string): Metadata {
  const c = content(locale);
  const doc = findLegalDocument(c, slug);

  if (!doc) {
    return { title: c.pages.legal.notFound };
  }

  return {
    title: doc.title,
    description: doc.intro,
    alternates: alternates(locale, `/informations-legales/${doc.slug}`),
  };
}

/** Une date ISO dans la langue de la page, sans dépendance. */
function formatDate(iso: string, dateLocale: string): string {
  return new Intl.DateTimeFormat(dateLocale, {
    day: 'numeric',
    month: 'long',
    year: 'numeric',
    timeZone: 'UTC',
  }).format(new Date(`${iso}T00:00:00Z`));
}

function Block({
  block,
  pending,
  locale,
}: {
  block: LegalBlock;
  pending: string;
  locale: Locale;
}) {
  if (block.kind === 'link') {
    const external = block.href.startsWith('https://');
    return (
      <p className="leading-relaxed text-blue-primary/80">
        {block.text}{' '}
        <a
          className="font-medium text-blue-primary underline underline-offset-4 hover:no-underline"
          href={external ? block.href : `${localePath(locale, block.href)}/`}
          {...(external
            ? { target: '_blank', rel: 'noopener noreferrer' }
            : {})}
        >
          {block.label}
        </a>
        .
      </p>
    );
  }

  if (block.kind === 'text') {
    return <p className="leading-relaxed text-blue-primary/80">{block.text}</p>;
  }

  if (block.kind === 'list') {
    return (
      <ul className="space-y-2">
        {block.items.map((item) => (
          <li
            key={item}
            className="flex gap-3 leading-relaxed text-blue-primary/80"
          >
            <span
              aria-hidden="true"
              className="mt-2 h-1.5 w-1.5 shrink-0 rounded-full bg-blue-primary"
            />
            <span>{item}</span>
          </li>
        ))}
      </ul>
    );
  }

  return (
    <dl className="divide-y divide-blue-light-2 border-y border-blue-light-2">
      {block.items.map((item) => (
        <div
          key={item.term}
          className="grid gap-1 py-3 sm:grid-cols-[16rem_1fr] sm:gap-6"
        >
          <dt className="text-sm font-medium">{item.term}</dt>
          <dd className="text-sm text-blue-primary/80">
            {item.value ?? <Pending>{pending}</Pending>}
          </dd>
        </div>
      ))}
    </dl>
  );
}

export function LegalDocumentPage({
  locale,
  slug,
}: {
  locale: Locale;
  slug: string;
}) {
  const c = content(locale);
  const t = c.pages.legal;
  const l = (path: string) => localePath(locale, path);
  const doc = findLegalDocument(c, slug);

  if (!doc) {
    notFound();
  }

  const others = c.legalDocuments.filter((item) => item.slug !== doc.slug);

  return (
    <>
      <PageHeader title={doc.title} lead={doc.intro}>
        {/*
          Une traduction ne lie personne : seul le texte fourni par
          l’éditeur, en français, fait foi. Le lecteur l’apprend avant de
          lire, pas en bas de page.
        */}
        {t.translationNotice ? (
          <p className="mt-6 max-w-3xl border-l-2 border-blue-primary pl-4 text-sm leading-relaxed text-blue-primary/80">
            {t.translationNotice}{' '}
            <a
              className="underline"
              href={`${localePath('fr', `/informations-legales/${doc.slug}`)}/`}
              hrefLang="fr"
              lang="fr"
            >
              {findLegalDocument(content('fr'), doc.slug)?.title}
            </a>
          </p>
        ) : null}
      </PageHeader>

      <Section>
        <div className="max-w-3xl space-y-10">
          {doc.articles.map((article, index) => (
            <section key={article.title}>
              <h2 className="text-lg font-bold">
                {index + 1}. {article.title}
              </h2>
              <div className="mt-3 space-y-3">
                {article.blocks.map((block, i) => (
                  <Block
                    key={i}
                    block={block}
                    pending={c.pages.chrome.pending}
                    locale={locale}
                  />
                ))}
              </div>
            </section>
          ))}
        </div>

        <p className="mt-10 text-sm text-blue-primary/80 italic">
          {t.updated} {formatDate(doc.updated, t.dateLocale)}
        </p>

        {/* Les autres documents, nommés : ils se citent entre eux. */}
        <PagerNav
          label={t.others}
          links={others.map((item) => ({
            href: l(`/informations-legales/${item.slug}`),
            title: item.title,
          }))}
        />
      </Section>
    </>
  );
}
