import type { Metadata } from 'next';
import Image from 'next/image';

import { BrowserFrame } from '@/components/browser-frame';
import {
  ActionLink,
  Container,
  LinkCard,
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

              {/*
                Un seul bouton ici, vers le catalogue : l’appel WhatsApp
                est en bas de page, là où se trouve ce qu’il déclenche.
              */}
              <div className="mt-8">
                <ActionLink href={l('/fonctionnalites')} variant="inverse">
                  {t.seeFeatures}
                </ActionLink>
              </div>
            </div>
          </div>
        </Container>
      </section>

      {/*
        --- Quelques domaines --------------------------------------------
        Un aperçu, pas le catalogue : le décompte des fonctionnalités et
        les sept domaines appartiennent à la page Fonctionnalités.
      */}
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
            />
          ))}
        </ul>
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
