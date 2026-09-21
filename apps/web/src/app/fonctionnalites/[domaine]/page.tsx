import type { Metadata } from 'next';
import { notFound } from 'next/navigation';

import {
  ActionLink,
  Breadcrumb,
  Card,
  Container,
  Section,
  SectionHeading,
  StatusBadge,
} from '@/components/ui';
import {
  FEATURE_PAGES,
  STATUS_LABEL,
  findFeatureGroup,
} from '@/content/features';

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

  // Le domaine suivant, en boucle : on parcourt les six sans cul-de-sac.
  // `at` peut rendre `undefined` pour le verificateur de types ; le lien
  // disparait alors plutot que de pointer nulle part.
  const position = FEATURE_PAGES.findIndex((item) => item.slug === group.slug);
  const next = FEATURE_PAGES.at((position + 1) % FEATURE_PAGES.length);

  return (
    <>
      <section className="border-b border-blue-light-2 bg-blue-lightest py-12 sm:py-16">
        <Container>
          <Breadcrumb
            items={[
              { href: '/fonctionnalites', label: 'Fonctionnalités' },
              {
                href: `/fonctionnalites/${group.slug}`,
                label: group.title,
              },
            ]}
          />
          <h1 className="mt-4 text-3xl font-bold tracking-tight sm:text-4xl">
            {group.title}
          </h1>
          <p className="mt-4 max-w-3xl text-lg leading-relaxed text-blue-primary/80">
            {group.intro}
          </p>
          <p className="mt-3 max-w-3xl leading-relaxed text-blue-primary/70">
            {group.page.lead}
          </p>
        </Container>
      </section>

      {/* --- Les fonctionnalités du domaine ------------------------------ */}
      <Section>
        <SectionHeading as="h2" title="Ce que vous faites" />
        <div className="mt-10 grid gap-6 md:grid-cols-2">
          {group.features.map((feature) => (
            <Card key={feature.slug} as="article">
              <StatusBadge
                label={STATUS_LABEL[feature.status]}
                tone={feature.status}
              />
              <h3 className="mt-3 text-lg font-bold">{feature.title}</h3>
              <p className="mt-2 leading-relaxed text-blue-primary/75">
                {feature.summary}
              </p>
              <ul className="mt-4 space-y-2">
                {feature.details.map((detail) => (
                  <li
                    key={detail}
                    className="flex gap-2 text-sm leading-relaxed text-blue-primary/75"
                  >
                    <span
                      aria-hidden="true"
                      className="mt-2 h-1 w-1 shrink-0 rounded-full bg-blue-primary/40"
                    />
                    <span>{detail}</span>
                  </li>
                ))}
              </ul>
            </Card>
          ))}
        </div>
      </Section>

      {/*
        LES RÈGLES SONT CE QUI JUSTIFIE CETTE PAGE. Un acheteur professionnel
        décide sur ce que le produit garantit, pas sur une liste de verbes.
        Elles sont aussi ce qu’aucune page mère ne peut porter sans devenir
        illisible.
      */}
      <Section tone="tinted">
        <SectionHeading
          as="h2"
          title="Les règles que Wousson applique"
          lead="Elles sont tenues par le serveur, pas seulement affichées. Un refus de l’application est un refus de la base."
        />
        <ul className="mt-10 grid gap-6 md:grid-cols-2">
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
        <div className="flex flex-wrap gap-3">
          <ActionLink href="/tarifs">Voir les tarifs</ActionLink>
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
