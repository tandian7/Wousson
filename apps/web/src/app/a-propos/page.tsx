import type { Metadata } from 'next';

import {
  ActionLink,
  Card,
  PageHeader,
  Section,
  SectionHeading,
} from '@/components/ui';
import { PUBLISHER, WHATSAPP_DISPLAY } from '@/content/legal';
import { PHOTOS } from '@/content/photos';

export const metadata: Metadata = {
  title: 'À propos',
  description:
    'Pourquoi Wousson existe, pour qui le produit est conçu, et comment ' +
    'il est construit.',
  alternates: { canonical: '/a-propos' },
};

/**
 * Les engagements du produit, dits en bénéfices pour l’exploitant.
 *
 * Chacun correspond à une décision écrite dans `docs/architecture/` : ils
 * se vérifient à l’usage.
 */
const PRINCIPLES = [
  {
    title: 'Vos données restent les vôtres',
    body:
      'Chaque organisation ne voit que ses propres fermes. Cette ' +
      'séparation ne dépend pas de l’écran affiché : aucune erreur de ' +
      'manipulation ne peut ouvrir les chiffres d’une autre exploitation.',
  },
  {
    title: 'Des chiffres qui ne dérivent pas',
    body:
      'L’effectif, le taux de ponte et les marges se recalculent à partir ' +
      'de ce que votre équipe a saisi. Un chiffre affiché est toujours la ' +
      'somme de ce qui a été enregistré, jamais une valeur recopiée.',
  },
  {
    title: 'Le même outil sur tous vos écrans',
    body:
      'Le téléphone, la tablette et l’ordinateur ouvrent la même ' +
      'application, avec les mêmes chiffres. Une amélioration arrive ' +
      'partout le même jour.',
  },
  {
    title: 'Le produit dit quand il ne peut pas',
    body:
      'Sans réseau, l’application l’affiche et n’enregistre rien. Elle ne ' +
      'fait jamais semblant d’avoir enregistré, parce qu’une saisie perdue ' +
      'sans le savoir coûte plus cher qu’une saisie refusée.',
  },
];

export default function AboutPage() {
  return (
    <>
      <PageHeader
        title="À propos de Wousson"
        lead="Un logiciel de gestion pour les fermes avicoles pondeuses de Guinée et d’Afrique de l’Ouest."
        photo={PHOTOS.eleveuse}
      />

      <Section>
        <SectionHeading title="Pourquoi le produit existe" />
        <div
          className="mt-8 max-w-3xl space-y-4 leading-relaxed text-blue-primary/80"
          data-reveal=""
        >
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
        <div className="mt-10 grid gap-6 sm:grid-cols-2" data-reveal-group="">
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
          title="Ce que Wousson garantit"
          lead="Quatre engagements qui décident de ce que le logiciel garantit."
        />
        <ul className="mt-10 grid gap-6 md:grid-cols-2" data-reveal-group="">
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

      {/* --- Contact ----------------------------------------------------- */}
      <Section>
        <div id="contact" className="scroll-mt-24">
          <SectionHeading
            title="Nous contacter"
            lead="Selon ce que vous cherchez, la bonne porte n’est pas la même."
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
                Pour régler ou prolonger un abonnement, écrivez sur WhatsApp au{' '}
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
