import type { Metadata } from 'next';
import Link from 'next/link';

import {
  ActionLink,
  Card,
  Container,
  Section,
  SectionHeading,
} from '@/components/ui';
import {
  INTERVAL_LABEL,
  PRICING_DIMENSIONS,
  PRICING_INCLUDED,
  PRICING_PLANS,
} from '@/content/pricing';

export const metadata: Metadata = {
  title: 'Tarifs',
  description:
    "Comment l'abonnement Wousson est construit, ce qu'il comprend, et où " +
    'en est la grille tarifaire.',
  alternates: { canonical: '/tarifs' },
};

/** Montant lisible, sans dépendance de mise en forme. */
function formatPrice(amount: number, currency: string): string {
  return `${new Intl.NumberFormat('fr-FR').format(amount)} ${currency}`;
}

function limit(value: number | null, unit: string): string {
  return value === null ? `${unit} sans limite` : `${value} ${unit}`;
}

export default function PricingPage() {
  const published = PRICING_PLANS.length > 0;

  return (
    <>
      <section className="border-b border-blue-light-2 bg-blue-lightest py-16 sm:py-20">
        <Container>
          <SectionHeading
            as="h1"
            title="Tarifs"
            lead="Wousson est un produit payant. Cette page dit comment l'abonnement est construit, et ce qu'il comprend."
          />

          {/*
            L'ABSENCE DE PRIX EST DITE EN HAUT. Une page de tarification qui
            ne montre aucun montant sans l'expliquer passe pour cassée. Le
            dire évite qu'un prospect cherche un tableau qui n'existe pas.
          */}
          {published ? null : (
            <p className="mt-6 max-w-3xl rounded-card border border-red-light-2 bg-red-lightest p-4 text-sm leading-relaxed text-red-accent">
              La grille tarifaire n&apos;est pas encore publiée. Les montants
              seront affichés ici dès qu&apos;ils seront arrêtés. En attendant,
              ils se discutent directement avec Wousson : nous préférons ne rien
              annoncer plutôt qu&apos;annoncer un prix qu&apos;il faudrait
              démentir.
            </p>
          )}
        </Container>
      </section>

      {/* --- La grille, quand elle existe -------------------------------- */}
      {published ? (
        <Section>
          <SectionHeading
            title="Les offres"
            lead="Les limites sont appliquées par le serveur, pas seulement masquées dans l'application."
          />
          <ul className="mt-10 grid gap-6 md:grid-cols-2 lg:grid-cols-3">
            {PRICING_PLANS.map((plan) => (
              <Card key={plan.code} as="li">
                <h3 className="text-lg font-bold">{plan.name}</h3>
                <p className="mt-1 text-2xl font-bold">
                  {formatPrice(plan.priceAmount, plan.currency)}{' '}
                  <span className="text-sm font-normal text-blue-primary/70">
                    {INTERVAL_LABEL[plan.billingInterval]}
                  </span>
                </p>
                {/* Le second prix se lit sous le premier, jamais à sa
                    place : le marché principal est la Guinée. */}
                {plan.alternativePrices?.map((price) => (
                  <p
                    key={price.currency}
                    className="mt-1 text-sm text-blue-primary/70"
                  >
                    ou {formatPrice(price.amount, price.currency)}{' '}
                    {INTERVAL_LABEL[plan.billingInterval]}, par carte bancaire
                    ou PayPal
                  </p>
                ))}
                <p className="mt-3 leading-relaxed text-blue-primary/75">
                  {plan.description}
                </p>
                <dl className="mt-4 space-y-1 text-sm text-blue-primary/80">
                  <div>
                    <dt className="sr-only">Fermes</dt>
                    <dd>{limit(plan.maxFarms, 'fermes')}</dd>
                  </div>
                  <div>
                    <dt className="sr-only">Membres</dt>
                    <dd>{limit(plan.maxUsers, 'membres')}</dd>
                  </div>
                  <div>
                    <dt className="sr-only">Historique</dt>
                    <dd>{limit(plan.historyMonths, "mois d'historique")}</dd>
                  </div>
                  {plan.trialDays > 0 ? (
                    <div>
                      <dt className="sr-only">Essai</dt>
                      <dd>{plan.trialDays} jours d&apos;essai</dd>
                    </div>
                  ) : null}
                </dl>
              </Card>
            ))}
          </ul>
        </Section>
      ) : null}

      {/* --- Ce qui est compris ------------------------------------------ */}
      <Section tone={published ? 'tinted' : 'plain'}>
        <SectionHeading
          title="Ce que l'abonnement comprend"
          lead="Tout le produit. Il n'y a pas de fonctionnalité réservée à une offre supérieure : ce qui existe est disponible."
        />
        <ul className="mt-10 grid gap-x-10 gap-y-3 sm:grid-cols-2">
          {PRICING_INCLUDED.map((item) => (
            <li
              key={item}
              className="flex gap-3 leading-relaxed text-blue-primary/80"
            >
              <span
                aria-hidden="true"
                className="mt-2 h-1.5 w-1.5 shrink-0 rounded-full bg-blue-primary"
              />
              <span>{item}</span>
            </li>
          ))}
        </ul>
        <p className="mt-8 max-w-3xl leading-relaxed text-blue-primary/70">
          Le paiement en ligne de l&apos;abonnement, les alertes par courriel et
          la saisie hors ligne ne sont pas disponibles, et ne sont donc pas
          vendus. La page{' '}
          <Link className="underline" href="/fonctionnalites">
            Fonctionnalités
          </Link>{' '}
          indique l&apos;état de chaque élément.
        </p>
      </Section>

      {/* --- Sur quoi les offres se différencient ------------------------ */}
      <Section tone={published ? 'plain' : 'tinted'}>
        <SectionHeading
          title="Comment l'offre est construite"
          lead="Quatre dimensions, et pas une de plus. Elles sont portées par le catalogue et vérifiées par le serveur."
        />
        <ul className="mt-10 grid gap-6 sm:grid-cols-2">
          {PRICING_DIMENSIONS.map((dimension) => (
            <Card key={dimension.title} as="li">
              <h3 className="text-lg font-bold">{dimension.title}</h3>
              <p className="mt-2 leading-relaxed text-blue-primary/75">
                {dimension.body}
              </p>
            </Card>
          ))}
        </ul>
      </Section>

      {/* --- Commencer ---------------------------------------------------- */}
      <Section>
        <div id="commencer" className="scroll-mt-24">
          <SectionHeading
            title="Commencer avec Wousson"
            lead="L'ouverture d'une organisation se fait avec nous. Ce n'est pas une lourdeur administrative : elle engage votre structure, et une ferme mal rattachée fausse les chiffres de tout le monde."
          />
          <div className="mt-8 max-w-3xl space-y-4 leading-relaxed text-blue-primary/80">
            <p>
              Nous ouvrons votre organisation et votre première ferme, puis vous
              invitez votre équipe. Un agent et un gestionnaire se rattachent à
              une ferme, un responsable couvre l&apos;organisation : ce
              rattachement décide de ce que chacun voit.
            </p>
            <p>
              Il n&apos;y a pas d&apos;inscription en libre-service
              aujourd&apos;hui, et pas de bouton qui promettrait un compte
              immédiat. Le guide décrit la mise en route, étape par étape.
            </p>
          </div>
          <div className="mt-8 flex flex-wrap gap-3">
            <ActionLink href="/a-propos#contact">Nous contacter</ActionLink>
            <ActionLink href="/guide/bien-demarrer" variant="secondary">
              Lire la mise en route
            </ActionLink>
          </div>
        </div>
      </Section>

      {/* --- Le règlement ------------------------------------------------- */}
      <Section tone="tinted">
        <SectionHeading
          title="Comment on règle aujourd'hui"
          lead="Directement avec Wousson. L'encaissement depuis l'application n'est pas en service."
        />
        <div className="mt-8 max-w-3xl space-y-4 leading-relaxed text-blue-primary/80">
          <p>
            L&apos;abonnement se suit dans l&apos;application, rubrique
            Facturation des paramètres : le plan, la période en cours et
            l&apos;état du compte y sont lisibles. Le règlement, lui, se fait
            hors de l&apos;application.
          </p>
          <p>
            Orange Money, MTN Money, Wave, le virement et la carte bancaire sont
            les moyens que le catalogue reconnaît. Les brancher à
            l&apos;application est annoncé « en développement » sur la page
            Fonctionnalités, et pas autrement : tant qu&apos;un bouton de
            paiement n&apos;encaisse rien, il ne sert personne.
          </p>
          <p>
            Un abonnement échu suspend la saisie, jamais la lecture. Vos
            chiffres restent consultables : retenir des données qui vous
            appartiennent ne ferait payer personne plus vite.
          </p>
        </div>
        <div className="mt-8">
          <ActionLink href="/fonctionnalites" variant="secondary">
            Voir les fonctionnalités
          </ActionLink>
        </div>
      </Section>
    </>
  );
}
