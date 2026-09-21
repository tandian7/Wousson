import type { Metadata } from 'next';
import { notFound } from 'next/navigation';

import {
  ActionLink,
  Breadcrumb,
  Card,
  Container,
  Section,
} from '@/components/ui';
import { HELP_CATEGORIES, findHelpCategory } from '@/content/help';

type PageProps = {
  params: Promise<{ categorie: string }>;
};

/**
 * Les dix catégories sont connues à la compilation.
 *
 * Le site est donc entièrement statique : aucune requête au chargement,
 * ce qui compte sur une connexion mobile lente.
 */
export function generateStaticParams() {
  return HELP_CATEGORIES.map((category) => ({ categorie: category.slug }));
}

export async function generateMetadata({
  params,
}: PageProps): Promise<Metadata> {
  const { categorie } = await params;
  const category = findHelpCategory(categorie);

  if (!category) {
    return { title: 'Rubrique introuvable' };
  }

  return {
    title: category.title,
    description: category.summary,
    alternates: { canonical: `/centre-aide/${category.slug}` },
  };
}

export default async function HelpCategoryPage({ params }: PageProps) {
  const { categorie } = await params;
  const category = findHelpCategory(categorie);

  if (!category) {
    notFound();
  }

  return (
    <>
      <section className="border-b border-blue-light-2 bg-blue-lightest py-12 sm:py-16">
        <Container>
          <Breadcrumb
            items={[
              { href: '/ressources', label: 'Ressources' },
              { href: '/centre-aide', label: 'Centre d’aide' },
              { href: `/centre-aide/${category.slug}`, label: category.title },
            ]}
          />
          <h1 className="mt-4 text-3xl font-bold tracking-tight sm:text-4xl">
            {category.title}
          </h1>
          <p className="mt-4 max-w-3xl text-lg leading-relaxed text-blue-primary/75">
            {category.summary}
          </p>
        </Container>
      </section>

      <Section>
        <div className="space-y-6">
          {category.articles.map((article) => (
            <Card key={article.slug} as="article">
              <div id={article.slug} className="scroll-mt-24">
                <h2 className="text-lg font-bold">{article.question}</h2>
                <div className="mt-3 space-y-3 leading-relaxed text-blue-primary/80">
                  {article.answer.map((paragraph) => (
                    <p key={paragraph}>{paragraph}</p>
                  ))}
                </div>
              </div>
            </Card>
          ))}
        </div>

        <div className="mt-10 flex flex-wrap gap-3">
          <ActionLink href="/centre-aide" variant="secondary">
            Toutes les rubriques
          </ActionLink>
          <ActionLink href="/guide" variant="secondary">
            Guide d&apos;utilisation
          </ActionLink>
        </div>
      </Section>
    </>
  );
}
