import type { Metadata } from 'next';

import {
  ActionLink,
  Card,
  Container,
  LinkCard,
  Section,
  SectionHeading,
} from '@/components/ui';
import { GUIDE_JOURNEYS } from '@/content/guide';
import { HELP_CATEGORIES } from '@/content/help';

export const metadata: Metadata = {
  title: 'Ressources',
  description:
    'Le guide d’utilisation pour apprendre Wousson, le centre d’aide pour ' +
    'résoudre un blocage.',
  alternates: { canonical: '/ressources' },
};

export default function ResourcesPage() {
  const helpArticles = HELP_CATEGORIES.reduce(
    (total, category) => total + category.articles.length,
    0,
  );

  return (
    <>
      <section className="border-b border-blue-light-2 bg-blue-lightest py-16 sm:py-20">
        <Container>
          <SectionHeading
            as="h1"
            title="Ressources"
            lead="Deux documents, deux usages. Savoir lequel ouvrir fait gagner plus de temps que de chercher dans les deux."
          />
        </Container>
      </section>

      {/*
        Le choix est présenté AVANT les liens. Réunis sans distinction, un
        guide et une FAQ donnent un endroit où l’on ne trouve ni l’un ni
        l’autre : celui qui cherche comment saisir une vente tombe sur une
        réponse de dépannage, celui dont l’écran refuse quelque chose tombe
        sur un tutoriel.
      */}
      <Section>
        <ul className="grid gap-6 md:grid-cols-2">
          <LinkCard
            href="/guide"
            title="Guide d’utilisation"
            description="Comment se servir de Wousson, du premier écran au résultat. Treize parcours, chacun écrit pour le rôle qui l’accomplit : gestionnaire ou responsable."
            meta={`${GUIDE_JOURNEYS.length} parcours`}
          />
          <LinkCard
            href="/centre-aide"
            title="Centre d’aide"
            description="Une opération est refusée, un écran reste vide, un montant ne correspond pas. Des réponses courtes, classées par situation, qui disent aussi pourquoi le produit refuse."
            meta={`${helpArticles} réponses`}
          />
        </ul>

        <div className="mt-10 grid gap-6 sm:grid-cols-2">
          <Card>
            <h2 className="font-bold">Vous débutez</h2>
            <p className="mt-2 text-sm leading-relaxed text-blue-primary/75">
              Commencez par le parcours « Bien démarrer », puis lisez celui de
              votre rôle. Une demi-heure suffit à couvrir la journée type
              d&apos;un gestionnaire.
            </p>
            <div className="mt-4">
              <ActionLink href="/guide/bien-demarrer" variant="secondary">
                Bien démarrer
              </ActionLink>
            </div>
          </Card>
          <Card>
            <h2 className="font-bold">Quelque chose ne passe pas</h2>
            <p className="mt-2 text-sm leading-relaxed text-blue-primary/75">
              La plupart des refus de Wousson sont volontaires et
              s&apos;expliquent : une collecte par jour, un effectif qui ne se
              saisit pas, une dépense confirmée qui se fige. Le centre
              d&apos;aide dit lequel vous rencontrez.
            </p>
            <div className="mt-4">
              <ActionLink href="/centre-aide" variant="secondary">
                Centre d&apos;aide
              </ActionLink>
            </div>
          </Card>
        </div>
      </Section>

      <Section tone="tinted">
        <SectionHeading
          title="Depuis l’application"
          lead="Le menu de votre profil, dans Wousson, ouvre ces mêmes pages. Elles sont tenues à jour ici, en un seul endroit : ce que vous lisez depuis l’application est toujours la dernière version."
        />
      </Section>
    </>
  );
}
