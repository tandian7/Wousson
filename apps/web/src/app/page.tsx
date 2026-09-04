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
import {
  FEATURE_GROUPS,
  HOME_HIGHLIGHTS,
  STATUS_LABEL,
} from '@/content/features';
import { TRIAL_PATH } from '@/content/site';

export const metadata: Metadata = {
  title: 'Wousson : gestion de fermes avicoles pondeuses',
  description:
    'Suivez le cheptel, la ponte, les stocks et les marges de votre ferme ' +
    "avicole. Conçu pour la Guinée et l'Afrique de l'Ouest.",
  alternates: { canonical: '/' },
};

/**
 * Les problèmes que le produit adresse.
 *
 * DES SITUATIONS, PAS DES ARGUMENTS. Chacune est vérifiable par un
 * exploitant : soit il la reconnaît, soit il passe son chemin. Une promesse
 * qu'il ne reconnaît pas ne le convaincra pas davantage.
 */
const PROBLEMS = [
  {
    title: 'Le cahier ne dit pas si la ferme gagne de l’argent',
    body:
      'On note les œufs, parfois les dépenses. Mais le coût réel d’une ' +
      'alvéole demande de croiser l’aliment, le cheptel et la ponte, et ' +
      'personne ne refait ce calcul chaque semaine.',
  },
  {
    title: 'Un effectif recopié dérive',
    body:
      'Chaque recopie d’un total est une occasion de se tromper. Six mois ' +
      'plus tard, plus personne ne sait où l’écart est apparu, ni combien ' +
      'de poules il y a vraiment.',
  },
  {
    title: 'Ce qui est dû finit par être oublié',
    body:
      'Une vente à crédit sur un marché se retient de tête. Les créances ' +
      'anciennes se perdent, et la trésorerie manque sans qu’on sache où ' +
      'elle est passée.',
  },
  {
    title: 'Qui a compté, et quand',
    body:
      'Quand plusieurs personnes saisissent, une correction efface parfois ' +
      'le travail d’un autre. Sans trace, un désaccord ne se tranche pas.',
  },
];

/**
 * Ce que le terrain impose.
 *
 * Ces trois contraintes ont décidé de la conception, pas l'inverse : elles
 * viennent de la façon dont une ferme fonctionne réellement.
 */
const CONTEXT = [
  {
    title: 'On saisit debout',
    body:
      'L’agent compte à 18 h dans un poulailler, parfois avec des gants. ' +
      'Les écrans de saisie emploient de grands boutons plutôt qu’un ' +
      'clavier, et tiennent en quelques gestes.',
  },
  {
    title: 'Le réseau se dit',
    body:
      'Quand la connexion manque, l’application l’affiche et n’enregistre ' +
      'rien. Elle ne fait jamais semblant d’avoir enregistré : une saisie ' +
      'confirmée est acquise.',
  },
  {
    title: 'On compte en alvéoles',
    body:
      'La saisie suit le geste réel : des alvéoles de 30 œufs, puis les ' +
      'œufs à l’unité. Le produit s’adapte au métier, et non l’inverse.',
  },
];

