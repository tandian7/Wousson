import Image from 'next/image';
import Link from 'next/link';
import type { ReactNode } from 'react';

import type { Photo } from '@/content/photos';

/**
 * Primitives partagées du site public.
 *
 * AUCUNE VALEUR VISUELLE DANS LES PAGES. `docs/design-system.md` l’interdit
 * nommément. Les couleurs, rayons et ombres viennent des tokens déclarés
 * dans `globals.css` ; les pages choisissent un composant et un état, elles
 * ne restylent jamais.
 *
 * Ces composants sont l’équivalent Web de `shared/widgets/` côté Flutter :
 * même palette, même hiérarchie, même sobriété. Le site est un autre
 * support, pas une autre marque.
 */

const FOCUS =
  'focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-blue-primary';

/** Largeur de lecture commune à toutes les pages. 16 px de marge sur mobile. */
export function Container({ children }: { children: ReactNode }) {
  return (
    <div className="mx-auto w-full max-w-6xl px-4 sm:px-6">{children}</div>
  );
}

export function Section({
  children,
  tone = 'plain',
}: {
  children: ReactNode;
  tone?: 'plain' | 'tinted';
}) {
  return (
    <section
      className={
        tone === 'tinted'
          ? 'border-y border-blue-light-2 bg-blue-lightest py-16 sm:py-24'
          : 'py-16 sm:py-24'
      }
    >
      <Container>{children}</Container>
    </section>
  );
}

/**
 * Titre de section, avec son chapeau.
 *
 * `as` laisse la page choisir le niveau réel : une page n’a qu’un `h1`, et
 * la structure sémantique compte autant pour un lecteur d’écran que pour un
 * moteur de recherche.
 */
export function SectionHeading({
  as: Tag = 'h2',
  title,
  lead,
}: {
  as?: 'h1' | 'h2' | 'h3';
  title: string;
  lead?: string;
}) {
  return (
    <div className="max-w-3xl" data-reveal={Tag === 'h1' ? undefined : ''}>
      <Tag
        className={
          Tag === 'h1'
            ? 'text-4xl font-bold tracking-tight text-balance sm:text-5xl'
            : 'text-2xl font-bold tracking-tight text-balance sm:text-3xl'
        }
      >
        {title}
      </Tag>
      {lead ? (
        <p className="mt-4 text-lg leading-relaxed text-pretty text-blue-primary/75">
          {lead}
        </p>
      ) : null}
    </div>
  );
}

/**
 * En-tête des pages intérieures : titre, chapeau, et une photo à côté.
 *
 * Deux colonnes à partir de 1024 px, empilées en dessous : la photo passe
 * sous le texte, elle ne le repousse jamais hors de l’écran.
 */
export function PageHeader({
  title,
  lead,
  photo,
  before,
  children,
}: {
  title: string;
  lead?: string;
  photo?: Photo;
  /** Au-dessus du titre : un fil d’Ariane, par exemple. */
  before?: ReactNode;
  /** Sous le chapeau : un second paragraphe, des actions. */
  children?: ReactNode;
}) {
  return (
    <section className="overflow-hidden border-b border-blue-light-2 bg-blue-lightest py-12 sm:py-16">
      <Container>
        <div
          className={
            photo ? 'grid items-center gap-10 lg:grid-cols-2 lg:gap-14' : ''
          }
        >
          <div className="animate-rise">
            {before}
            <h1
              className={`text-4xl font-bold tracking-tight text-balance sm:text-5xl ${before ? 'mt-4' : ''}`}
            >
              {title}
            </h1>
            {lead ? (
              <p className="mt-4 max-w-3xl text-lg leading-relaxed text-pretty text-blue-primary/80">
                {lead}
              </p>
            ) : null}
            {children}
          </div>
          {photo ? (
            <div className="animate-rise [animation-delay:150ms]">
              <PhotoFrame photo={photo} priority ratio="wide" />
            </div>
          ) : null}
        </div>
      </Container>
    </section>
  );
}

/**
 * Une photo cadrée, qui zoome doucement au survol.
 *
 * `sizes` n’a pas d’effet tant que les images ne sont pas optimisées (export
 * statique), mais il reste juste le jour où elles le seront.
 */
export function PhotoFrame({
  photo,
  priority = false,
  ratio = 'landscape',
}: {
  photo: Photo;
  priority?: boolean;
  ratio?: 'landscape' | 'wide' | 'portrait';
}) {
  const aspect = {
    landscape: 'aspect-[4/3]',
    wide: 'aspect-[16/10]',
    portrait: 'aspect-[4/5]',
  }[ratio];

  return (
    <figure
      className={`group relative overflow-hidden rounded-card border border-blue-light-2 bg-blue-light-2 shadow-raised ${aspect}`}
    >
      <Image
        src={photo.src}
        alt={photo.alt}
        fill
        priority={priority}
        sizes="(min-width: 1024px) 50vw, 100vw"
        className="object-cover transition-transform duration-700 ease-settle group-hover:scale-105"
      />
    </figure>
  );
}

