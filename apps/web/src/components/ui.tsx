import Image, { type StaticImageData } from 'next/image';
import Link from 'next/link';
import type { ReactNode } from 'react';

import { Icon, type IconName } from '@/components/icon';

/**
 * Primitives partagées du site public.
 *
 * AUCUNE VALEUR VISUELLE DANS LES PAGES. `docs/design-system.md` l’interdit
 * nommément. Les pages choisissent une forme, elles ne restylent jamais.
 *
 * Cinq formes, une par usage :
 * - `LinkCard` mène quelque part, et seule une carte se clique ;
 * - `IconList` aligne des points parallèles, une icône en tête de chacun ;
 * - les étapes numérotées suivent un ordre (guide) ;
 * - `Faq` range des questions et leurs réponses ;
 * - le texte courant porte la prose.
 *
 * Deux fonds : blanc, et le bleu plein des moments forts. Aucun fond pâle.
 * Le texte secondaire est toujours `text-blue-primary/80` : en dessous, il
 * passe sous 4,5:1 sur blanc.
 */

const FOCUS =
  'focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-blue-primary';

/** Largeur de lecture commune à toutes les pages. 16 px de marge sur mobile. */
export function Container({ children }: { children: ReactNode }) {
  return (
    <div className="mx-auto w-full max-w-6xl px-4 sm:px-6">{children}</div>
  );
}

/** Une section de page. `divided` la sépare de la précédente par un filet. */
export function Section({
  children,
  divided = false,
}: {
  children: ReactNode;
  divided?: boolean;
}) {
  return (
    <section
      className={`py-16 sm:py-24 ${divided ? 'border-t border-blue-light-2' : ''}`}
    >
      <Container>{children}</Container>
    </section>
  );
}

const TITLE_SIZES = {
  h1: 'text-4xl sm:text-5xl',
  h2: 'text-3xl sm:text-4xl',
  h3: 'text-2xl',
} as const;

/**
 * Titre de section, avec son chapeau.
 *
 * `as` laisse la page choisir le niveau réel : une page n’a qu’un `h1`.
 */
export function SectionHeading({
  as: Tag = 'h2',
  title,
  lead,
  align = 'start',
}: {
  as?: 'h1' | 'h2' | 'h3';
  title: string;
  lead?: string;
  align?: 'start' | 'center';
}) {
  return (
    <div
      className={
        align === 'center' ? 'mx-auto max-w-2xl text-center' : 'max-w-3xl'
      }
    >
      <Tag
        className={`${TITLE_SIZES[Tag]} font-bold tracking-tight text-balance`}
      >
        {title}
      </Tag>
      {lead ? (
        <p className="mt-4 text-lg leading-relaxed text-pretty text-blue-primary/80">
          {lead}
        </p>
      ) : null}
    </div>
  );
}

/** L’en-tête de toutes les pages, sauf l’accueil. */
export function PageHeader({
  title,
  lead,
  before,
  label,
  children,
}: {
  title: string;
  lead?: string;
  /** Au-dessus du titre : un fil d’Ariane. */
  before?: ReactNode;
  /** Juste au-dessus du titre : ce dont la page fait partie. */
  label?: string;
  /** Sous le chapeau : une date, un avertissement. */
  children?: ReactNode;
}) {
  return (
    <section className="border-b border-blue-light-2 py-12 sm:py-16">
      <Container>
        <div className="animate-rise">
          {before}
          {label ? (
            <p
              className={`text-sm font-semibold text-blue-primary/80 ${before ? 'mt-6' : ''}`}
            >
              {label}
            </p>
          ) : null}
          <h1
            className={`${TITLE_SIZES.h1} font-bold tracking-tight text-balance ${label ? 'mt-2' : before ? 'mt-6' : ''}`}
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
      </Container>
    </section>
  );
}

/**
 * Un bloc encadré qui ne se clique pas. Il ne réagit pas au survol : un bloc
 * qui se soulève promet un clic qu’il ne tient pas.
 *
 * Réservé à l’offre des tarifs : tout le reste est une liste à filet.
 */
export function Card({
  children,
  as: Tag = 'div',
}: {
  children: ReactNode;
  as?: 'div' | 'article' | 'li';
}) {
  return (
    <Tag className="rounded-card border border-blue-light-2 bg-surface p-6 shadow-card sm:p-8">
      {children}
    </Tag>
  );
}

/** Carte qui mène quelque part. Le lien couvre la carte entière. */
export function LinkCard({
  href,
  title,
  description,
  meta,
  icon,
}: {
  href: string;
  title: string;
  description?: string;
  meta?: string;
  /** Au-dessus du titre : une pastille d’icône, par exemple. */
  icon?: ReactNode;
}) {
  return (
    <li className="list-none">
      <Link
        href={href}
        className={`group flex h-full flex-col rounded-card border border-blue-light-2 bg-surface p-6 shadow-card transition-[box-shadow,translate,border-color] duration-250 ease-out hover:-translate-y-1 hover:border-blue-primary hover:shadow-raised ${FOCUS}`}
      >
        {icon ? <span className="mb-4">{icon}</span> : null}
        {meta ? (
          <span className="text-sm font-semibold text-blue-primary/80">
            {meta}
          </span>
        ) : null}
        <h3 className={`text-lg font-bold ${meta ? 'mt-1' : ''}`}>{title}</h3>
        {description ? (
          <p className="mt-2 flex-1 text-sm leading-relaxed text-blue-primary/80">
            {description}
          </p>
        ) : null}
      </Link>
    </li>
  );
}

const ICON_COLUMNS = {
  1: '',
  2: 'md:grid-cols-2',
  3: 'md:grid-cols-3',
} as const;

