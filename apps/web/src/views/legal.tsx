import type { Metadata } from 'next';
import { notFound } from 'next/navigation';

import {
  ActionLink,
  Breadcrumb,
  Container,
  LinkCard,
  Pending,
  Section,
  SectionHeading,
} from '@/components/ui';
import { content, findLegalDocument, legalPending } from '@/content';
import { type LegalBlock, PUBLISHER } from '@/content/legal';
import { type Locale, alternates, localePath } from '@/i18n/locale';

export function legalMetadata(locale: Locale): Metadata {
  const t = content(locale).pages.legal;
  return {
    title: t.meta.title,
    description: t.meta.description,
    alternates: alternates(locale, '/informations-legales'),
  };
}

export function LegalIndexPage({ locale }: { locale: Locale }) {
  const c = content(locale);
  const t = c.pages.legal;
  const pending = legalPending(c);

  return (
    <>
      <section className="border-b border-blue-light-2 bg-blue-lightest py-16 sm:py-20">
        <Container>
          <SectionHeading
            as="h1"
            title={t.title}
            lead={t.lead(PUBLISHER.name, c.publisherPlace)}
          />

          {pending.length > 0 ? (
            <p className="mt-6 max-w-3xl rounded-card border border-red-light-2 bg-red-lightest p-4 text-sm leading-relaxed text-red-accent">
              {t.pending(pending.join(', '))}
            </p>
          ) : null}
        </Container>
      </section>

      {/*
        UN DOCUMENT, UNE PAGE. Empilés, ils obligeaient à traverser des
        conditions générales entières pour atteindre les cookies.
      */}
      <Section>
        <ul className="grid gap-6 sm:grid-cols-2">
          {c.legalDocuments.map((doc) => (
            <LinkCard
              key={doc.slug}
              href={localePath(locale, `/informations-legales/${doc.slug}`)}
              title={doc.title}
              description={doc.intro}
              meta={t.articles(doc.articles.length)}
            />
          ))}
        </ul>

        <p className="mt-10 text-sm leading-relaxed text-blue-primary/70">
          {t.questions}{' '}
          <a className="underline" href={`mailto:${PUBLISHER.email}`}>
            {PUBLISHER.email}
          </a>
        </p>
      </Section>
    </>
  );
}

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

function Block({ block, pending }: { block: LegalBlock; pending: string }) {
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
              className="mt-2 h-1.5 w-1.5 shrink-0 rounded-full bg-blue-primary/40"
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
      <section className="border-b border-blue-light-2 bg-blue-lightest py-12 sm:py-16">
        <Container>
          <Breadcrumb
            label={c.pages.chrome.breadcrumb}
            items={[
              { href: l('/informations-legales'), label: t.title },
              {
                href: l(`/informations-legales/${doc.slug}`),
                label: doc.title,
              },
            ]}
          />
          <h1 className="mt-4 text-3xl font-bold tracking-tight sm:text-4xl">
            {doc.title}
          </h1>
          <p className="mt-4 max-w-3xl text-lg leading-relaxed text-blue-primary/75">
            {doc.intro}
          </p>
          {/*
            Une traduction ne lie personne : seul le texte fourni par
            l’éditeur, en français, fait foi. Le lecteur l’apprend avant de
            lire, pas en bas de page.
          */}
          {t.translationNotice ? (
            <p className="mt-6 max-w-3xl rounded-card border border-blue-light-2 bg-surface p-4 text-sm leading-relaxed text-blue-primary/80">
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
        </Container>
      </section>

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
                  />
                ))}
              </div>
            </section>
          ))}
        </div>

        <p className="mt-10 text-sm text-blue-primary/60 italic">
          {t.updated} {formatDate(doc.updated, t.dateLocale)}
        </p>

        {/* Les trois autres documents, nommés : ils se citent entre eux. */}
        <nav
          aria-label={t.others}
          className="mt-10 flex flex-wrap gap-3 border-t border-blue-light-2 pt-8"
        >
          {others.map((item) => (
            <ActionLink
              key={item.slug}
              href={l(`/informations-legales/${item.slug}`)}
              variant="secondary"
            >
              {item.title}
            </ActionLink>
          ))}
        </nav>
      </Section>
    </>
  );
}
