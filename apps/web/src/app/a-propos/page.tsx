import type { Metadata } from 'next';
import Link from 'next/link';

import {
  ActionLink,
  Card,
  Container,
  Section,
  SectionHeading,
} from '@/components/ui';
import { PUBLISHER, WHATSAPP_DISPLAY } from '@/content/legal';

export const metadata: Metadata = {
  title: 'À propos',
  description:
    'Pourquoi Wousson existe, pour qui le produit est conçu, et comment ' +
    'il est construit.',
  alternates: { canonical: '/a-propos' },
};

/**
 * Les partis pris techniques, exposés au public.
 *
 * ILS SONT VÉRIFIABLES. Chacun correspond à une décision d'architecture
 * écrite dans `docs/architecture/`. Un acheteur professionnel a le droit
 * de savoir ce sur quoi il s'engage, et ces choix se voient à l'usage.
 */
const PRINCIPLES = [
  {
    title: 'Les données de chaque ferme sont isolées',
    body:
      'Chaque enregistrement porte son organisation, et le serveur refuse ' +
      "toute lecture hors de son périmètre. L'isolation est appliquée par " +
      "la base de données, pas par l'application : une erreur d'écran ne " +
      'peut pas ouvrir les données du voisin.',
  },
  {
    title: 'Aucun total n’est stocké',
    body:
      "L'effectif, le taux de ponte et les marges se recalculent à partir " +
      'des événements saisis. Un chiffre affiché est donc toujours la ' +
      'somme de ce qui a été enregistré, jamais une valeur recopiée qui ' +
      'aurait pu dériver.',
  },
  {
    title: 'Une seule base de code',
    body:
      'Le téléphone, la tablette et le navigateur exécutent la même ' +
      "application. Ce n'est pas trois produits à maintenir : une " +
      'correction arrive partout en même temps.',
  },
  {
    title: 'Le produit dit quand il ne peut pas',
    body:
      "Sans réseau, l'application l'affiche et n'enregistre rien. Elle ne " +
      "fait jamais semblant d'avoir enregistré, parce qu'une saisie perdue " +
      'sans le savoir coûte plus cher qu’une saisie refusée.',
  },
];