export function Card({
  children,
  as: Tag = 'div',
}: {
  children: ReactNode;
  as?: 'div' | 'article' | 'li';
}) {
  return (
    <Tag className="rounded-card border border-blue-light-2 bg-surface p-6 shadow-card transition-[box-shadow,translate,border-color] duration-300 hover:-translate-y-1 hover:border-blue-light hover:shadow-raised">
      {children}
    </Tag>
  );
}

/**
 * Carte qui mène quelque part.
 *
 * Le lien couvre la carte entière : viser un titre de trois mots au pouce
 * est un exercice inutile quand toute la surface peut être cliquable.
 */
export function LinkCard({
  href,
  title,
  description,
  meta,
}: {
  href: string;
  title: string;
  description: string;
  meta?: string;
}) {
  return (
    <li className="list-none">
      <Link
        href={href}
        className={`group flex h-full flex-col rounded-card border border-blue-light-2 bg-surface p-6 shadow-card transition-[box-shadow,translate,border-color] duration-300 hover:-translate-y-1 hover:border-blue-primary hover:shadow-raised ${FOCUS}`}
      >
        {meta ? (
          <span className="text-xs font-medium tracking-wide text-blue-primary/60 uppercase">
            {meta}
          </span>
        ) : null}
        <h3 className="mt-1 text-lg font-bold">{title}</h3>
        <p className="mt-2 flex-1 text-sm leading-relaxed text-blue-primary/75">
          {description}
        </p>
        <span
          aria-hidden="true"
          className="mt-4 text-sm font-medium text-blue-primary transition-transform duration-300 group-hover:translate-x-1"
        >
          Découvrir →
        </span>
      </Link>
    </li>
  );
}

/**
 * Bouton d’action.
 *
 * `primary` est bleu, `secondary` est un contour. Sur une photo voilée de
 * bleu, `inverse` est plein et `ghost` est un contour blanc. Le rouge du design system est un accent réservé aux alertes :
 * il n’a pas sa place sur un appel à l’action.
 *
 * `external` ouvre un nouvel onglet : WhatsApp ou l’application ne doivent
 * pas faire perdre la page qu’on lisait.
 */
export function ActionLink({
  href,
  children,
  variant = 'primary',
  external = false,
}: {
  href: string;
  children: ReactNode;
  variant?: 'primary' | 'secondary' | 'inverse' | 'ghost';
  external?: boolean;
}) {
  // `min-h-11` : la cible tactile de 44 px imposée par le design system.
  const base = `inline-flex min-h-11 items-center justify-center rounded-control px-6 text-sm font-medium transition-all duration-300 hover:-translate-y-0.5 ${FOCUS}`;

  const styles = {
    primary: 'bg-blue-primary text-surface hover:shadow-raised',
    secondary:
      'border border-blue-light-2 bg-surface text-blue-primary hover:border-blue-primary',
    inverse: 'bg-surface text-blue-primary hover:shadow-raised',
    ghost:
      'border border-surface/40 text-surface hover:border-surface focus-visible:outline-surface',
  }[variant];

  if (external) {
    return (
      <a
        className={`${base} ${styles}`}
        href={href}
        target="_blank"
        rel="noopener noreferrer"
      >
        {children}
      </a>
    );
  }

  return (
    <Link className={`${base} ${styles}`} href={href}>
      {children}
    </Link>
  );
}

/** Fil d’Ariane des pages de détail. */
export function Breadcrumb({
  items,
}: {
  items: readonly { href: string; label: string }[];
}) {
  return (
    <nav aria-label="Fil d’Ariane" className="text-sm text-blue-primary/70">
      <ol className="flex flex-wrap items-center gap-2">
        {items.map((item, index) => (
          <li key={item.href} className="flex items-center gap-2">
            {index > 0 ? (
              <span aria-hidden="true" className="text-blue-light">
                /
              </span>
            ) : null}
            <Link href={item.href} className="hover:text-blue-primary">
              {item.label}
            </Link>
          </li>
        ))}
      </ol>
    </nav>
  );
}

/**
 * Un fait juridique manquant.
 *
 * VISIBLE, ET NOMMÉ COMME TEL. Un champ vide passerait pour un oubli de
 * mise en page ; celui-ci dit qu’il attend une information que seul
 * l’éditeur peut fournir.
 */
export function Pending({ children }: { children: ReactNode }) {
  return <span className="text-red-accent italic">{children}</span>;
}
