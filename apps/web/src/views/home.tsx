import type { Metadata } from 'next';
import type { ReactNode } from 'react';

import { type IconName, domainIcon } from '@/components/icon';
import {
  ActionLink,
  Container,
  IconList,
  SectionHeading,
} from '@/components/ui';
import { content } from '@/content';
import { PRICE } from '@/content/site';
import { type Locale, alternates, localePath } from '@/i18n/locale';

export function homeMetadata(locale: Locale): Metadata {
  const t = content(locale).pages.home;
  return {
    title: t.meta.title,
    description: t.meta.description,
    alternates: alternates(locale, '/'),
  };
}

/** Une icône par problème puis par résultat, dans l’ordre de `pages.ts`. */
const PROBLEM_ICONS: readonly IconName[] = [
  'grain',
  'egg',
  'payments',
  'requestQuote',
];
const RESULT_ICONS: readonly IconName[] = [
  'verified',
  'checkCircle',
  'trendingUp',
  'visibility',
];

function withIcons<T extends { title: string }>(
  items: readonly T[],
  icons: readonly IconName[],
) {
  return items.map((item, index) => {
    const icon = icons[index];
    // Un point ajouté sans icône arrête la construction.
    if (!icon) {
      throw new Error(`Aucune icône pour « ${item.title} ».`);
    }
    return { ...item, icon };
  });
}

/** Une section de l’accueil : le titre à gauche, son contenu à droite. */
function Split({
  title,
  lead,
  children,
}: {
  title: string;
  lead?: string;
  children: ReactNode;
}) {
  return (
    <section className="border-t border-blue-light-2 py-16 sm:py-24">
      <Container>
        <div className="grid gap-12 lg:grid-cols-[2fr_3fr] lg:gap-16">
          <div className="appear">
            <SectionHeading title={title} lead={lead} />
          </div>
          <div className="appear">{children}</div>
        </div>
      </Container>
    </section>
  );
}

/**
 * L’accueil : convaincre, nommer le problème, montrer les six domaines, dire
 * ce que l’éleveur y gagne, puis l’inviter à écrire.
 *
 * Aucun logo ni chiffre de client : la page ne montre que ce qui est vrai du
 * produit.
 */
export function HomePage({ locale }: { locale: Locale }) {
  const c = content(locale);
  const t = c.pages.home;
  const l = (path: string) => localePath(locale, path);
  const domains = t.domains.map((domain) => {
    const group = c.featureGroups.find((item) => item.slug === domain.slug);
    if (!group) {
      throw new Error(`Domaine inconnu sur l’accueil : « ${domain.slug} ».`);
    }
    return { ...domain, name: group.title };
  });

  return (
    <>
      <section className="py-16 sm:py-24">
        <Container>
          <div className="mx-auto max-w-4xl text-center">
            <h1 className="animate-rise text-4xl leading-[1.05] font-bold tracking-tighter text-balance sm:text-6xl lg:text-7xl">
              {t.heroTitle}
            </h1>
            <p className="mx-auto mt-6 max-w-2xl animate-rise text-lg leading-relaxed text-pretty text-blue-primary/80 [animation-delay:130ms] sm:text-xl">
              {t.heroLead}
            </p>
            <div className="mt-10 flex animate-pop flex-wrap justify-center gap-3 [animation-delay:260ms]">
              <ActionLink href={c.trialUrl}>
                {c.pages.chrome.ctaTry(PRICE.trialDays)}
              </ActionLink>
              <ActionLink href={l('/fonctionnalites')} variant="secondary">
                {t.seeFeatures}
              </ActionLink>
            </div>
          </div>
        </Container>
      </section>

      <Split title={t.problemTitle} lead={t.problemLead}>
        <IconList
          columns={2}
          headingLevel="h3"
          items={withIcons(t.problems, PROBLEM_ICONS)}
        />
      </Split>

      <Split title={t.solutionTitle} lead={t.solutionLead}>
        <IconList
          columns={2}
          headingLevel="h3"
          items={domains.map((domain) => ({
            icon: domainIcon(domain.slug),
            title: domain.name,
            body: domain.body,
            href: `${l('/fonctionnalites')}/#${domain.slug}`,
          }))}
        />
      </Split>

      <Split title={t.resultsTitle}>
        <IconList
          columns={2}
          headingLevel="h3"
          items={withIcons(t.results, RESULT_ICONS)}
        />
      </Split>

      <section className="pb-16 sm:pb-24">
        <Container>
          <div className="appear rounded-card bg-blue-primary px-6 py-14 text-center text-surface sm:px-12 sm:py-20">
            <h2 className="mx-auto max-w-2xl text-3xl font-bold tracking-tight text-balance sm:text-4xl">
              {t.ctaTitle}
            </h2>
            <p className="mx-auto mt-4 max-w-xl text-lg leading-relaxed text-pretty">
              {t.ctaBody(PRICE.trialDays)}
            </p>
            <div className="mt-10 flex flex-wrap justify-center gap-3">
              <ActionLink href={c.whatsappUrl} variant="inverse" external>
                {t.ctaWhatsapp}
              </ActionLink>
              <ActionLink href={c.trialUrl} variant="ghost">
                {c.pages.chrome.ctaTry(PRICE.trialDays)}
              </ActionLink>
            </div>
          </div>
        </Container>
      </section>
    </>
  );
}
