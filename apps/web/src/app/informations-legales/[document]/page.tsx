import type { Metadata } from 'next';
import { notFound } from 'next/navigation';

import {
  ActionLink,
  Breadcrumb,
  Container,
  Pending,
  Section,
} from '@/components/ui';
import {
  LEGAL_DOCUMENTS,
  type LegalBlock,
  findLegalDocument,
} from '@/content/legal';

type PageProps = {
  params: Promise<{ document: string }>;
};

export function generateStaticParams() {
  return LEGAL_DOCUMENTS.map((doc) => ({ document: doc.slug }));
}

export async function generateMetadata({
  params,
}: PageProps): Promise<Metadata> {
  const { document } = await params;
  const doc = findLegalDocument(document);

  if (!doc) {
    return { title: 'Document introuvable' };
  }

  return {
    title: doc.title,
    description: doc.intro,
    alternates: { canonical: `/informations-legales/${doc.slug}` },
  };
}

/** Une date ISO en français, sans dépendance. */
function formatDate(iso: string): string {
  return new Intl.DateTimeFormat('fr-FR', {
    day: 'numeric',
    month: 'long',
    year: 'numeric',
    timeZone: 'UTC',
  }).format(new Date(`${iso}T00:00:00Z`));
}

function Block({ block }: { block: LegalBlock }) {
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
            {item.value ?? <Pending>À renseigner</Pending>}
          </dd>
        </div>
      ))}
    </dl>
  );
}

export default async function LegalDocumentPage({ params }: PageProps) {
  const { document } = await params;
  const doc = findLegalDocument(document);

  if (!doc) {
    notFound();
  }

  const others = LEGAL_DOCUMENTS.filter((item) => item.slug !== doc.slug);

  return (
    <>
      <section className="border-b border-blue-light-2 bg-blue-lightest py-12 sm:py-16">
        <Container>
          <Breadcrumb
            items={[
              { href: '/informations-legales', label: 'Informations légales' },
              {
                href: `/informations-legales/${doc.slug}`,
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
                  <Block key={i} block={block} />
                ))}
              </div>
            </section>
          ))}
        </div>

        <p className="mt-10 text-sm text-blue-primary/60 italic">
          Dernière mise à jour : {formatDate(doc.updated)}
        </p>

        {/* Les trois autres documents, nommés : ils se citent entre eux. */}
        <nav
          aria-label="Autres documents"
          className="mt-10 flex flex-wrap gap-3 border-t border-blue-light-2 pt-8"
        >
          {others.map((item) => (
            <ActionLink
              key={item.slug}
              href={`/informations-legales/${item.slug}`}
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