export default function HomePage() {
  const highlights = FEATURE_GROUPS.filter((group) =>
    HOME_HIGHLIGHTS.includes(group.slug),
  );

  const upcoming = FEATURE_GROUPS.find((group) => group.slug === 'a-venir');

  return (
    <>
      {/* --- Proposition de valeur ------------------------------------- */}
      <section className="border-b border-blue-light-2 bg-blue-lightest py-20 sm:py-28">
        <Container>
          <div className="max-w-3xl">
            <h1 className="text-4xl font-bold tracking-tight sm:text-5xl">
              Savoir ce que votre ferme produit, et ce qu’elle vous rapporte
            </h1>
            <p className="mt-6 text-lg leading-relaxed text-blue-primary/80">
              Wousson suit une ferme de pondeuses au jour le jour : le cheptel,
              la ponte, les stocks et l’argent. Le coût de production par
              alvéole et la marge nette se lisent en moins de trois clics.
            </p>
            <p className="mt-4 leading-relaxed text-blue-primary/70">
              Une seule application pour le téléphone, la tablette et le
              navigateur. Ce ne sont pas trois produits : c’est le même, qui
              s’adapte à la largeur de l’écran.
            </p>

            <div className="mt-8 flex flex-wrap gap-3">
              <ActionLink href={TRIAL_PATH}>Essayer Wousson</ActionLink>
              <ActionLink href="/fonctionnalites" variant="secondary">
                Voir les fonctionnalités
              </ActionLink>
            </div>
          </div>
        </Container>
      </section>

      {/* --- Le problème ------------------------------------------------ */}
      <Section>
        <SectionHeading
          title="Ce que Wousson résout"
          lead="Quatre situations que connaît toute ferme de pondeuses, et dont le produit prend la charge."
        />
        <ul className="mt-10 grid gap-6 sm:grid-cols-2">
          {PROBLEMS.map((problem) => (
            <Card key={problem.title} as="li">
              <h3 className="text-lg font-bold">{problem.title}</h3>
              <p className="mt-2 leading-relaxed text-blue-primary/75">
                {problem.body}
              </p>
            </Card>
          ))}
        </ul>
      </Section>

      {/* --- Fonctionnalités principales -------------------------------- */}
      <Section tone="tinted">
        <SectionHeading
          title="Ce que vous suivez"
          lead="Sept domaines, reliés entre eux : la ponte se lit rapportée au cheptel, la marge rapportée à l'aliment consommé. En voici cinq."
        />
        <ul className="mt-10 grid gap-6 md:grid-cols-2">
          {highlights.map((group) => (
            <LinkCard
              key={group.slug}
              href={`/fonctionnalites/${group.slug}`}
              title={group.title}
              description={group.intro}
              meta={`${group.features.length} fonctionnalités`}
            />
          ))}
        </ul>
        <div className="mt-8">
          <ActionLink href="/fonctionnalites" variant="secondary">
            Voir toutes les fonctionnalités
          </ActionLink>
        </div>
      </Section>

      {/* --- Le contexte ------------------------------------------------ */}
      <Section>
        <SectionHeading
          title="Pensé pour la Guinée et l'Afrique de l'Ouest"
          lead="Les contraintes du terrain ont décidé de la conception, pas l'inverse."
        />
        <div className="mt-10 grid gap-6 sm:grid-cols-3">
          {CONTEXT.map((item) => (
            <Card key={item.title}>
              <h3 className="font-bold">{item.title}</h3>
              <p className="mt-2 text-sm leading-relaxed text-blue-primary/75">
                {item.body}
              </p>
            </Card>
          ))}
        </div>
      </Section>

      {/* --- État du produit -------------------------------------------- */}
      {upcoming ? (
        <Section tone="tinted">
          <SectionHeading
            title="Où en est le produit"
            lead="Wousson est en service. Le métier fonctionne ; ces trois points ne sont pas encore branchés, et les nommer vaut mieux que de les laisser découvrir."
          />
          <ul className="mt-10 grid gap-6 sm:grid-cols-3">
            {upcoming.features.map((feature) => (
              <Card key={feature.slug} as="li">
                <StatusBadge
                  label={STATUS_LABEL[feature.status]}
                  tone={feature.status}
                />
                <h3 className="mt-3 font-bold">{feature.title}</h3>
                <p className="mt-2 text-sm leading-relaxed text-blue-primary/75">
                  {feature.summary}
                </p>
              </Card>
            ))}
          </ul>
        </Section>
      ) : null}

      {/* --- Appel à l'action ------------------------------------------- */}
      <Section>
        <div className="rounded-card border border-blue-light-2 bg-blue-lightest p-8 sm:p-12">
          <h2 className="text-2xl font-bold sm:text-3xl">
            Commencer avec Wousson
          </h2>
          <p className="mt-3 max-w-2xl leading-relaxed text-blue-primary/75">
            La tarification dit comment l’abonnement est construit et ce qu’il
            comprend. Les ressources expliquent comment prendre le produit en
            main, rôle par rôle.
          </p>
          <div className="mt-6 flex flex-wrap gap-3">
            <ActionLink href="/tarifs">Voir les tarifs</ActionLink>
            <ActionLink href="/ressources" variant="secondary">
              Guide et centre d’aide
            </ActionLink>
          </div>
        </div>
      </Section>
    </>
  );
}