export default function AboutPage() {
  return (
    <>
      <section className="border-b border-blue-light-2 bg-blue-lightest py-16 sm:py-20">
        <Container>
          <SectionHeading
            as="h1"
            title="À propos de Wousson"
            lead="Un logiciel de gestion pour les fermes avicoles pondeuses de Guinée et d'Afrique de l'Ouest."
          />
        </Container>
      </section>

      <Section>
        <SectionHeading title="Pourquoi le produit existe" />
        <div className="mt-8 max-w-3xl space-y-4 leading-relaxed text-blue-primary/80">
          <p>
            Une ferme de pondeuses produit des chiffres tous les jours : des
            œufs ramassés, de l&apos;aliment sorti, des poules perdues, des
            ventes encaissées ou notées pour plus tard. Ces chiffres existent
            presque toujours. Ce qui manque, c&apos;est ce qu&apos;ils disent
            une fois rapprochés.
          </p>
          <p>
            Le coût réel d&apos;une alvéole demande de croiser l&apos;aliment
            consommé, le cheptel présent et la ponte de la période. Le calcul
            n&apos;est pas difficile, il est fastidieux — et donc il n&apos;est
            pas fait. L&apos;exploitant sait combien il vend, rarement combien
            il gagne.
          </p>
          <p>
            Wousson prend en charge ce rapprochement. La saisie reste le geste
            que l&apos;équipe fait déjà, au moment où elle le fait. Le produit
            se charge du reste : rapporter, comparer, et dire ce que la période
            a coûté et rapporté.
          </p>
        </div>
      </Section>

      <Section tone="tinted">
        <SectionHeading
          title="Pour qui"
          lead="Le produit est pensé pour une exploitation où plusieurs personnes travaillent, avec des responsabilités différentes."
        />
        <div className="mt-10 grid gap-6 sm:grid-cols-2">
          <Card>
            <h3 className="font-bold">Le gestionnaire</h3>
            <p className="mt-2 text-sm leading-relaxed text-blue-primary/75">
              Il fait tourner une ferme : il compte les œufs et les mortalités,
              tient les stocks, les ventes et les dépenses. Ses écrans de saisie
              tiennent en quelques gestes, debout, dans un poulailler.
            </p>
          </Card>
          <Card>
            <h3 className="font-bold">Le responsable</h3>
            <p className="mt-2 text-sm leading-relaxed text-blue-primary/75">
              Il gère l&apos;ensemble des fermes de l&apos;organisation, invite
              les membres et lit les indicateurs consolidés.
            </p>
          </Card>
        </div>
      </Section>

      <Section>
        <SectionHeading
          title="Comment le produit est construit"
          lead="Quatre partis pris qui décident de ce que le logiciel garantit."
        />
        <ul className="mt-10 grid gap-6 md:grid-cols-2">
          {PRINCIPLES.map((principle) => (
            <Card key={principle.title} as="li">
              <h3 className="text-lg font-bold">{principle.title}</h3>
              <p className="mt-2 leading-relaxed text-blue-primary/75">
                {principle.body}
              </p>
            </Card>
          ))}
        </ul>
      </Section>

      {/* --- État du produit -------------------------------------------- */}
      <Section tone="tinted">
        <SectionHeading
          title="Où en est le produit"
          lead="Wousson est en service depuis septembre 2026. Ce qui n'est pas encore branché est nommé ici, plutôt que découvert après signature."
        />
        <div className="mt-8 max-w-3xl space-y-4 leading-relaxed text-blue-primary/80">
          <p>
            Le suivi du cheptel, la collecte quotidienne, les stocks
            d&apos;aliment, les ventes, les dépenses, les créances et les
            indicateurs par période fonctionnent. La gestion des utilisateurs et
            des rôles également.
          </p>
          <p>
            L&apos;exploitation émet ses pièces — facture, reçu, bon
            d&apos;entrée et bon de sortie — numérotées par le serveur et
            imprimées en PDF depuis le téléphone comme depuis le navigateur.
          </p>
          <p>
            Le paiement en ligne de l&apos;abonnement, les alertes par courriel
            et la saisie hors ligne ne sont pas disponibles. La page{' '}
            <Link className="underline" href="/fonctionnalites">
              Fonctionnalités
            </Link>{' '}
            indique l&apos;état de chaque élément, disponible, en développement
            ou prévu.
          </p>
        </div>
      </Section>

      {/* --- Contact ----------------------------------------------------- */}
      <Section>
        <div id="contact" className="scroll-mt-24">
          <SectionHeading
            title="Nous contacter"
            lead="Selon ce que vous cherchez, la bonne porte n'est pas la même."
          />
          <div className="mt-10 grid gap-6 sm:grid-cols-2">
            <Card>
              <h3 className="font-bold">Vous utilisez déjà Wousson</h3>
              <p className="mt-2 text-sm leading-relaxed text-blue-primary/75">
                Le centre d&apos;aide couvre les situations qui reviennent.
                Depuis l&apos;application, l&apos;écran Centre d&apos;aide
                permet aussi de signaler un problème à l&apos;administrateur de
                la plateforme.
              </p>
              <div className="mt-4">
                <ActionLink href="/centre-aide" variant="secondary">
                  Centre d&apos;aide
                </ActionLink>
              </div>
            </Card>
            <Card>
              <h3 className="font-bold">Votre abonnement</h3>
              <p className="mt-2 text-sm leading-relaxed text-blue-primary/75">
                Le paiement en ligne n&apos;est pas encore ouvert. Pour régler
                ou prolonger un abonnement, écrivez sur WhatsApp au{' '}
                <a
                  className="underline"
                  href={`https://wa.me/${PUBLISHER.whatsapp.replace('+', '')}`}
                >
                  {WHATSAPP_DISPLAY}
                </a>
                . La période est prolongée dès réception du règlement.
              </p>
            </Card>
            <Card>
              <h3 className="font-bold">Vous découvrez le produit</h3>
              <p className="mt-2 text-sm leading-relaxed text-blue-primary/75">
                Écrivez à{' '}
                <a className="underline" href={`mailto:${PUBLISHER.email}`}>
                  {PUBLISHER.email}
                </a>
                . Wousson est édité par {PUBLISHER.name}, {PUBLISHER.place}.
              </p>
              <div className="mt-4">
                <ActionLink href="/informations-legales" variant="secondary">
                  Informations légales
                </ActionLink>
              </div>
            </Card>
          </div>
        </div>
      </Section>
    </>
  );
}
