import type { Metadata } from 'next';

import { PayCheckout } from '@/components/pay-checkout';
import { PageHeader, Section } from '@/components/ui';
import { content } from '@/content';
import { APP_URL } from '@/content/site';
import { type Locale, alternates } from '@/i18n/locale';

/** Page de service : ni indexée, ni dans le plan du site. */
export function payMetadata(locale: Locale): Metadata {
  const t = content(locale).pages.pay;
  return {
    title: t.meta.title,
    description: t.meta.description,
    alternates: alternates(locale, '/pay'),
    robots: { index: false, follow: false },
  };
}

/**
 * La page que Paddle ouvre pour une transaction (`?_ptxn=`).
 *
 * C’est le lien de paiement par défaut réglé chez Paddle : le navigateur
 * du téléphone y arrive depuis l’application.
 */
export function PayPage({ locale }: { locale: Locale }) {
  const t = content(locale).pages.pay;

  return (
    <>
      <PageHeader title={t.title} lead={t.lead} />
      <Section>
        <PayCheckout texts={t} locale={locale} appUrl={APP_URL} />
      </Section>
    </>
  );
}
