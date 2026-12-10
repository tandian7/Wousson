/**
 * Constantes du site public.
 *
 * UNE SEULE SOURCE POUR LES CHEMINS. La navigation haute, le pied de page,
 * le plan du site et les liens depuis l’application Flutter lisent tous
 * cette liste. Un chemin renommé n’a qu’un seul endroit à corriger.
 */

import { PUBLISHER } from './legal';

export const SITE_NAME = 'Wousson';

export const SITE_DESCRIPTION =
  'Logiciel de gestion de fermes avicoles pondeuses.';

/**
 * Où vit le site public.
 *
 * Sert de base aux URL canoniques, au plan du site et aux balises de
 * partage. En développement, l’adresse locale suffit : elle n’est jamais
 * publiée.
 */
export const SITE_URL =
  process.env.NEXT_PUBLIC_SITE_URL ?? 'http://localhost:3000';

/**
 * Où vit l’application métier.
 *
 * Le site public ne la contient pas : il y renvoie. La séparation est celle
 * de `CLAUDE.md` : marketing et documentation ici, métier dans Flutter.
 */
export const APP_URL =
  process.env.NEXT_PUBLIC_APP_URL ?? 'https://app.wousson.com';

export type NavLink = {
  readonly href: string;
  readonly label: string;
  /**
   * L’entrée ouvre une liste au lieu d’une page. `href` ne sert alors que
   * de clé : sur ordinateur comme sur téléphone, on va directement à la
   * page voulue.
   */
  readonly children?: readonly NavLink[];
};

/**
 * Navigation haute.
 *
 * TROIS ENTRÉES : découvrir le produit, ce qu’il coûte et qui le fait ;
 * apprendre à s’en servir ; lire le blog.
 * L’accueil est atteint par le nom de la marque, comme partout ailleurs.
 *
 * « Découvrir Wousson » et « Ressources » ouvrent chacune une liste : le
 * visiteur va directement à la page qu’il cherche.
 */
export const MAIN_NAV: readonly NavLink[] = [
  {
    href: '/decouvrir',
    label: 'Découvrir Wousson',
    children: [
      {
        href: '/fonctionnalites',
        label: 'Fonctionnalités',
      },
      {
        href: '/tarifs',
        label: 'Tarifs',
      },
      {
        href: '/a-propos',
        label: 'À propos',
      },
      {
        href: '/contact',
        label: 'Contact',
      },
    ],
  },
  {
    href: '/ressources',
    label: 'Ressources',
    children: [
      {
        href: '/guide',
        label: 'Guide d’utilisation',
      },
      {
        href: '/centre-aide',
        label: 'Centre d’aide',
      },
    ],
  },
  { href: '/blog', label: 'Blog' },
];

/**
 * Où mène « Essayer Wousson » : l’inscription en libre-service (ADR-023).
 *
 * Le visiteur crée son compte et sa ferme dans l’application, sans passer
 * par l’éditeur. Le paiement passe par Paddle (ADR-054) ; WhatsApp et le
 * courriel restent les canaux des questions.
 */
export const SIGNUP_URL = `${APP_URL}/sign-up`;

export const TRIAL_URL = SIGNUP_URL;

// TODO(PRODUCTION): remplacer par l’adresse de la démo, une fois en place.
// D’ici là, le bouton mène à l’application.
export const DEMO_URL = APP_URL;

/** Une conversation WhatsApp avec l’éditeur, ouverte sur [message]. */
export function whatsappUrl(message: string): string {
  return (
    `https://wa.me/${PUBLISHER.whatsapp.replace('+', '')}?text=` +
    encodeURIComponent(message)
  );
}

export const WHATSAPP_URL = whatsappUrl(
  'Bonjour, j’ai une question sur Wousson.',
);

/**
 * Le prix de l’abonnement, tel que la page Tarifs l’affiche.
 *
 * DOIT ÉGALER `plan_prices` EN BASE (plan `standard`, devise EUR) : c’est
 * le montant que le serveur réclame. Le site ne publie que l’euro.
 */
export const PRICE = {
  /** HT, tenus égaux à `plan_prices` et au catalogue Paddle (ADR-054). */
  eur: '22 €',
  yearEur: '220 €',
  trialDays: 14,
} as const;

/**
 * Pied de page : le menu du haut à plat, puis le légal.
 *
 * Chaque menu déroulant devient une colonne ; une entrée simple, comme le
 * blog, rejoint la colonne qui la précède. Le menu reste la seule source.
 */
export type FooterColumn = {
  readonly title: string;
  readonly links: readonly NavLink[];
};

export function navColumns(nav: readonly NavLink[]): FooterColumn[] {
  const columns: { title: string; links: NavLink[] }[] = [];
  for (const entry of nav) {
    if (entry.children) {
      columns.push({ title: entry.label, links: [...entry.children] });
    } else {
      columns.at(-1)?.links.push(entry);
    }
  }
  return columns;
}

export const FOOTER_COLUMNS: readonly FooterColumn[] = [
  ...navColumns(MAIN_NAV),
  {
    title: 'Légal',
    links: [
      {
        href: '/informations-legales/mentions-legales',
        label: 'Mentions légales',
      },
      {
        href: '/informations-legales/confidentialite',
        label: 'Confidentialité',
      },
      {
        href: '/informations-legales/conditions-generales',
        label: 'Conditions générales',
      },
      {
        href: '/informations-legales/remboursement',
        label: 'Remboursement',
      },
      { href: '/informations-legales/cookies', label: 'Cookies' },
      {
        href: '/informations-legales/suppression-de-compte',
        label: 'Suppression du compte',
      },
    ],
  },
];

/**
 * Les pages que l’application Flutter ouvre au lieu de les recopier.
 *
 * L’application ne porte plus aucun de ces textes : ses entrées de menu
 * ouvrent directement le navigateur. Une seule source, donc un texte
 * corrigé ici est corrigé partout le jour même.
 *
 * `apps/app/lib/core/links/public_site.dart` déclare les mêmes clés et les
 * mêmes chemins, et `public_site_parity_test.dart` échoue si les deux
 * divergent.
 */
export const APP_DOC_LINKS = {
  guide: '/guide',
  help: '/centre-aide',
  about: '/a-propos',
  contact: '/contact',
  legal: '/informations-legales/mentions-legales',
  privacy: '/informations-legales/confidentialite',
  terms: '/informations-legales/conditions-generales',
} as const;
