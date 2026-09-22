import type { Metadata } from 'next';
import Image from 'next/image';

import { BrowserFrame } from '@/components/browser-frame';
import {
  ActionLink,
  Card,
  Container,
  LinkCard,
  PhotoFrame,
  Section,
  SectionHeading,
} from '@/components/ui';
import { content } from '@/content';
import { HOME_HIGHLIGHTS } from '@/content/features';
import { type Locale, alternates, localePath } from '@/i18n/locale';

export function homeMetadata(locale: Locale): Metadata {
  const t = content(locale).pages.home;
  return {
    title: t.meta.title,
    description: t.meta.description,
    alternates: alternates(locale, '/'),
  };
}

export function HomePage({ locale }: { locale: Locale }) {
  const c = content(locale);
  const t = c.pages.home;
  const l = (path: string) => localePath(locale, path);
  const highlights = c.featureGroups.filter((group) =>
    HOME_HIGHLIGHTS.includes(group.slug),
  );

  return (
    <>
      {/* --- Proposition de valeur ------------------------------------- */}
      <section className="relative isolate overflow-hidden bg-blue-primary">
        <Image
          src={c.photos.poulailler.src}
          alt=""
          fill
          priority
          sizes="100vw"
          className="-z-10 object-cover"
        />
        <div
          aria-hidden="true"
          className="absolute inset-0 -z-10 bg-linear-to-r from-blue-primary via-blue-primary/85 to-blue-primary/40"
        />
        <Container>
          <div className="py-20 sm:py-28">
            <div className="max-w-3xl animate-rise text-surface">
              <h1 className="text-4xl font-bold tracking-tight text-balance sm:text-5xl lg:text-6xl">
                {t.heroTitle}
              </h1>
              <p className="mt-6 text-lg leading-relaxed text-pretty text-surface/90">
                {t.heroLead}
              </p>
              <p className="mt-4 leading-relaxed text-surface/80">
                {t.heroDevices}
              </p>

              <div className="mt-8 flex flex-wrap gap-3">
                <ActionLink href={c.trialUrl} variant="inverse" external>
                  {c.pages.chrome.tryWousson}
                </ActionLink>
                <ActionLink href={l('/fonctionnalites')} variant="ghost">
                  {t.seeFeatures}
                </ActionLink>
              </div>
            </div>

            <div className="mt-14 animate-rise [animation-delay:200ms]">
              <BrowserFrame screen={c.screenshots.collecte} priority onDark />
            </div>
          </div>
        </Container>
      </section>

      {/* --- Le problème ------------------------------------------------ */}
      <Section>
        <SectionHeading title={t.problemsTitle} lead={t.problemsLead} />
        <div className="mt-10 grid items-start gap-8 lg:grid-cols-5">
          <div className="lg:sticky lg:top-24 lg:col-span-2" data-reveal="">
            <PhotoFrame photo={c.photos.eleveuse} ratio="portrait" />
          </div>
          <ul
            className="grid gap-6 sm:grid-cols-2 lg:col-span-3"
            data-reveal-group=""
          >
            {t.problems.map((problem) => (
              <Card key={problem.title} as="li">
                <h3 className="text-lg font-bold">{problem.title}</h3>
                <p className="mt-2 leading-relaxed text-blue-primary/75">
                  {problem.body}
                </p>
              </Card>
            ))}
          </ul>
        </div>
      </Section>

      {/* --- Fonctionnalités principales -------------------------------- */}
      <Section tone="tinted">
        <SectionHeading title={t.trackTitle} lead={t.trackLead} />
        <ul
          className="mt-10 grid gap-6 md:grid-cols-2 lg:grid-cols-3"
          data-reveal-group=""
        >
          {highlights.map((group) => (
            <LinkCard
              key={group.slug}
              href={l(`/fonctionnalites/${group.slug}`)}
              title={group.title}
              description={group.intro}
              meta={c.pages.features.count(group.features.length)}
            />
          ))}
        </ul>
        <div className="mt-8" data-reveal="">
          <ActionLink href={l('/fonctionnalites')} variant="secondary">
            {t.allFeatures}
          </ActionLink>
        </div>
      </Section>

      {/* --- L’application ---------------------------------------------- */}
      <Section>
        <SectionHeading title={t.appTitle} lead={t.appLead} />
        <div className="mt-10 max-w-4xl" data-reveal="">
          <BrowserFrame screen={c.screenshots.historique} />
        </div>
      </Section>

      {/* --- Appel à l’action ------------------------------------------- */}
      <section className="relative isolate overflow-hidden bg-blue-primary py-20 sm:py-24">
        <Image
          src={c.photos.pouleNid.src}
          alt=""
          fill
          sizes="100vw"
          className="-z-10 object-cover"
        />
        <div
          aria-hidden="true"
          className="absolute inset-0 -z-10 bg-blue-primary/85"
        />
        <Container>
          <div className="grid items-center gap-12 lg:grid-cols-2">
            <div className="text-surface" data-reveal="">
              <h2 className="text-3xl font-bold tracking-tight text-balance sm:text-4xl">
                {t.ctaTitle}
              </h2>
              <p className="mt-4 text-lg leading-relaxed text-surface/85">
                {t.ctaBody}
              </p>
              <div className="mt-8 flex flex-wrap gap-3">
                <ActionLink href={c.trialUrl} variant="inverse" external>
                  {t.ctaWhatsapp}
                </ActionLink>
                <ActionLink href={l('/ressources')} variant="ghost">
                  {t.ctaResources}
                </ActionLink>
              </div>
            </div>
            <div data-reveal="">
              <BrowserFrame screen={c.screenshots.connexion} onDark />
            </div>
          </div>
        </Container>
      </section>
    </>
  );
}