/** Des points parallèles, chacun précédé de son icône. Seuls `action` et `href` se cliquent. */
export function IconList({
  items,
  columns = 1,
  headingLevel: Heading = 'h2',
}: {
  items: readonly {
    icon: IconName;
    title: string;
    body: string;
    action?: ReactNode;
    /** Le point entier mène là : son titre devient le lien. */
    href?: string;
  }[];
  columns?: keyof typeof ICON_COLUMNS;
  headingLevel?: 'h2' | 'h3';
}) {
  return (
    <ul className={`grid gap-x-12 gap-y-10 ${ICON_COLUMNS[columns]}`}>
      {items.map((item) => (
        <li key={item.title} className="group relative flex gap-5">
          <Icon
            name={item.icon}
            className="mt-0.5 size-8 shrink-0 text-blue-primary"
          />
          <div>
            <Heading className="text-lg font-bold text-balance">
              {item.href ? (
                <Link
                  href={item.href}
                  className={`underline decoration-transparent decoration-2 underline-offset-4 transition-colors group-hover:decoration-current after:absolute after:inset-0 ${FOCUS}`}
                >
                  {item.title}
                </Link>
              ) : (
                item.title
              )}
            </Heading>
            <p className="mt-2 leading-relaxed text-pretty text-blue-primary/80">
              {item.body}
            </p>
            {item.action ? <div className="mt-5">{item.action}</div> : null}
          </div>
        </li>
      ))}
    </ul>
  );
}

/** Une capture de l’application, dans un cadre fin. */
export function Screenshot({
  src,
  alt,
}: {
  src: StaticImageData;
  alt: string;
}) {
  return (
    <figure className="mb-12 max-w-3xl rounded-card border border-blue-light-2 bg-surface p-1.5 shadow-card sm:p-2">
      <Image
        src={src}
        alt={alt}
        sizes="(min-width: 768px) 752px, 100vw"
        className="h-auto w-full rounded-control"
      />
    </figure>
  );
}

/** Des questions et leurs réponses. Des `<details>` : rien à charger. */
export function Faq({
  items,
}: {
  items: readonly {
    id?: string;
    question: string;
    answer: readonly string[];
  }[];
}) {
  return (
    <ul className="max-w-3xl border-t border-blue-light-2">
      {items.map((item) => (
        <li
          key={item.question}
          id={item.id}
          className="scroll-mt-24 border-b border-blue-light-2"
        >
          <details className="faq group">
            <summary
              className={`flex min-h-16 cursor-pointer items-center justify-between gap-6 py-4 text-lg font-bold ${FOCUS}`}
            >
              {item.question}
              <svg
                aria-hidden="true"
                viewBox="0 0 20 20"
                className="size-5 shrink-0 fill-none stroke-current stroke-2 transition-transform duration-200 group-open:rotate-45"
                strokeLinecap="round"
              >
                <path d="M10 4v12M4 10h12" />
              </svg>
            </summary>
            <div className="space-y-3 pb-6 leading-relaxed text-pretty text-blue-primary/80">
              {item.answer.map((paragraph) => (
                <p key={paragraph}>{paragraph}</p>
              ))}
            </div>
          </details>
        </li>
      ))}
    </ul>
  );
}

/**
 * La suite d’une lecture : parcours suivant, autres documents. Des liens, pas
 * des boutons : un bouton se réserve à une action.
 */
export function PagerNav({
  label,
  links,
}: {
  label: string;
  links: readonly { href: string; title: string; hint?: string }[];
}) {
  if (links.length === 0) {
    return null;
  }
  return (
    <nav aria-label={label} className="mt-16 border-t border-blue-light-2 pt-8">
      {/* Quatre liens sur trois colonnes en laisseraient un seul en dernière ligne. */}
      <ul
        className={`grid gap-6 ${links.length % 3 === 1 && links.length > 1 ? 'md:grid-cols-2' : 'md:grid-cols-3'}`}
      >
        {links.map((link) => (
          <li key={link.href}>
            <Link
              href={link.href}
              className={`group inline-flex min-h-11 flex-col justify-center ${FOCUS}`}
            >
              {link.hint ? (
                <span className="text-sm text-blue-primary/80">
                  {link.hint}
                </span>
              ) : null}
              <span className="font-bold underline decoration-2 underline-offset-8 transition-[text-underline-offset] duration-200 group-hover:underline-offset-4">
                {link.title}
              </span>
            </Link>
          </li>
        ))}
      </ul>
    </nav>
  );
}

/**
 * Bouton d’action.
 *
 * `primary` est bleu, `secondary` est un contour. Sur fond bleu, `inverse`
 * est plein et `ghost` est un contour blanc. Le rouge est réservé aux
 * alertes.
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
  const base = `inline-flex min-h-11 items-center justify-center rounded-control px-6 text-sm font-medium transition-[scale,box-shadow,border-color] duration-200 ease-out hover:scale-[1.03] active:scale-[0.98] ${FOCUS}`;

  const styles = {
    primary: 'bg-blue-primary text-surface hover:shadow-raised',
    secondary:
      'border border-blue-light-2 bg-surface text-blue-primary hover:border-blue-primary hover:shadow-raised',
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
  label,
  items,
}: {
  /** Le nom du fil, pour un lecteur d’écran, dans la langue de la page. */
  label: string;
  items: readonly { href: string; label: string }[];
}) {
  return (
    <nav aria-label={label} className="text-sm text-blue-primary/80">
      <ol className="flex flex-wrap items-center gap-2">
        {items.map((item, index) => (
          <li key={item.href} className="flex items-center gap-2">
            {index > 0 ? (
              <span aria-hidden="true" className="text-blue-light">
                /
              </span>
            ) : null}
            <Link
              href={item.href}
              className="link-trace hover:text-blue-primary"
            >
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
