import type { Metadata } from 'next';

import {
  ActionLink,
  Card,
  PageHeader,
  Section,
  SectionHeading,
} from '@/components/ui';
import { content } from '@/content';
import { PUBLISHER, WHATSAPP_DISPLAY } from '@/content/legal';
import { type Locale, alternates, localePath } from '@/i18n/locale';

export function aboutMetadata(locale: Locale): Metadata {
  const t = content(locale).pages.about;
  return {
    title: t.meta.title,
    description: t.meta.description,
    alternates: alternates(locale, '/a-propos'),
  };
}

export function AboutPage({ locale }: { locale: Locale }) {
  const c = content(locale);
  const t = c.pages.about;
  const l = (path: string) => localePath(locale, path);

  return (
    <>
      <PageHeader title={t.title} lead={t.lead} photo={c.photos.eleveuse} />

      <Section>
        <SectionHeading title={t.whyTitle} />
        <div
          className="mt-8 max-w-3xl space-y-4 leading-relaxed text-blue-primary/80"
          data-reveal=""
        >
          {t.why.map((paragraph) => (
            <p key={paragraph}>{paragraph}</p>
          ))}
        </div>
      </Section>

      <Section tone="tinted">
        <SectionHeading title={t.forWhomTitle} lead={t.forWhomLead} />
        <div className="mt-10 grid gap-6 sm:grid-cols-2" data-reveal-group="">
          {t.roles.map((role) => (
            <Card key={role.title}>
              <h3 className="font-bold">{role.title}</h3>
              <p className="mt-2 text-sm leading-relaxed text-blue-primary/75">
                {role.body}
              </p>
            </Card>
          ))}
        </div>
      </Section>

      <Section>
        <SectionHeading title={t.promiseTitle} lead={t.promiseLead} />
        <ul className="mt-10 grid gap-6 md:grid-cols-2" data-reveal-group="">
          {t.principles.map((principle) => (
            <Card key={principle.title} as="li">
              <h3 className="text-lg font-bold">{principle.title}</h3>
              <p className="mt-2 leading-relaxed text-blue-primary/75">
                {principle.body}
              </p>
            </Card>
          ))}
        </ul>
      </Section>

      {/* --- Contact ----------------------------------------------------- */}
      <Section>
        <div id="contact" className="scroll-mt-24">
          <SectionHeading title={t.contactTitle} lead={t.contactLead} />
          <div className="mt-10 grid gap-6 sm:grid-cols-2">
            <Card>
              <h3 className="font-bold">{t.usersTitle}</h3>
              <p className="mt-2 text-sm leading-relaxed text-blue-primary/75">
                {t.usersBody}
              </p>
              <div className="mt-4">
                <ActionLink href={l('/centre-aide')} variant="secondary">
                  {c.pages.help.title}
                </ActionLink>
              </div>
            </Card>
            <Card>
              <h3 className="font-bold">{t.billingTitle}</h3>
              <p className="mt-2 text-sm leading-relaxed text-blue-primary/75">
                {t.billingBody[0]}
                <a
                  className="underline"
                  href={`https://wa.me/${PUBLISHER.whatsapp.replace('+', '')}`}
                >
                  {WHATSAPP_DISPLAY}
                </a>
                {t.billingBody[1]}
              </p>
            </Card>
            <Card>
              <h3 className="font-bold">{t.discoverTitle}</h3>
              <p className="mt-2 text-sm leading-relaxed text-blue-primary/75">
                {t.discoverBody[0]}
                <a className="underline" href={`mailto:${PUBLISHER.email}`}>
                  {PUBLISHER.email}
                </a>
                {t.discoverBody[1]}{' '}
                {t.publishedBy(PUBLISHER.name, c.publisherPlace)}
              </p>
              <div className="mt-4">
                <ActionLink
                  href={l('/informations-legales')}
                  variant="secondary"
                >
                  {c.pages.legal.title}
                </ActionLink>
              </div>
            </Card>
          </div>
        </div>
      </Section>
    </>
  );
}
