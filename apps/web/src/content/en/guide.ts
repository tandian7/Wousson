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
    summary: 'From creating your account to your first collection.',
    audience: 'all',
    steps: [
      {
        title: 'Open your account',
        body: [
          'You are starting your own farm: sign up from “Try Wousson”. Your ' +
            'account, your organisation and your first farm are created ' +
            'together, and you are their supervisor.',
          'You are joining a team: the supervisor sends you an invitation. ' +
            'It attaches you to a farm, works only once and expires after ' +
            'seven days.',
        ],
      },
      {
        title: 'Know your role',
        body: [
          'A farm has two roles, and each sees different screens.',
          'The farm manager runs the farm: counts the eggs, records deaths, ' +
            'keeps the stock and the books. The supervisor decides and ' +
            'reads the results. They can also record, if the matching ' +
            'tasks are assigned to them.',
        ],
      },
      {
        title: 'Record the starting flock',
        body: [
          'The supervisor records the birds on hand from the Flock tab. It ' +
            'is the farm’s first event: without it, no laying rate can be ' +
            'calculated.',
        ],
      },
      {
        title: 'Enter the first collection',
        body: [
          'From the Collection tab. The “First steps” card there lists what ' +
            'is left to do, up to inviting your team.',
        ],
      },
    ],
  },
  {
    slug: 'tableau-de-bord',
    title: 'Finding your way around the app',
    summary: 'The tabs for each role, and where to find the rest.',
    audience: 'all',
    steps: [
      {
        title: 'Farm manager',
        body: [
          'Collection, Stock, Sales, Expenses, Account.',
          'The Collection tab opens on the last few days’ collections.',
          'Deaths, Feed and History are on the Account page, under “More ' +
            'features”.',
        ],
      },
      {
        title: 'Supervisor',
        body: [
          'Flock, Finances, Production, Account.',
          'If collection is assigned to you, as it is to whoever creates ' +
            'the organisation, the Collection tab comes first. Stock, Sales ' +
            'and Expenses are then under “More features”.',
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
          'Trays of 30 first, then loose eggs.',
          'The laying rate shows while you enter.',
        ],
      },
      {
        title: 'Broken and dirty',
        body: ['They are counted separately, apart from what goes on sale.'],
      },
      {
        title: 'Catch up on a day',
        body: [
          'The date picker goes back without limit: a farm that is starting ' +
            'out can enter its notebooks from previous years.',
          'Only a future date and a date in an already closed month are ' +
            'refused, for every dated entry: collection, flock, stock, ' +
            'expense, sale.',
        ],
      },
    ],
  },
  {
    slug: 'enregistrer-les-mortalites',
    title: 'Recording deaths',
    summary: 'Recording a death, reading the history.',
    audience: 'manager',
    steps: [
      {
        title: 'Record',
        body: [
          'Deaths screen, from “More features” on the Account page. Button ' +
            'at the bottom right. The headcount present is shown before ' +
            'entry.',
          'The suspected cause is optional.',
        ],
      },
      {
        title: 'Read your history',
        body: ['The screen lists your recent records.'],
      },
    ],
  },
  {
    slug: 'gerer-l-aliment',
    title: 'Managing feed',
    summary: 'Daily hand-outs and deliveries.',
    audience: 'manager',
    steps: [
      {
        title: 'Hand out feed',
        body: [
          'Feed screen, on the farm manager’s side. The stock of the chosen ' +
            'type shows before you enter the quantity.',
          'This screen is only for handing out. A delivery is recorded from ' +
            'the Stock tab.',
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
            'entered at the time of sale, with no directory to keep.',
        ],
      },
      {
        title: 'The amounts',
        body: [
          'Two of the three amounts are enough: quantity, unit price, total. ' +
            'The third is worked out.',
        ],
      },
      {
        title: 'The payment',
        body: [
          'Part payment is accepted.',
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
          'A draft can be picked up freely. A confirmed expense is locked.',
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
        title: 'If the document shows “Xxxxx”',
        body: [
          'A header detail is missing: registered name, tax number, trade ' +
            'register number or address. The document still prints, marked ' +
            '“Incomplete legal details”. These details are entered by ' +
            'Wousson, not in the app: ask us for them.',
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
        ],
      },
      {
        title: 'Arrivals and transfers',
        body: [
          'The Flock tab has Arrivals for what comes in, and Movements for ' +
            'transfers between farms.',
          'The direction of the movement is chosen before entry.',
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
            'Finances.',
        ],
      },
      {
        title: 'Read an empty period',
        body: ['A period with no data counts as zero and stays in the table.'],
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
        body: ['It is one click away from the Finances tab.'],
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
        body: ['Every figure is recalculated from the entries.'],
      },
      {
        title: 'Open the detail',
        body: [
          'In the Finances tab, tapping an indicator opens what it is made of.',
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
          'A farm manager is attached to a single farm.',
          'A supervisor covers the whole organisation; they are not attached ' +
            'to any farm.',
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
