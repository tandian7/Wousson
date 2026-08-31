import type { Metadata } from 'next';

import { Container, LinkCard, Section, SectionHeading } from '@/components/ui';
import { LEGAL_DOCUMENTS, LEGAL_PENDING, PUBLISHER } from '@/content/legal';

export const metadata: Metadata = {
  title: 'Informations légales',
  description:
    'Mentions légales, politique de confidentialité, conditions générales ' +
    "d'utilisation et politique relative aux cookies de Wousson, édité par " +
    'Badiar Tech.',
  alternates: { canonical: '/informations-legales' },
};

export default function LegalIndexPage() {
  return (
    <>
      <section className="border-b border-blue-light-2 bg-blue-lightest py-16 sm:py-20">
        <Container>
          <SectionHeading
            as="h1"
            title="Informations légales"
            lead={`Wousson est édité par ${PUBLISHER.name}, structure privée établie à ${PUBLISHER.place}.`}
          />

          {LEGAL_PENDING.length > 0 ? (
            <p className="mt-6 max-w-3xl rounded-card border border-red-light-2 bg-red-lightest p-4 text-sm leading-relaxed text-red-accent">
              Certaines informations restent à communiquer par l&apos;éditeur :{' '}
              {LEGAL_PENDING.join(', ')}. Elles sont signalées dans les
              documents concernés.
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
          {LEGAL_DOCUMENTS.map((doc) => (
            <LinkCard
              key={doc.slug}
              href={`/informations-legales/${doc.slug}`}
              title={doc.title}
              description={doc.intro}
              meta={`${doc.articles.length} articles`}
            />
          ))}
        </ul>

        <p className="mt-10 text-sm leading-relaxed text-blue-primary/70">
          Pour toute question :{' '}
          <a className="underline" href={`mailto:${PUBLISHER.email}`}>
            {PUBLISHER.email}
          </a>
        </p>
      </Section>
    </>
  );
}
