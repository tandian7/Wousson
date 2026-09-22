import { type FooterColumn, type NavLink, trialUrl } from '../site';

/**
 * Navigation and footer, in English.
 *
 * The paths are the French ones: the pages localise them. `/en` plus the
 * path of a French page is always its translation (ADR-022).
 */

export const SITE_DESCRIPTION =
  'Management software for laying hen farms in Guinea and West Africa.';

export const MAIN_NAV: readonly NavLink[] = [
  { href: '/fonctionnalites', label: 'Features' },
  { href: '/ressources', label: 'Resources' },
  { href: '/a-propos', label: 'About' },
];

export const TRIAL_URL = trialUrl(
  'Hello, I would like to try Wousson for my farm.',
);

export const FOOTER_COLUMNS: readonly FooterColumn[] = [
  {
    title: 'Product',
    links: [{ href: '/fonctionnalites', label: 'Features' }],
  },
  {
    title: 'Resources',
    links: [
      { href: '/guide', label: 'User guide' },
      { href: '/centre-aide', label: 'Help centre' },
    ],
  },
  {
    title: 'Company',
    links: [
      { href: '/a-propos', label: 'About' },
      { href: '/a-propos#contact', label: 'Contact' },
    ],
  },
  {
    title: 'Legal',
    links: [
      { href: '/informations-legales/mentions-legales', label: 'Legal notice' },
      { href: '/informations-legales/confidentialite', label: 'Privacy' },
      {
        href: '/informations-legales/conditions-generales',
        label: 'Terms of use',
      },
      { href: '/informations-legales/cookies', label: 'Cookies' },
    ],
  },
];
