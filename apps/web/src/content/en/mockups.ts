import type { MockScreen } from '../mockups';

/**
 * The sample screens, in English. Same figures as `../mockups.ts`, written
 * the English way: 9,460 and 0.4%.
 */

const FARM = 'Kindia farm';

export const DOMAIN_SCREENS: Readonly<Record<string, MockScreen>> = {
  cheptel: {
    title: 'Flock',
    subtitle: FARM,
    summary:
      'Sample flock screen: 9,460 laying hens and 1,200 chicks, with the ' +
      'month’s mortality and the latest movements.',
    stats: [
      { label: 'Laying hens', value: '9,460', hint: '42 weeks' },
      { label: 'Chicks', value: '1,200', hint: '6 weeks' },
    ],
    rowsTitle: 'Movements',
    rows: [
      { label: 'Mortality this month', detail: 'Laying hens', value: '0.4%' },
      { label: 'Arrival', detail: '12 August', value: '+ 1,200' },
      { label: 'Culling', detail: '3 September', value: '− 150' },
    ],
  },
  production: {
    title: 'Collection',
    subtitle: `${FARM}, today`,
    summary:
      'Sample collection: 271 trays and 6 eggs, a laying rate of 86%, with ' +
      'broken and dirty eggs counted separately.',
    stats: [
      { label: 'Trays', value: '271', hint: '+ 6 eggs' },
      { label: 'Laying rate', value: '86%', hint: '9,460 laying hens' },
    ],
    chart: {
      label: 'Laying rate, 7 days',
      values: [84, 85, 83, 86, 87, 85, 86],
    },
    rows: [
      { label: 'Broken eggs', value: '14' },
      { label: 'Dirty eggs', value: '22' },
    ],
  },
  'aliment-stocks': {
    title: 'Stock',
    subtitle: FARM,
    summary:
      'Sample stock screen: layer feed lasts eleven days, starter feed ' +
      'drops below its threshold.',
    stats: [
      { label: 'Consumption', value: '1,135 kg', hint: 'per day' },
      { label: 'Days left', value: '11 days', hint: 'layer feed' },
    ],
    rowsTitle: 'Current stock',
    rows: [
      { label: 'Layer feed', detail: '12,500 kg', value: '11 days' },
      {
        label: 'Starter feed',
        detail: '180 kg',
        value: 'Below threshold',
        alert: true,
      },
      { label: 'Shells', detail: '350 kg', value: '30 days' },
    ],
  },
  'depenses-ventes': {
    title: 'Finances',
    subtitle: `${FARM}, September`,
    summary:
      'Sample monthly finances screen: 280 million Guinean francs in sales ' +
      'for 212 million in expenses.',
    stats: [
      { label: 'Sales', value: '280 M', hint: 'GNF' },
      { label: 'Expenses', value: '212 M', hint: 'GNF' },
    ],
    rowsTitle: 'Latest entries',
    rows: [
      { label: 'Madina market', detail: '40 trays', value: '1,400,000' },
      { label: 'Layer feed', detail: '25 bags', value: '− 1,250,000' },
      { label: 'Veterinarian', detail: 'Vaccines', value: '− 480,000' },
    ],
  },
  creances: {
    title: 'Receivables',
    subtitle: FARM,
    summary:
      'Sample receivables list: 3,500,000 GNF still owed by three ' +
      'customers, the oldest for 45 days.',
    stats: [
      { label: 'Total owed', value: '3.5 M', hint: 'GNF' },
      { label: 'Customers', value: '3', hint: 'to follow up' },
    ],
    rowsTitle: 'From oldest to newest',
    rows: [
      {
        label: 'Mamadou B.',
        detail: 'Outstanding',
        value: '45 days',
        alert: true,
      },
      { label: 'Aïssatou D.', detail: 'Outstanding', value: '21 days' },
      { label: 'Kaloum shop', detail: 'Outstanding', value: '6 days' },
    ],
  },
  pieces: {
    title: 'Invoice no. 2026-0142',
    subtitle: 'Madina market',
    summary:
      'Sample invoice: 40 trays for 1,400,000 GNF, half of it already paid.',
    stats: [
      { label: 'Total', value: '1.4 M', hint: 'GNF' },
      { label: 'Amount due', value: '700,000', hint: 'GNF' },
    ],
    rows: [
      {
        label: 'Trays of 30 eggs',
        detail: '40 × 35,000',
        value: '1,400,000',
      },
      { label: 'Already paid', value: '700,000' },
      { label: 'Print as PDF', value: 'PDF' },
    ],
  },
  indicateurs: {
    title: 'Margins',
    subtitle: `${FARM}, September`,
    summary:
      'Sample margins screen: a net margin of 68 million Guinean francs and ' +
      'a production cost of 25,200 GNF per tray.',
    stats: [
      { label: 'Net margin', value: '68 M', hint: 'GNF' },
      { label: 'Cost per tray', value: '25,200', hint: 'GNF' },
    ],
    chart: { label: 'Margin, 6 months', values: [48, 52, 57, 55, 63, 68] },
    rows: [
      { label: 'Laying hen expenses', value: '188 M' },
      { label: 'Shared expenses', value: '17 M' },
      { label: 'Raising the chicks', detail: 'separate', value: '7 M' },
    ],
  },
};
