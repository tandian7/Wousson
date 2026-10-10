import type { Metadata } from 'next';

import type { IconName } from '@/components/icon';
import { IconList, PageHeader, Section, SectionHeading } from '@/components/ui';
import { content } from '@/content';
import { PUBLISHER } from '@/content/legal';
import { type Locale, alternates } from '@/i18n/locale';

export function aboutMetadata(locale: Locale): Metadata {
  const t = content(locale).pages.about;
  return {
    title: t.meta.title,
    description: t.meta.description,
    alternates: alternates(locale, '/a-propos'),
  };
}

/**
 * À propos : qui fait Wousson, et ce qu’il garantit. Les moyens de nous
 * joindre ont leur page.
 *
 * AUCUN LIEU. La page ne nomme ni pays ni région : l’adresse de l’éditeur
 * vit dans les mentions légales, où la loi la demande.
 */
/** Une icône par promesse, dans l’ordre de `pages.ts`. */
const PROMISE_ICONS: readonly IconName[] = [
  'lock',
  'verified',
  'touchApp',
  'visibility',
];

export function AboutPage({ locale }: { locale: Locale }) {
  const c = content(locale);
  const t = c.pages.about;

  return (
    <>
      <PageHeader title={t.title} lead={t.lead} />

      <Section>
        <div className="max-w-3xl">
          <SectionHeading title={t.whoTitle} />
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

      <Section divided>
        <SectionHeading title={t.promiseTitle} />
        <div className="mt-12">
          <IconList
            columns={2}
            headingLevel="h3"
            items={t.promises.map((promise, index) => {
              const icon = PROMISE_ICONS[index];
              // Une promesse ajoutée sans icône arrête la construction.
              if (!icon) {
                throw new Error(`Aucune icône pour « ${promise.title} ».`);
              }
              return { ...promise, icon };
            })}
          />
        </div>
      </Section>
    </>
  );
}
