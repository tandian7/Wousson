import type { Metadata } from 'next';

import { ActionLink, PageHeader, IconList, Section } from '@/components/ui';
import { content } from '@/content';
import { PUBLISHER, WHATSAPP_DISPLAY } from '@/content/legal';
import { type Locale, alternates, localePath } from '@/i18n/locale';

export function contactMetadata(locale: Locale): Metadata {
  const t = content(locale).pages.contact;
  return {
    title: t.meta.title,
    description: t.meta.description,
    alternates: alternates(locale, '/contact'),
  };
}

/**
 * Contact : les trois façons de joindre l’équipe.
 */
export function ContactPage({ locale }: { locale: Locale }) {
  const c = content(locale);
  const t = c.pages.contact;

  return (
    <>
      <PageHeader title={t.title} lead={t.lead} />

      <Section>
        <IconList
          columns={3}
          headingLevel="h2"
          items={[
            {
              icon: 'chat',
              title: t.whatsappTitle,
              body: t.whatsappBody,
              action: (
                <ActionLink href={c.whatsappUrl} external>
                  {WHATSAPP_DISPLAY}
                </ActionLink>
              ),
            },
            {
              icon: 'mail',
              title: t.emailTitle,
              body: t.emailBody,
              action: (
                <ActionLink
                  href={`mailto:${PUBLISHER.email}`}
                  variant="secondary"
                >
                  {PUBLISHER.email}
                </ActionLink>
              ),
            },
            {
              icon: 'helpOutline',
              title: t.usersTitle,
              body: t.usersBody,
              action: (
                <ActionLink
                  href={localePath(locale, '/centre-aide')}
                  variant="secondary"
                >
                  {c.pages.help.title}
                </ActionLink>
              ),
            },
          ]}
        />
      </Section>
    </>
  );
}
