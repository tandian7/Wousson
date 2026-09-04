import type { Metadata } from 'next';

import {
  ActionLink,
  Card,
  Container,
  LinkCard,
  Section,
  SectionHeading,
  StatusBadge,
} from '@/components/ui';
import { GUIDE_JOURNEYS } from '@/content/guide';
import { HELP_CATEGORIES } from '@/content/help';

export const metadata: Metadata = {
  title: 'Ressources',
  description:
    "Le guide d'utilisation pour apprendre Wousson, le centre d'aide pour " +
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
        guide et une FAQ donnent un endroit où l'on ne trouve ni l'un ni
        l'autre : celui qui cherche comment saisir une vente tombe sur une
        réponse de dépannage, celui dont l'écran refuse quelque chose tombe
        sur un tutoriel.
      */}
      <Section>
        <ul className="grid gap-6 md:grid-cols-2">
          <LinkCard
            href="/guide"
            title="Guide d'utilisation"
            description="Comment se servir de Wousson, du premier écran au résultat. Treize parcours, chacun écrit pour le rôle qui l'accomplit : agent terrain, gestionnaire, responsable."
            meta={`${GUIDE_JOURNEYS.length} parcours`}
          />
          <LinkCard
            href="/centre-aide"
            title="Centre d'aide"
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
              d&apos;un agent ou d&apos;un gestionnaire.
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

      {/*
        DOCUMENTATION ET BLOG N'EXISTENT PAS ENCORE, et ne sont donc pas des
        liens. Une entrée de menu qui mène à une page vide use la confiance
        plus vite qu'une absence : on annonce, on ne fait pas semblant.
      */}
      <Section tone="tinted">
        <SectionHeading
          title="Ce qui viendra s'ajouter"
          lead="Deux ressources sont prévues. Elles ne sont pas encore écrites, et n'ont donc pas de page."
        />
        <ul className="mt-10 grid gap-6 sm:grid-cols-2">
          <Card as="li">
            <StatusBadge label="Prévu" tone="planned" />
            <h2 className="mt-3 text-lg font-bold">Documentation technique</h2>
            <p className="mt-2 leading-relaxed text-blue-primary/75">
              Le modèle de données, les règles appliquées par le serveur et
              l&apos;isolation entre organisations, pour qui veut vérifier avant
              de s&apos;engager. Ces éléments existent dans le dépôt du produit
              ; il reste à en écrire une lecture publique.
            </p>
          </Card>
          <Card as="li">
            <StatusBadge label="Prévu" tone="planned" />
            <h2 className="mt-3 text-lg font-bold">Blog</h2>
            <p className="mt-2 leading-relaxed text-blue-primary/75">
              Conduite d&apos;élevage, lecture des indicateurs, retours
              d&apos;exploitations. Rien n&apos;est publié à ce jour, et un blog
              vide vaut moins que pas de blog.
            </p>
          </Card>
        </ul>
      </Section>

      <Section>
        <SectionHeading
          title="Depuis l'application"
          lead="Le guide et le centre d'aide sont aussi embarqués dans Wousson, adaptés à votre rôle et lisibles sans réseau — on les ouvre justement quand quelque chose ne marche pas. Les pages ci-dessus en sont la version longue."
        />
      </Section>
    </>
  );
}
