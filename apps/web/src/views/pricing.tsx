import type { Metadata } from 'next';

import { Icon } from '@/components/icon';
import {
  ActionLink,
  Card,
  PageHeader,
  IconList,
  Section,
} from '@/components/ui';
import { content } from '@/content';
import { DEMO_URL, PRICE } from '@/content/site';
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
              <span className="inline-block animate-pop text-4xl font-bold tracking-tight [animation-delay:150ms]">
                {PRICE.eur}
              </span>{' '}
              <span className="text-blue-primary/80">{t.perMonth}</span>
            </p>

            <h3 className="mt-8 text-lg font-bold">{t.includedTitle}</h3>
            <ul className="mt-3 space-y-2">
              {t.included.map((item) => (
                <li
                  key={item}
                  className="flex gap-3 leading-relaxed text-blue-primary/80"
                >
                  <Icon
                    name="checkCircle"
                    className="mt-0.5 size-5 shrink-0 text-blue-primary"
                  />
                  {item}
                </li>
              ))}
            </ul>

            <div className="mt-8 flex flex-wrap gap-3">
              <ActionLink href={c.trialUrl}>{t.cta}</ActionLink>
              <ActionLink href={DEMO_URL} variant="secondary" external>
                {t.demo}
              </ActionLink>
            </div>
          </Card>

          <IconList
            items={[
              {
                icon: 'touchApp',
                title: t.trialTitle,
                body: t.trialBody(PRICE.trialDays),
              },
              { icon: 'payments', title: t.paymentTitle, body: t.paymentBody },
              { icon: 'visibility', title: t.endTitle, body: t.endBody },
            ]}
          />
        </div>
      </Section>
    </>
  );
}
