import Link from 'next/link';
import type { ReactNode } from 'react';

/**
 * Primitives partagées du site public.
 *
 * AUCUNE VALEUR VISUELLE DANS LES PAGES. `docs/design-system.md` l'interdit
 * nommément. Les couleurs, rayons et ombres viennent des tokens déclarés
 * dans `globals.css` ; les pages choisissent un composant et un état, elles
 * ne restylent jamais.
 *
 * Ces composants sont l'équivalent Web de `shared/widgets/` côté Flutter :
 * même palette, même hiérarchie, même sobriété. Le site est un autre
 * support, pas une autre marque.
 */

/** Largeur de lecture commune à toutes les pages. */
export function Container({ children }: { children: ReactNode }) {
  return <div className="mx-auto w-full max-w-5xl px-6">{children}</div>;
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
          ? 'border-y border-blue-light-2 bg-blue-lightest py-16 sm:py-20'
          : 'py-16 sm:py-20'
      }
    >
      <Container>{children}</Container>
    </section>
  );
}

/**
 * Titre de section, avec son chapeau.
 *
 * `as` laisse la page choisir le niveau réel : une page n'a qu'un `h1`, et
 * la structure sémantique compte autant pour un lecteur d'écran que pour un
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
    <div className="max-w-3xl">
      <Tag
        className={
          Tag === 'h1'
            ? 'text-4xl font-bold tracking-tight sm:text-5xl'
            : 'text-2xl font-bold tracking-tight sm:text-3xl'
        }
      >
        {title}
      </Tag>
      {lead ? (
        <p className="mt-4 text-lg leading-relaxed text-blue-primary/75">
          {lead}
        </p>
      ) : null}
    </div>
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
    <Tag className="rounded-card border border-blue-light-2 bg-surface p-6 shadow-card">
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
        className="block h-full rounded-card border border-blue-light-2 bg-surface p-6 shadow-card transition-colors hover:border-blue-primary focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-blue-primary"
      >
        {meta ? (
          <span className="text-xs font-medium tracking-wide text-blue-primary/60 uppercase">
            {meta}
          </span>
        ) : null}
        <h3 className="mt-1 text-lg font-bold">{title}</h3>
        <p className="mt-2 text-sm leading-relaxed text-blue-primary/75">
          {description}
        </p>
      </Link>
    </li>
  );
}

/**
 * Bouton d'action.
 *
 * `primary` est bleu, `secondary` est un contour. Le rouge du design
 * system est un accent réservé aux alertes : il n'a pas sa place sur un
 * appel à l'action.
 */
export function ActionLink({
  href,
  children,
  variant = 'primary',
  external = false,
}: {
  href: string;
  children: ReactNode;
  variant?: 'primary' | 'secondary';
  external?: boolean;
}) {
  // `min-h-11` : la cible tactile de 44 px imposée par le design system.
  const base =
    'inline-flex min-h-11 items-center justify-center rounded-control px-6 text-sm font-medium transition-colors focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-blue-primary';

  const styles =
    variant === 'primary'
      ? 'bg-blue-primary text-surface hover:bg-blue-primary/90'
      : 'border border-blue-light-2 text-blue-primary hover:border-blue-primary';

  if (external) {
    return (
      <a className={`${base} ${styles}`} href={href}>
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

/**
 * Étiquette d'état.
 *
 * Sert à distinguer ce qui EXISTE de ce qui vient. `CLAUDE.md` interdit de
 * présenter comme disponible ce qui ne l'est pas ; cette pastille est le
 * moyen de le dire sans une phrase par ligne.
 */
export function StatusBadge({
  label,
  tone,
}: {
  label: string;
  tone: 'available' | 'building' | 'planned';
}) {
  const styles = {
    available: 'border-blue-light-2 bg-blue-lightest text-blue-primary',
    building: 'border-red-light-2 bg-red-lightest text-red-accent',
    planned: 'border-blue-light-2 bg-surface text-blue-primary/70',
  }[tone];

  return (
    <span
      className={`inline-flex items-center rounded-control border px-2.5 py-1 text-xs font-medium ${styles}`}
    >
      {label}
    </span>
  );
}

/** Fil d'Ariane des pages de détail. */
export function Breadcrumb({
  items,
}: {
  items: readonly { href: string; label: string }[];
}) {
  return (
    <nav aria-label="Fil d'Ariane" className="text-sm text-blue-primary/70">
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
 * mise en page ; celui-ci dit qu'il attend une information que seul
 * l'éditeur peut fournir.
 */
export function Pending({ children }: { children: ReactNode }) {
  return <span className="text-red-accent italic">{children}</span>;
}
