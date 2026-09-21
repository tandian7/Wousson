import type { Metadata } from 'next';
import Image from 'next/image';

import { PhoneMockup } from '@/components/phone-mockup';
import {
  ActionLink,
  Card,
  Container,
  LinkCard,
  PhotoFrame,
  Section,
  SectionHeading,
} from '@/components/ui';
import { FEATURE_GROUPS, HOME_HIGHLIGHTS } from '@/content/features';
import { HOME_SCREEN } from '@/content/mockups';
import { PHOTOS } from '@/content/photos';
import { TRIAL_URL } from '@/content/site';

export const metadata: Metadata = {
  title: 'Wousson : gestion de fermes avicoles pondeuses',
  description:
    'Suivez le cheptel, la ponte, les stocks et les marges de votre ferme ' +
    'avicole. Conçu pour la Guinée et l’Afrique de l’Ouest.',
  alternates: { canonical: '/' },
};

/**
 * Les problèmes que le produit adresse.
 *
 * DES SITUATIONS, PAS DES ARGUMENTS. Chacune est vérifiable par un
 * exploitant : soit il la reconnaît, soit il passe son chemin.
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

/** Ce que le terrain impose, et qui a décidé de la conception. */
const CONTEXT = [
  {
    title: 'On saisit debout',
    body:
      'On compte à 18 h dans un poulailler, parfois avec des gants. ' +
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

  return (
    <>
      {/* --- Proposition de valeur ------------------------------------- */}
      <section className="relative isolate overflow-hidden bg-blue-primary">
        <Image
          src={PHOTOS.poulailler.src}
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
          <div className="grid items-center gap-12 py-20 sm:py-28 lg:grid-cols-[1fr_auto] lg:gap-16">
            <div className="max-w-2xl animate-rise text-surface">
              <h1 className="text-4xl font-bold tracking-tight text-balance sm:text-5xl lg:text-6xl">
                Savoir ce que votre ferme produit, et ce qu’elle vous rapporte
              </h1>
              <p className="mt-6 text-lg leading-relaxed text-pretty text-surface/90">
                Wousson suit une ferme de pondeuses au jour le jour : le
                cheptel, la ponte, les stocks et l’argent. Le coût de production
                par alvéole et la marge nette se lisent en moins de trois clics.
              </p>
              <p className="mt-4 leading-relaxed text-surface/80">
                Une seule application pour le téléphone, la tablette et
                l’ordinateur.
              </p>

              <div className="mt-8 flex flex-wrap gap-3">
                <ActionLink href={TRIAL_URL} variant="inverse" external>
                  Essayer Wousson
                </ActionLink>
                <ActionLink href="/fonctionnalites" variant="ghost">
                  Voir les fonctionnalités
                </ActionLink>
              </div>
            </div>

            <div className="hidden w-72 animate-rise [animation-delay:200ms] sm:block sm:justify-self-center lg:justify-self-end">
              <PhoneMockup screen={HOME_SCREEN} float onDark />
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
        <div className="mt-10 grid items-start gap-8 lg:grid-cols-5">
          <div className="lg:sticky lg:top-24 lg:col-span-2" data-reveal="">
            <PhotoFrame photo={PHOTOS.eleveuse} ratio="portrait" />
          </div>
          <ul
            className="grid gap-6 sm:grid-cols-2 lg:col-span-3"
            data-reveal-group=""
          >
            {PROBLEMS.map((problem) => (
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
        <SectionHeading
          title="Ce que vous suivez"
          lead="Sept domaines, reliés entre eux : la ponte se lit rapportée au cheptel, la marge rapportée à l’aliment consommé. En voici cinq."
        />
        <ul
          className="mt-10 grid gap-6 md:grid-cols-2 lg:grid-cols-3"
          data-reveal-group=""
        >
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
        <div className="mt-8" data-reveal="">
          <ActionLink href="/fonctionnalites" variant="secondary">
            Voir toutes les fonctionnalités
          </ActionLink>
        </div>
      </Section>

      {/* --- Le contexte ------------------------------------------------ */}
      <Section>
        <div className="grid items-center gap-10 lg:grid-cols-2 lg:gap-14">
          <div>
            <SectionHeading
              title="Pensé pour la Guinée et l’Afrique de l’Ouest"
              lead="Les contraintes du terrain ont décidé de la conception, pas l’inverse."
            />
            <ul className="mt-8 space-y-4" data-reveal-group="">
              {CONTEXT.map((item) => (
                <Card key={item.title} as="li">
                  <h3 className="font-bold">{item.title}</h3>
                  <p className="mt-2 text-sm leading-relaxed text-blue-primary/75">
                    {item.body}
                  </p>
                </Card>
              ))}
            </ul>
          </div>
          <div data-reveal="">
            <PhotoFrame photo={PHOTOS.equipe} ratio="portrait" />
          </div>
        </div>
      </Section>

      {/* --- Appel à l’action ------------------------------------------- */}
      <section className="relative isolate overflow-hidden bg-blue-primary py-20 sm:py-24">
        <Image
          src={PHOTOS.pouleNid.src}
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
          <div className="max-w-2xl text-surface" data-reveal="">
            <h2 className="text-3xl font-bold tracking-tight text-balance sm:text-4xl">
              Commencer avec Wousson
            </h2>
            <p className="mt-4 text-lg leading-relaxed text-surface/85">
              Écrivez-nous sur WhatsApp : nous ouvrons votre organisation et vos
              fermes. Le guide explique ensuite chaque écran, rôle par rôle.
            </p>
            <div className="mt-8 flex flex-wrap gap-3">
              <ActionLink href={TRIAL_URL} variant="inverse" external>
                Écrire sur WhatsApp
              </ActionLink>
              <ActionLink href="/ressources" variant="ghost">
                Guide et centre d’aide
              </ActionLink>
            </div>
          </div>
        </Container>
      </section>
    </>
  );
}
