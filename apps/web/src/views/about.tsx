import type { Metadata } from 'next';

import { BrandLockup } from '@/components/brand';
import {
  ActionLink,
  Card,
  PageHeader,
  Section,
  SectionHeading,
} from '@/components/ui';
import { content } from '@/content';
import { PUBLISHER, WHATSAPP_DISPLAY } from '@/content/legal';
import { PRICE } from '@/content/site';
import { type Locale, alternates, localePath } from '@/i18n/locale';

export function aboutMetadata(locale: Locale): Metadata {
  const t = content(locale).pages.about;
  return {
    title: t.meta.title,
    description: t.meta.description,
    alternates: alternates(locale, '/a-propos'),
  };
}

/**
 * À propos : pourquoi Wousson existe, ce qu’il garantit, comment nous
 * joindre.
 *
 * AUCUN LIEU. La page ne nomme ni pays ni région : l’adresse de l’éditeur
 * vit dans les mentions légales, où la loi la demande.
 */
export function AboutPage({ locale }: { locale: Locale }) {
  const c = content(locale);
  const t = c.pages.about;
  const l = (path: string) => localePath(locale, path);

  return (
    <>
      <PageHeader title={t.title} lead={t.lead} visual={<BrandLockup />} />

      <Section>
        <div className="grid gap-12 lg:grid-cols-2">
          <div data-reveal="">
            <h2 className="text-2xl font-bold tracking-tight text-balance sm:text-3xl">
              {t.storyTitle}
            </h2>
            {t.story.map((paragraph) => (
              <p
                key={paragraph}
                className="mt-4 text-lg leading-relaxed text-pretty text-blue-primary/80"
              >
                {paragraph}
              </p>
            ))}
          </div>
          <Card>
            <h3 className="text-lg font-bold">{t.fieldTitle}</h3>
            <ul className="mt-4 space-y-4" data-reveal-group="">
              {t.field.map((item) => (
                <li key={item.title}>
                  <p className="font-semibold">{item.title}</p>
                  <p className="mt-1 text-sm leading-relaxed text-blue-primary/75">
                    {item.body}
                  </p>
                </li>
              ))}
            </ul>
          </Card>
        </div>
      </Section>

      <Section tone="tinted">
        <SectionHeading title={t.beliefsTitle} />
        <ul className="mt-10 grid gap-6 md:grid-cols-2" data-reveal-group="">
          {t.beliefs.map((belief) => (
            <Card key={belief.title} as="li">
              <h3 className="text-lg font-bold">{belief.title}</h3>
              <p className="mt-2 leading-relaxed text-blue-primary/75">
                {belief.body}
              </p>
            </Card>
          ))}
        </ul>
      </Section>

      <Section>
        <div className="max-w-3xl" data-reveal="">
          <h2 className="text-2xl font-bold tracking-tight text-balance sm:text-3xl">
            {t.whoTitle}
          </h2>
          {t.who(PUBLISHER.name).map((paragraph) => (
            <p
              key={paragraph}
              className="mt-4 text-lg leading-relaxed text-pretty text-blue-primary/80"
            >
              {paragraph}
            </p>
          ))}
        </div>
      </Section>

      <Section tone="tinted">
        <SectionHeading title={t.promiseTitle} />
        <ul
          className="mt-10 grid gap-6 md:grid-cols-2 lg:grid-cols-3"
          data-reveal-group=""
        >
          {t.promises.map((promise) => (
            <Card key={promise.title} as="li">
              <h3 className="text-lg font-bold">{promise.title}</h3>
              <p className="mt-2 leading-relaxed text-blue-primary/75">
                {promise.body}
              </p>
            </Card>
          ))}
        </ul>
      </Section>

      {/* L’ancre `contact` est ouverte par le pied de page et par
          l’application (`APP_DOC_LINKS.contact`). */}
      <Section>
        <div id="contact" className="scroll-mt-24">
          <SectionHeading title={t.contactTitle} />
          <div className="mt-10 grid gap-6 md:grid-cols-3" data-reveal-group="">
            <Card>
              <h3 className="font-bold">{t.whatsappTitle}</h3>
              <p className="mt-2 text-sm leading-relaxed text-blue-primary/75">
                {t.whatsappBody}
              </p>
              <div className="mt-4">
                <ActionLink href={c.whatsappUrl} external>
                  {WHATSAPP_DISPLAY}
                </ActionLink>
              </div>
            </Card>
            <Card>
              <h3 className="font-bold">{t.emailTitle}</h3>
              <p className="mt-2 text-sm leading-relaxed text-blue-primary/75">
                {t.emailBody}
              </p>
              <div className="mt-4">
                <ActionLink
                  href={`mailto:${PUBLISHER.email}`}
                  variant="secondary"
                >
                  {PUBLISHER.email}
                </ActionLink>
              </div>
            </Card>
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
          </div>
        </div>
      </Section>

      <Section tone="tinted">
        <SectionHeading title={t.ctaTitle} lead={t.ctaBody(PRICE.trialDays)} />
        <div className="mt-8 flex flex-wrap gap-3" data-reveal="">
          <ActionLink href={c.trialUrl}>{c.pages.chrome.tryWousson}</ActionLink>
          <ActionLink href={l('/tarifs')} variant="secondary">
            {t.ctaPricing}
          </ActionLink>
        </div>
      </Section>
    </>
  );
}
