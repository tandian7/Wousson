import {
  type FooterColumn,
  type NavLink,
  SIGNUP_URL,
  navColumns,
  whatsappUrl,
} from '../site';

/**
 * Navigation and footer, in English.
 *
 * The paths are the French ones: the pages localise them. `/en` plus the
 * path of a French page is always its translation (ADR-022).
 */

export const SITE_DESCRIPTION = 'Management software for laying hen farms.';

export const MAIN_NAV: readonly NavLink[] = [
  {
    href: '/decouvrir',
    label: 'Discover Wousson',
    children: [
      {
        href: '/fonctionnalites',
        label: 'Features',
      },
      {
        href: '/tarifs',
        label: 'Pricing',
      },
      {
        href: '/a-propos',
        label: 'About',
      },
      {
        href: '/contact',
        label: 'Contact',
      },
    ],
  },
  {
    href: '/ressources',
    label: 'Resources',
    children: [
      {
        href: '/guide',
        label: 'User guide',
      },
      {
        href: '/centre-aide',
        label: 'Help centre',
      },
    ],
  },
  { href: '/blog', label: 'Blog' },
];

export const TRIAL_URL = SIGNUP_URL;

export const WHATSAPP_URL = whatsappUrl(
  'Hello, I have a question about Wousson.',
);

export const FOOTER_COLUMNS: readonly FooterColumn[] = [
  ...navColumns(MAIN_NAV),
  {
    title: 'Legal',
    links: [
      { href: '/informations-legales/mentions-legales', label: 'Legal notice' },
      { href: '/informations-legales/confidentialite', label: 'Privacy' },
      {
        href: '/informations-legales/conditions-generales',
        label: 'Terms of use',
      },
      { href: '/informations-legales/remboursement', label: 'Refunds' },
      { href: '/informations-legales/cookies', label: 'Cookies' },
      {
        href: '/informations-legales/suppression-de-compte',
        label: 'Account deletion',
      },
    ],
  },
];
