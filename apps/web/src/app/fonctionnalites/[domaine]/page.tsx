import type { Metadata } from 'next';
import { notFound } from 'next/navigation';

import { BrowserFrame } from '@/components/browser-frame';
import { FeatureCard } from '@/components/feature-card';
import { PhoneMockup } from '@/components/phone-mockup';
import {
  ActionLink,
  Breadcrumb,
  Card,
  PageHeader,
  Section,
  SectionHeading,
} from '@/components/ui';
import { FEATURE_PAGES, findFeatureGroup } from '@/content/features';
import { DOMAIN_SCREENS } from '@/content/mockups';
import { DOMAIN_PHOTOS } from '@/content/photos';
import { DOMAIN_SCREENSHOTS } from '@/content/screens';
import { TRIAL_URL } from '@/content/site';

type PageProps = {
  params: Promise<{ domaine: string }>;
};

export function generateStaticParams() {
  return FEATURE_PAGES.map((group) => ({ domaine: group.slug }));
}

export async function generateMetadata({
  params,
}: PageProps): Promise<Metadata> {
  const { domaine } = await params;
  const group = findFeatureGroup(domaine);

  if (!group?.page) {
    return { title: 'Domaine introuvable' };
  }

  return {
    title: group.title,
    description: group.intro,
    alternates: { canonical: `/fonctionnalites/${group.slug}` },
  };
}

export default async function FeatureDomainPage({ params }: PageProps) {
  const { domaine } = await params;
  const group = findFeatureGroup(domaine);

  // `page` absent signifie « ce domaine n’a pas de sous-page » : le servir
  // ici produirait une page maigre, indexée, qui répète la page mère.
  if (!group?.page) {
    notFound();
  }

  // Le domaine suivant, en boucle : on parcourt les sept sans cul-de-sac.
  const position = FEATURE_PAGES.findIndex((item) => item.slug === group.slug);
  const next = FEATURE_PAGES.at((position + 1) % FEATURE_PAGES.length);
  // Une vraie capture l’emporte sur l’écran dessiné quand elle existe.
  const screenshot = DOMAIN_SCREENSHOTS[group.slug];
  const screen = screenshot ? undefined : DOMAIN_SCREENS[group.slug];

  return (
    <>
      <PageHeader
        title={group.title}
        lead={group.intro}
        photo={DOMAIN_PHOTOS[group.slug]}
        before={
          <Breadcrumb
            items={[
              { href: '/fonctionnalites', label: 'Fonctionnalités' },
              {
                href: `/fonctionnalites/${group.slug}`,
                label: group.title,
              },
            ]}
          />
        }
      >
        <p className="mt-3 max-w-3xl leading-relaxed text-blue-primary/70">
          {group.page.lead}
        </p>
      </PageHeader>

      <Section>
        {screenshot ? (
          <div className="mb-16" data-reveal="">
            <BrowserFrame screen={screenshot} />
          </div>
        ) : null}
        <div className="grid items-start gap-12 lg:grid-cols-[1fr_auto]">
          <div>
            <SectionHeading title="Ce que vous faites" />
            <div
              className="mt-10 grid gap-6 md:grid-cols-2"
              data-reveal-group=""
            >
              {group.features.map((feature) => (
                <FeatureCard key={feature.slug} feature={feature} />
              ))}
            </div>
          </div>
          {screen ? (
            <div className="lg:sticky lg:top-24 lg:w-72" data-reveal="">
              <PhoneMockup screen={screen} />
            </div>
          ) : null}
        </div>
      </Section>

      <Section tone="tinted">
        <SectionHeading
          title="Les règles que Wousson applique"
          lead="Elles ne sont pas de simples consignes à l’écran : une saisie qui ne les respecte pas est refusée, avec la raison."
        />
        <ul className="mt-10 grid gap-6 md:grid-cols-2" data-reveal-group="">
          {group.page.rules.map((rule) => (
            <Card key={rule.title} as="li">
              <h3 className="text-lg font-bold">{rule.title}</h3>
              <p className="mt-2 leading-relaxed text-blue-primary/75">
                {rule.body}
              </p>
            </Card>
          ))}
        </ul>
      </Section>

      <Section>
        <div className="flex flex-wrap gap-3" data-reveal="">
          <ActionLink href={TRIAL_URL} external>
            Essayer Wousson
          </ActionLink>
          {next ? (
            <ActionLink
              href={`/fonctionnalites/${next.slug}`}
              variant="secondary"
            >
              {next.title}
            </ActionLink>
          ) : null}
          <ActionLink href="/fonctionnalites" variant="secondary">
            Tous les domaines
          </ActionLink>
        </div>
      </Section>
    </>
  );
}
