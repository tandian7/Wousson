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
    page: {
      rules: [
        {
          title: 'The headcount is rebuilt every time you look',
          body:
            'The number shown comes from the recorded movements, for chicks ' +
            'as for laying hens.',
        },
        {
          title: 'You record an event, never a total',
          body:
            'An arrival, a death or a cull is entered with its date. The ' +
            'headcount itself is never typed in.',
        },
        {
          title: 'An exit cannot exceed what is present',
          body: 'Wousson refuses deaths or culls above the day’s headcount.',
        },
        {
          title: 'Nothing is deleted',
          body:
            'A mistake is corrected, not erased. Every entry keeps its ' +
            'author and its date.',
        },
      ],
    },
    features: [
      {
        slug: 'effectif',
        title: 'Real-time headcount',
        summary:
          'The number of chicks and laying hens present, and the movements ' +
          'that change it.',
        details: [
          'Current headcount by category, flock age in weeks.',
          'Monthly mortality rate, by category.',
          'Incoming and outgoing movements, listed separately.',
        ],
      },
      {
        slug: 'mouvements',
        title: 'Arrivals, transfers, culls',
        summary: 'Every change in the flock is a dated event.',
        details: [
          'Initial placement, top-ups, transfers between farms, chicks ' +
            'moved to laying.',
          'An exit cannot exceed the headcount present.',
          'The direction of the movement is chosen before entry.',
        ],
      },
      {
        slug: 'mortalite',
        title: 'Recording deaths',
        summary:
          'Daily entry by the farm manager, with the suspected cause when ' +
          'it is known.',
        details: [
          'Counters with large buttons.',
          'Causes suggested per organisation, and editable.',
          'History of records.',
        ],
      },
    ],
  },

  {
    slug: 'production',
    title: 'Egg production',
    intro: 'One collection per farm per day, with no set time.',
    page: {
      rules: [
        {
          title: 'One collection per farm per day',
          body:
            'No imposed time. A day already recorded is corrected; it is ' +
            'not entered a second time.',
        },
        {
          title: 'The laying rate shows while you enter',
          body: 'It appears as soon as the eggs are counted.',
        },
        {
          title: 'Broken and dirty eggs count separately',
          body: 'They are noted at collection, apart from saleable eggs.',
        },
        {
          title: 'The whole notebook can be brought in',
          body:
            'A past day can still be recorded, whatever its date. Only a ' +
            'future date and an already closed month are refused.',
        },
      ],
    },
    features: [
      {
        slug: 'collecte',
        title: 'Daily collection',
        summary: 'Entered in trays of 30 eggs, plus loose eggs.',
        details: [
          'Laying rate shown while you enter.',
          'Broken and dirty eggs counted separately.',
          'A missed day can still be recorded, and past years’ notebooks ' +
            'can be brought in.',
        ],
      },
      {
        slug: 'suivi',
        title: 'Laying follow-up',
        summary: 'Eggs, trays, laying rate and losses, by day, month or year.',
        details: [
          'A period with no data counts as zero and stays in the table.',
          'Only the farm manager enters and corrects a collection; the ' +
            'supervisor reads it. Every entry keeps its author’s name.',
        ],
      },
    ],
  },

  {
    slug: 'aliment-stocks',
    title: 'Feed and stock',
    intro: 'Feed handed out, deliveries, and the remaining stock of each item.',
    page: {
      rules: [
        {
          title: 'Days left are shown for each feed',
          body:
            'Each feed shows the days left before running out, kept up to ' +
            'date with the farm’s headcount.',
        },
        {
          title: 'The unit is the item’s unit',
          body:
            'It is set when the item is created and applies to each of its ' +
            'movements.',
        },
        {
          title: 'A movement is reversed, not edited',
          body: 'The correction is an opposite movement, and both traces remain.',
        },
        {
          title: 'Stock is shown before entry',
          body:
            'The farm manager sees what is left of the chosen type before ' +
            'entering the quantity.',
        },
      ],
    },
    features: [
      {
        slug: 'sorties',
        title: 'Feed handed out',
        summary:
          'What the farm manager hands out, with the remaining stock shown ' +
          'before entry.',
        details: [
          'The unit is the item’s unit.',
          'History of feed handed out, newest first.',
          'Deliveries are recorded from the stock screens.',
        ],
      },
      {
        slug: 'inventaire',
        title: 'Inventory and deliveries',
        summary: 'Purchases, losses and corrections, kept by the farm manager.',
        details: [
          'A movement is not edited: it is reversed, and both traces ' +
            'remain.',
        ],
      },
    ],
  },

  {
    slug: 'depenses-ventes',
    title: 'Expenses and sales',
    intro: 'Sales and expenses, entered as they happen, with the receipts.',
    page: {
      rules: [
        {
          title: 'Two of the three amounts are enough',
          body: 'Quantity, unit price, total: the third is worked out.',
        },
        {
          title: 'A confirmed expense is locked',
          body:
            'A draft can be edited freely; a confirmed expense no longer ' +
            'changes.',
        },
        {
          title: 'Two currencies do not add up',
          body: 'Each currency has its own block and total.',
        },
      ],
    },
    features: [
      {
        slug: 'ventes',
        title: 'Sales',
        summary:
          'Eggs, culled hens, droppings. The customer is entered at the ' +
          'time of sale.',
        details: [
          'Quantity, unit, then two of the three amounts.',
          'The customer’s name is written at the time of sale, with no ' +
            'directory to keep.',
          'Part payment accepted.',
        ],
      },
      {
        slug: 'depenses',
        title: 'Expenses',
        summary: 'Feed, veterinarian, transport, staff, with receipts.',
        details: [
          'A draft can be edited, a confirmed expense is locked.',
          'Receipts visible to your organisation only.',
        ],
      },
    ],
  },

  {
    slug: 'creances',
    title: 'Receivables',
    intro:
      'What has been sold but not yet paid for, with the detail by ' +
      'customer and how late it is.',
    page: {
      rules: [
        {
          title: 'Part payment is accepted',
          body:
            'What is still owed becomes a receivable. What has been paid ' +
            'and what is still owed are read separately.',
        },
        {
          title: 'Oldest first',
          body: 'The list is sorted from the oldest receivable to the newest.',
        },
        {
          title: 'Name, paid, outstanding, age',
          body:
            'For each receivable: the customer, what they have already ' +
            'paid, what they still owe, and since when.',
        },
      ],
    },
    features: [
      {
        slug: 'suivi-creances',
        title: 'Receivables follow-up',
        summary: 'Who owes what, for how long, and what has already been paid.',
        details: [
          'Customer name, amount paid, amount outstanding, age of the ' +
            'receivable.',
          'Sorted from oldest to newest.',
          'The total owed can be read next to the period’s sales and ' +
            'expenses.',
        ],
      },
      {
        slug: 'encaissement',
        title: 'Collecting payment',
        summary: 'Tapping a receivable opens its payment, full or partial.',
        details: [
          'A part payment reduces the amount outstanding without closing ' +
            'the receivable.',
          'Each payment is dated.',
        ],
      },
    ],
  },

  {
    slug: 'pieces',
    title: 'Invoices and documents',
    intro:
      'Invoice, receipt, goods received note and goods issued note, ' +
      'numbered automatically and printed from the screen where the entry ' +
      'already exists.',
    page: {
      rules: [
        {
          title: 'Numbering with no duplicates and no gaps',
          body:
            'Each kind of document has its own sequence, per organisation ' +
            'and per financial year. The number is assigned on ' +
            'confirmation.',
        },
        {
          title: 'The sequence restarts on 1 January',
          body:
            'The financial year is the calendar year. A draft gets no ' +
            'number.',
        },
        {
          title: 'An incomplete document says so',
          body:
            'Until the organisation has its registered name, tax number ' +
            '(NIF), trade register number (RCCM) and address, the document ' +
            'prints “Xxxxx” in their place and reads “Incomplete legal ' +
            'details”. These details are entered by Wousson.',
        },
        {
          title: 'The farm manager issues',
          body: 'The supervisor reads the same entries but issues no documents.',
        },
      ],
    },
    features: [
      {
        slug: 'facture-recu',
        title: 'Invoice and payment receipt',
        summary:
          'A confirmed sale produces its invoice, a payment its receipt.',
        details: [
          'The invoice shows what was sold, what is already paid, and what ' +
            'is still due.',
          'The amounts come from the entries.',
          'Printing from the phone, the tablet and the browser.',
        ],
      },
      {
        slug: 'bons-de-stock',
        title: 'Goods received and goods issued notes',
        summary:
          'Every stock movement produces its note, with the name of whoever ' +
          'entered it.',
        details: [
          'The direction of the note comes from the type of movement.',
          'The note names the farm, the item, the quantity and its unit.',
        ],
      },
      {
        slug: 'identite-legale',
        title: 'Legal identity at the top of each document',
        summary:
          'Registered name, legal form, tax number, trade register number, ' +
          'tax regime, address and contacts.',
        details: [
          'Entered by Wousson when the organisation is set up, readable by ' +
            'the customer.',
          'If a detail is missing, printing is refused and the detail is ' +
            'named.',
        ],
      },
    ],
  },

  {
    slug: 'indicateurs',
    title: 'Indicators and margins',
    intro:
      'The real production cost per tray and the net margin are less than ' +
      'three clicks away.',
    page: {
      rules: [
        {
          title: 'Every figure is recalculated',
          body:
            'Headcounts, rates and margins are rebuilt from the entries every ' +
            'time you look.',
        },
        {
          title: 'Day, month, year',
          body: 'The chosen period applies to production as well as finances.',
        },
        {
          title: 'A period with no data counts as zero and stays in the table',
          body: 'It shows as zero instead of disappearing.',
        },
        {
          title: 'The detail can be opened',
          body: 'Tapping an indicator opens what it is made of.',
        },
      ],
    },
    features: [
      {
        slug: 'marges',
        title: 'Net margin',
        summary: 'What the period earned, with the detail behind the figure.',
        details: [
          'Over the chosen period: day, month or year.',
          'Each currency stays separate.',
        ],
      },
      {
        slug: 'cout-alveole',
        title: 'Production cost per tray',
        summary: 'The real cost of a tray over the period.',
        details: ['Over the chosen period: day, month or year.'],
      },
      {
        slug: 'periodes',
        title: 'Tracking by period',
        summary: 'Production and finances read over the same period.',
        details: [
          'Day, month or year, the choice applies to both areas.',
          'A period with no data counts as zero and stays in the table.',
        ],
      },
      {
        slug: 'alertes',
        title: 'Alerts',
        summary:
          'A stock below its threshold, a late receivable, a collection not ' +
          'entered.',
        details: [
          'An alert only reaches its recipient.',
          'You choose which alerts you receive.',
        ],
      },
    ],
  },

  {
    slug: 'organisation',
    title: 'Farms, teams and permissions',
    intro: 'One organisation, several farms, and a role for each member.',
    features: [
      {
        slug: 'roles',
        title: 'Three roles',
        summary: 'Farm manager, supervisor, and the Wousson team.',
        details: [
          'The farm manager enters data and keeps the books; the supervisor ' +
            'reads and decides.',
          'A farm manager is attached to one farm; the supervisor covers ' +
            'the organisation.',
          'A member who leaves is deactivated; their entries keep their ' +
            'name.',
        ],
      },
      {
        slug: 'abonnement',
        title: 'Subscription and access',
        summary:
          'The plan, the current period and the account status can be read ' +
          'in the app.',
        details: [
          'An expired subscription suspends data entry; reading stays ' +
            'possible.',
          'A refused entry shows its reason.',
        ],
      },
      {
        slug: 'isolation',
        title: 'Data isolation',
        summary: 'An organisation’s data never leaves that organisation.',
        details: [
          'Each organisation only sees its own farms, whatever the device.',
          'The Wousson team has no direct access to its customers’ farm ' +
            'data.',
        ],
      },
    ],
  },
];
