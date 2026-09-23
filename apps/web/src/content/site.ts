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
};

/**
 * Navigation haute.
 *
 * TROIS ENTRÉES, DANS L’ORDRE D’UNE DÉCISION : ce que le produit fait,
 * comment s’en servir, et qui l’édite. L’accueil est atteint par le nom de
 * la marque, comme partout ailleurs.
 *
 * Le centre d’aide et le guide ne sont pas des rubriques de même rang :
 * ce sont deux façons de se documenter. Elles se rejoignent sous
 * « Ressources », qui les présente et les distingue.
 */
export const MAIN_NAV: readonly NavLink[] = [
  { href: '/fonctionnalites', label: 'Fonctionnalités' },
  { href: '/tarifs', label: 'Tarifs' },
  { href: '/ressources', label: 'Ressources' },
  { href: '/a-propos', label: 'À propos' },
];

/**
 * Où mène « Essayer Wousson » : l’inscription en libre-service (ADR-023).
 *
 * Le visiteur crée son compte et sa ferme dans l’application, sans passer
 * par l’éditeur. WhatsApp reste le canal des questions et du règlement.
 */
export const SIGNUP_URL = `${APP_URL}/sign-up`;

export const TRIAL_URL = SIGNUP_URL;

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
 * DOIT ÉGALER `plan_prices` EN BASE (plan `standard`) : c’est le montant
 * que le serveur réclame. Deux prix publiés, pas une conversion.
 */
export const PRICE = {
  gnf: '150 000 GNF',
  eur: '17 €',
  trialDays: 14,
} as const;

/**
 * Pied de page, en trois colonnes.
 *
 * IL PORTE CE QUE LA BARRE NE PORTE PAS : les ressources nommément, le
 * contact, et les rubriques légales. Ce sont des liens qu’on cherche quand
 * on en a besoin, pas qu’on parcourt.
 *
 * Les entrées légales mènent chacune à sa page. Empilés sur une seule, les
 * quatre documents obligeaient à traverser des conditions générales
 * entières pour atteindre les cookies.
 */
export type FooterColumn = {
  readonly title: string;
  readonly links: readonly NavLink[];
};

export const FOOTER_COLUMNS: readonly FooterColumn[] = [
  {
    title: 'Ressources',
    links: [
      { href: '/guide', label: 'Guide d’utilisation' },
      { href: '/centre-aide', label: 'Centre d’aide' },
    ],
  },
  {
    title: 'Entreprise',
    links: [
      { href: '/a-propos', label: 'À propos' },
      { href: '/a-propos#contact', label: 'Contact' },
    ],
  },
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
      { href: '/informations-legales/cookies', label: 'Cookies' },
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
  resources: '/ressources',
  about: '/a-propos',
  contact: '/a-propos#contact',
  legal: '/informations-legales/mentions-legales',
  privacy: '/informations-legales/confidentialite',
  terms: '/informations-legales/conditions-generales',
} as const;
