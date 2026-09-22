import type { GuideJourney } from '../guide';

/**
 * The user guide, in English. Same walkthroughs, slugs and audiences as
 * `../guide.ts`.
 *
 * Screen and tab names are the ones the app uses in English. When the app
 * is translated, these are the words its catalogue must use.
 */
export const GUIDE_JOURNEYS: readonly GuideJourney[] = [
  {
    slug: 'bien-demarrer',
    title: 'Getting started with Wousson',
    summary: 'From signing in for the first time to your first entry.',
    audience: 'all',
    steps: [
      {
        title: 'Open your account',
        body: [
          'You receive an invitation from your organisation’s supervisor. ' +
            'It attaches you to a farm, and that attachment decides what ' +
            'you see.',
          'The link works only once and expires after seven days.',
        ],
      },
      {
        title: 'Know your role',
        body: [
          'A farm has two roles, and each sees a different product. It is ' +
            'not a hierarchy: it is a division of tasks.',
          'The farm manager runs the farm: counts the eggs, records deaths, ' +
            'keeps the stock and the books. The supervisor decides and ' +
            'reads the results.',
        ],
      },
      {
        title: 'Set up the flock',
        body: [
          'The supervisor records the initial placement from the Flock tab. ' +
            'It is the farm’s first event, and everything is counted from ' +
            'it.',
          'Without it, no collection can be interpreted: a laying rate ' +
            'means knowing how many hens there are.',
        ],
      },
    ],
  },
  {
    slug: 'tableau-de-bord',
    title: 'Understanding your dashboard',
    summary: 'What each tab answers, and why in that order.',
    audience: 'all',
    steps: [
      {
        title: 'Farm manager',
        body: [
          'Collection, Stock, Sales, Expenses, Account.',
          'The Collection tab opens on what you counted over the last few ' +
            'days: that context tells you whether today is normal.',
          'Deaths, Feed and History are on the Account page, under “More ' +
            'features”.',
        ],
      },
      {
        title: 'Supervisor',
        body: [
          'Flock, Finances, Production, Account.',
          'The order is deliberate: a shrinking flock invalidates ' +
            'everything that follows, and a cash shortfall stops the farm ' +
            'before the laying rate has time to matter.',
        ],
      },
    ],
  },
  {
    slug: 'gerer-le-cheptel',
    title: 'Managing the flock',
    summary: 'Arrivals, transfers, and reading the headcount.',
    audience: 'lead',
    steps: [
      {
        title: 'Record an event, not a headcount',
        body: [
          'You write “600 hens arrived on 12 March”, never “there are now ' +
            '9,400 hens”.',
          'That is what lets you answer “why”, not just “how many”.',
        ],
      },
      {
        title: 'Arrivals and transfers',
        body: [
          'The Flock tab has Arrivals for what comes in, and Movements for ' +
            'transfers between farms.',
          'The direction of the movement is chosen before entry: a transfer ' +
            'recorded the wrong way round skews two farms at once.',
        ],
      },
    ],
  },
  {
    slug: 'enregistrer-les-mortalites',
    title: 'Recording deaths',
    summary: 'The daily task, and why the cause matters.',
    audience: 'manager',
    steps: [
      {
        title: 'Record',
        body: [
          'Deaths screen, from “More features” on the Account page. Button ' +
            'at the bottom right. The headcount present is shown before ' +
            'entry.',
          'The suspected cause is optional: a dead hen is observed, knowing ' +
            'why sometimes comes later.',
        ],
      },
      {
        title: 'Read your history',
        body: [
          'The screen lists your recent records. Three hens on a Tuesday ' +
            'does not mean the same after a week at zero as after a week at ' +
            'thirty.',
        ],
      },
    ],
  },
  {
    slug: 'enregistrer-les-collectes',
    title: 'Recording collections',
    summary: 'One per day, in trays, and catch-up possible.',
    audience: 'manager',
    steps: [
      {
        title: 'Count',
        body: [
          'Trays of 30 first, then loose eggs: that is how eggs are really ' +
            'counted in a hen house.',
          'The laying rate shows while you enter. It tells you straight ' +
            'away whether the day is normal.',
        ],
      },
      {
        title: 'Broken and dirty',
        body: ['They are counted separately, apart from what goes on sale.'],
      },
      {
        title: 'Catch up on a day',
        body: [
          'The date picker goes back without limit. A forgotten day does ' +
            'not stay a permanent gap, and a farm that is starting out can ' +
            'enter its notebooks from previous years.',
          'Only a future date and a date in an already closed month are ' +
            'refused, for every dated entry: collection, flock, stock, ' +
            'expense, sale.',
        ],
      },
    ],
  },
  {
    slug: 'suivre-la-production',
    title: 'Following production',
    summary: 'Eggs, trays, laying rate, by period.',
    audience: 'lead',
    steps: [
      {
        title: 'Choose the time frame',
        body: [
          'Day, month or year. The choice applies to Production as well as ' +
            'Finances: you compare a period, not a screen.',
        ],
      },
      {
        title: 'Read an empty period',
        body: [
          'A period with no data counts as zero and stays in the table. ' +
            'That zero is only true if nobody collected: leaving it by ' +
            'mistake skews the whole week’s laying rate.',
        ],
      },
    ],
  },
  {
    slug: 'gerer-l-aliment',
    title: 'Managing feed',
    summary: 'Daily hand-outs, deliveries, days left.',
    audience: 'all',
    steps: [
      {
        title: 'Hand out feed',
        body: [
          'Feed screen, on the farm manager’s side. The stock of the chosen ' +
            'type shows before you enter the quantity: you decide knowing ' +
            'what is left.',
          'This screen is only for handing out. A delivery is recorded from ' +
            'the Stock tab.',
        ],
      },
      {
        title: 'Read the days left',
        body: [
          '“340 kg” tells you nothing; “eleven days” tells you when to order.',
        ],
      },
    ],
  },
  {
    slug: 'gerer-les-ventes',
    title: 'Managing sales',
    summary: 'Quantity, unit, amounts, customer, payment.',
    audience: 'manager',
    steps: [
      {
        title: 'Enter a sale',
        body: [
          'The product, then the quantity and its unit. The customer is ' +
            'entered at the time of sale: there is no directory to keep.',
        ],
      },
      {
        title: 'The amounts',
        body: [
          'Two of the three amounts are enough: quantity, unit price, total. ' +
            'The third is worked out.',
          'At the market you say “twelve trays for 240,000”; you do not ' +
            'work out the unit price.',
        ],
      },
      {
        title: 'The payment',
        body: [
          'Part payment is accepted: it is the most common case.',
          'What is still owed becomes a receivable, and shows up in the ' +
            'list of payments to chase.',
        ],
      },
    ],
  },
  {
    slug: 'gerer-les-depenses',
    title: 'Managing expenses',
    summary: 'Draft, confirmation, receipts.',
    audience: 'manager',
    steps: [
      {
        title: 'Draft, then confirm',
        body: [
          'A draft can be picked up freely. A confirmed expense is locked: ' +
            'otherwise, a margin already read could change afterwards.',
        ],
      },
      {
        title: 'Receipts',
        body: [
          'An attachment can be added to an expense. It stays private and ' +
            'restricted to your organisation.',
        ],
      },
    ],
  },
  {
    slug: 'emettre-une-piece',
    title: 'Issuing an invoice or a receipt',
    summary: 'Four documents, numbered automatically, printed as PDF.',
    audience: 'manager',
    steps: [
      {
        title: 'From the entry, never from a form',
        body: [
          'The button is on the sale, on the payment and on the stock ' +
            'movement. Nothing is entered twice: the document uses the ' +
            'amounts already recorded.',
          'A sale must be confirmed to produce its invoice. A draft has no ' +
            'number, so it has no document.',
        ],
      },
      {
        title: 'The number',
        body: [
          'It is assigned automatically on confirmation, once only, and ' +
            'never changes.',
          'The sequence belongs to your organisation and to the kind of ' +
            'document. It restarts on 1 January.',
        ],
      },
      {
        title: 'If the button refuses to print',
        body: [
          'It names what is missing from the header: registered name, tax ' +
            'number, trade register number or address. These details are ' +
            'entered by Wousson, not in the app: ask us for them.',
          'A document with no identifiable issuer would look official ' +
            'without being so, which is worse than no document at all.',
        ],
      },
    ],
  },
  {
    slug: 'consulter-les-indicateurs',
    title: 'Reading the indicators',
    summary: 'Read the figures and open their detail.',
    audience: 'lead',
    steps: [
      {
        title: 'Nothing is stored',
        body: [
          'Every figure is recalculated from the events. No counter can ' +
            'drift silently.',
        ],
      },
      {
        title: 'Open the detail',
        body: [
          'In the Finances tab, tapping an indicator opens what it is made ' +
            'of: the sales behind the sales total, the calculation behind ' +
            'the margin.',
        ],
      },
    ],
  },
  {
    slug: 'comprendre-les-finances',
    title: 'Understanding the finances',
    summary: 'Margin, cost per tray, receivables.',
    audience: 'lead',
    steps: [
      {
        title: 'The margin',
        body: [
          'What the chosen period earned. The detail shows behind the ' +
            'figure, in the app.',
        ],
      },
      {
        title: 'The cost per tray',
        body: [
          'It is the figure that tells you whether the farm makes money. It ' +
            'is one click away from the Finances tab.',
        ],
      },
    ],
  },
  {
    slug: 'gerer-les-utilisateurs',
    title: 'Managing users and permissions',
    summary: 'Invite, attach to a farm, change a role, deactivate.',
    audience: 'lead',
    steps: [
      {
        title: 'Invite',
        body: [
          'Account, then Users. Choose the role, then the farm to attach ' +
            'the person to.',
          'A farm manager is attached to ONE farm: without it, they would ' +
            'open an empty product.',
          'A supervisor covers the whole organisation. They are not given ' +
            'a farm, as that would limit them to it.',
        ],
      },
      {
        title: 'Remove someone',
        body: [
          'You deactivate, you do not delete. Their entries keep their ' +
            'name, and their access stops immediately.',
        ],
      },
    ],
  },
];
