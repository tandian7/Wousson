import { ActionLink, Section, SectionHeading } from '@/components/ui';
import { content } from '@/content';
import { LOCALES, localePath } from '@/i18n/locale';

/**
 * Page introuvable.
 *
 * ELLE PROPOSE UNE SUITE. Une adresse fausse vient presque toujours d’un
 * lien ancien ou d’une faute de frappe : les trois portes d’entrée du site
 * valent mieux qu’un message d’erreur seul.
 *
 * DANS LES DEUX LANGUES. Un site statique n’a qu’une page 404, servie pour
 * toute adresse inconnue : elle ne peut pas savoir si le visiteur venait
 * de `/en`. Elle parle donc aux deux, chacun dans sa langue.
 */
export function NotFoundContent() {
  return (
    <>
      {LOCALES.map((locale, index) => {
        const c = content(locale);
        const t = c.pages.notFound;
        const l = (path: string) => localePath(locale, path);

        return (
          <Section key={locale} tone={index > 0 ? 'tinted' : 'plain'}>
            <div lang={locale}>
              <SectionHeading
                as={index === 0 ? 'h1' : 'h2'}
                title={t.title}
                lead={t.lead}
              />
              <div className="mt-8 flex flex-wrap gap-3">
                <ActionLink href={l('/')}>{t.home}</ActionLink>
                <ActionLink href={l('/centre-aide')} variant="secondary">
                  {c.pages.help.title}
                </ActionLink>
                <ActionLink href={l('/guide')} variant="secondary">
                  {c.pages.guide.title}
                </ActionLink>
              </div>
            </div>
          </Section>
        );
      })}
    </>
  );
}
