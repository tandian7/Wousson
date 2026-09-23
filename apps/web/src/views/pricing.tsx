import type { Metadata } from 'next';

import { ActionLink, Card, PageHeader, Section } from '@/components/ui';
import { content } from '@/content';
import { PRICE } from '@/content/site';
import { type Locale, alternates } from '@/i18n/locale';

export function pricingMetadata(locale: Locale): Metadata {
  const t = content(locale).pages.pricing;
  return {
    title: t.meta.title,
    description: t.meta.description,
    alternates: alternates(locale, '/tarifs'),
  };
}

/**
 * Tarifs publics (ADR-023).
 *
 * UN SEUL PLAN, UN SEUL PRIX. Le montant vient de `PRICE`, tenu égal à
 * `plan_prices` en base ; la page ne calcule rien, elle affiche.
 */
export function PricingPage({ locale }: { locale: Locale }) {
  const c = content(locale);
  const t = c.pages.pricing;

  return (
    <>
      <PageHeader title={t.title} lead={t.lead} />

      <Section>
        <div className="grid gap-8 lg:grid-cols-2">
          <Card as="article">
            <h2 className="text-2xl font-bold">{t.planName}</h2>
            <p className="mt-4">
              <span className="text-4xl font-bold tracking-tight">
                {PRICE.gnf}
              </span>{' '}
              <span className="text-blue-primary/75">{t.perMonth}</span>
            </p>
            <p className="mt-2 text-sm text-blue-primary/75">
              {t.abroad(PRICE.eur)}
            </p>

            <h3 className="mt-8 text-lg font-bold">{t.includedTitle}</h3>
            <ul className="mt-3 space-y-2">
              {t.included.map((item) => (
                <li key={item} className="leading-relaxed text-blue-primary/80">
                  {item}
                </li>
              ))}
            </ul>

            <div className="mt-8 flex flex-wrap gap-3">
              <ActionLink href={c.trialUrl}>{t.cta}</ActionLink>
              <ActionLink href={c.whatsappUrl} variant="secondary" external>
                {t.question}
              </ActionLink>
            </div>
          </Card>

          <div className="space-y-6">
            {[
              [t.trialTitle, t.trialBody(PRICE.trialDays)],
              [t.paymentTitle, t.paymentBody],
              [t.endTitle, t.endBody],
            ].map(([title, body]) => (
              <div key={title} data-reveal="">
                <h2 className="text-lg font-bold">{title}</h2>
                <p className="mt-2 leading-relaxed text-blue-primary/75">
                  {body}
                </p>
              </div>
            ))}
          </div>
        </div>
      </Section>
    </>
  );
}
