import type { FeatureGroup } from '../features';

/**
 * What Wousson does, in English.
 *
 * Same areas, same slugs and same order as `../features.ts`: the slugs are
 * URL segments, and `../index.ts` refuses to build if they diverge.
 */
export const FEATURE_GROUPS: readonly FeatureGroup[] = [
  {
    slug: 'cheptel',
    title: 'Flock management',
    intro:
      'The headcount comes from the recorded movements: arrivals, deaths, ' +
      'culls and transfers.',
  },

  {
    slug: 'production',
    title: 'Egg production',
    intro: 'One collection per farm per day, with no set time.',
  },

  {
    slug: 'aliment-stocks',
    title: 'Feed and stock',
    intro: 'Feed handed out, deliveries, and the remaining stock of each item.',
  },

  {
    slug: 'depenses-ventes',
    title: 'Sales, expenses and receivables',
    intro:
      'Sales and expenses, entered as they happen, with the receipts, and ' +
      'what is still to be collected, customer by customer.',
  },

  {
    slug: 'pieces',
    title: 'Invoices and documents',
    intro:
      'Invoice, receipt, goods received note and goods issued note, ' +
      'numbered automatically and printed from the screen where the entry ' +
      'already exists.',
  },

  {
    slug: 'indicateurs',
    title: 'Indicators and margins',
    intro:
      'The real production cost per tray and the net margin are less than ' +
      'three clicks away.',
  },
];
