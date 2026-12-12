import type { Metadata } from 'next';
import Link from 'next/link';

import { Icon } from '@/components/icon';
import {
  ActionLink,
  Card,
  PageHeader,
  IconList,
  Section,
} from '@/components/ui';
import { content } from '@/content';
import { REFUND_PATH } from '@/content/legal';
import { DEMO_URL, PRICE } from '@/content/site';
import { type Locale, alternates, localePath } from '@/i18n/locale';

export function pricingMetadata(locale: Locale): Metadata {
  const t = content(locale).pages.pricing;
  return {
    title: t.meta.title,
    description: t.meta.description,
    alternates: alternates(locale, '/tarifs'),
  };
}

const LINK =
  'font-medium text-blue-primary underline underline-offset-4 hover:no-underline';

/**
 * Tarifs publics (ADR-054).
 *
 * UN SEUL ABONNEMENT, MENSUEL (ADR-058). Le montant viennent de
 * `PRICE`, tenu égal à `plan_prices` et au catalogue Paddle ; la page ne
 * calcule rien, elle affiche.
 */
export function PricingPage({ locale }: { locale: Locale }) {
  const c = content(locale);
  const t = c.pages.pricing;
  const l = (path: string) => localePath(locale, path);

  return (
    <>
      <PageHeader title={t.title} lead={t.lead} />

      <Section>
        <div className="mx-auto max-w-md">
          <Card as="article">
            <h2 className="text-2xl font-bold">{t.monthlyName}</h2>
            <p className="mt-4">
              <span className="inline-block animate-pop text-4xl font-bold tracking-tight [animation-delay:150ms]">
                {PRICE.eur}
              </span>{' '}
              <span className="text-blue-primary/80">{t.perMonth}</span>
            </p>
            <p className="mt-2 text-sm leading-relaxed text-blue-primary/80">
              {t.monthlyNote}
            </p>
            <div className="mt-6 flex flex-wrap gap-3">
              <ActionLink href={c.trialUrl}>{t.cta}</ActionLink>
            </div>
          </Card>
        </div>
        <p className="mt-6 text-sm leading-relaxed text-blue-primary/80">
          {t.vatNote}
        </p>
      </Section>

      <Section>
        <div className="grid gap-8 lg:grid-cols-2">
          <Card>
            <h2 className="text-lg font-bold">{t.includedTitle}</h2>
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

        <p className="mt-10 leading-relaxed text-blue-primary/80">
          {t.refundText}{' '}
          <Link href={l(REFUND_PATH)} className={LINK}>
            {t.refundLink}
          </Link>
          {', '}
          <Link
            href={l('/informations-legales/conditions-generales')}
            className={LINK}
          >
            {t.termsLink}
          </Link>
          .
        </p>
      </Section>
    </>
  );
}
