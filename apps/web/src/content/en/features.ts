import type { FeatureGroup } from '../features';

/**
 * What Wousson does, in English.
 *
 * Same areas, same slugs and same order as `../features.ts`: the slugs are
 * URL segments, and `../index.ts` refuses to build if they diverge.
 */
export const FEATURE_GROUPS: readonly FeatureGroup[] = [
  // -------------------------------------------------------------------
  {
    slug: 'cheptel',
    title: 'Flock management',
    intro:
      'The headcount comes from the recorded movements, never from a ' +
      'copied total. It cannot drift silently, and every change keeps its ' +
      'reason.',
    page: {
      lead:
        'The farm holds the headcount, in two populations: chicks and ' +
        'laying hens. Nothing else to create before counting the first egg, ' +
        'and a batch of chicks becomes laying hens in a single step, on the ' +
        'day they start laying.',
      rules: [
        {
          title: 'The headcount is rebuilt every time you look',
          body:
            'The number shown comes from the recorded movements, for chicks ' +
            'as for laying hens. “There are 9,400 hens” is written nowhere: ' +
            'that sentence would be true one day and false the next.',
        },
        {
          title: 'You record an event, never a total',
          body:
            '“600 hens arrived on 12 March” can be entered; “there are now ' +
            '9,400 hens” cannot. That is what lets you answer “why”, not ' +
            'just “how many”.',
        },
        {
          title: 'An exit cannot exceed what is present',
          body:
            'Wousson refuses deaths or culls above the day’s headcount. A ' +
            'refusal almost always points to a forgotten arrival, and it is ' +
            'better than a negative headcount nobody notices.',
        },
        {
          title: 'Nothing is deleted',
          body:
            'A mistake is corrected, not erased. The history stays ' +
            'attributable: you can always say who recorded what, and when.',
        },
      ],
    },
    features: [
      {
        slug: 'effectif',
        title: 'Real-time headcount',
        summary:
          'How many chicks and laying hens are present, and what makes ' +
          'those numbers move.',
        details: [
          'Current headcount by category, flock age in weeks.',
          'Monthly mortality rate, by category.',
          'Incoming and outgoing movements, listed separately.',
        ],
      },
      {
        slug: 'mouvements',
        title: 'Arrivals, transfers, culls',
        summary:
          'Every change in the flock is a dated event, never a headcount ' +
          'correction.',
        details: [
          'Initial placement, top-ups, transfers between farms, chicks ' +
            'moved to laying.',
          'An exit cannot exceed the headcount present.',
          'The direction of the movement is chosen before entry: a transfer ' +
            'recorded the wrong way round skews two farms at once.',
        ],
      },
      {
        slug: 'mortalite',
        title: 'Recording deaths',
        summary:
          'The farm manager’s daily task, with the suspected cause when it ' +
          'is known.',
        details: [
          'Counters with large buttons: you enter data standing up, in a ' +
            'hen house.',
          'Causes suggested per organisation, and editable.',
          'History of records, to put the day in context.',
        ],
      },
    ],
  },

  // -------------------------------------------------------------------
  {
    slug: 'production',
    title: 'Egg production',
    intro:
      'One collection per farm per day, with no set time: you collect when ' +
      'you collect.',
    page: {
      lead:
        'Entry follows the real gesture: trays of 30 eggs, then loose eggs. ' +
        'The product adapts to the trade, not the other way round.',
      rules: [
        {
          title: 'One collection per farm per day',
          body:
            'No imposed time, no morning and evening collections to ' +
            'reconcile. If the day is already recorded, someone counted ' +
            'before you: you correct it, you do not create a second one.',
        },
        {
          title: 'The laying rate shows while you enter',
          body:
            '“907 eggs” says nothing to someone who does not know the ' +
            'headcount by heart; “85%” can be judged at once.',
        },
        {
          title: 'Broken and dirty eggs count separately',
          body: 'They are noted at collection, apart from what goes on sale.',
        },
        {
          title: 'The whole notebook can be brought in',
          body:
            'A missed day can still be recorded, whatever its date: a farm ' +
            'arriving with years of notebooks can bring them all in. Only a ' +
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
          'Laying rate calculated while you enter: 907 eggs says nothing, ' +
            '85% does.',
          'Broken and dirty eggs counted separately: they are produced, but ' +
            'not sold.',
          'A missed day can still be recorded, and past years’ notebooks ' +
            'can be brought in.',
        ],
      },
      {
        slug: 'suivi',
        title: 'Laying follow-up',
        summary: 'Eggs, trays, laying rate and losses, by day, month or year.',
        details: [
          'A period with no data counts as zero and stays in the table: it ' +
            'does not disappear.',
          'Only the farm manager enters and corrects a collection; the ' +
            'supervisor reads it. Every entry keeps its author’s name.',
        ],
      },
    ],
  },

  // -------------------------------------------------------------------
  {
    slug: 'aliment-stocks',
    title: 'Feed and stock',
    intro:
      'Feed is the biggest expense of a laying hen farm. Tracking it means ' +
      'tracking the margin.',
    page: {
      lead:
        'What matters is not the stock level, it is the time left before ' +
        'running out. “340 kg” tells you nothing; “eleven days” tells you ' +
        'when to order.',
      rules: [
        {
          title: 'Days left are calculated, not guessed',
          body:
            'Each feed shows the days left before running out, kept up to ' +
            'date with the farm’s headcount.',
        },
        {
          title: 'The unit is the item’s unit',
          body:
            'It is set when the item is created. Taking “5 bags” out of a ' +
            'stock kept in kilos would lower the level by five, and the ' +
            'inventory would be wrong without any check noticing.',
        },
        {
          title: 'A movement is reversed, not edited',
          body:
            'The correction is an opposite movement, and both traces remain. ' +
            'That is what lets you find out what really happened, rather ' +
            'than a figure that changed without explanation.',
        },
        {
          title: 'Stock is visible when you decide',
          body:
            'The farm manager sees what is left of the chosen type before ' +
            'entering the quantity: you decide what to hand out knowing ' +
            'what remains.',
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
          'The unit is the item’s unit: you do not take bags out of a stock ' +
            'kept in kilos.',
          'History of feed handed out, newest first.',
          'The hand-out screen only hands out; deliveries are recorded from ' +
            'the stock screens.',
        ],
      },
      {
        slug: 'inventaire',
        title: 'Inventory and deliveries',
        summary: 'Purchases, losses and corrections, kept by the farm manager.',
        details: [
          'Days left: “340 kg” tells you nothing, “eleven days” tells you ' +
            'when to order.',
          'A movement is not edited: it is reversed, and both traces ' +
            'remain.',
        ],
      },
    ],
  },

  // -------------------------------------------------------------------
  {
    slug: 'depenses-ventes',
    title: 'Expenses and sales',
    intro:
      'What comes in and what goes out, entered as it happens, with the ' +
      'receipts.',
    page: {
      lead:
        'Entry mirrors the way a sale is really made: you agree on a total ' +
        'for a quantity, and you do not work out the unit price.',
      rules: [
        {
          title: 'Two of the three amounts are enough',
          body:
            'Quantity, unit price, total: the third is worked out. At the ' +
            'market you say “twelve trays for 240,000”, not “twelve trays at ' +
            '20,000 each”.',
        },
        {
          title: 'A confirmed expense is locked',
          body:
            'A draft can be picked up freely; a confirmed expense no longer ' +
            'changes. Otherwise, a margin already read and shared could ' +
            'change afterwards.',
        },
        {
          title: 'Two currencies do not add up',
          body:
            'A total mixing Guinean francs and euros would look right and be ' +
            'wrong, with nothing to flag it. Each currency has its own block ' +
            'and total.',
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
          'Quantity, unit, then two of the three amounts: the third is ' +
            'worked out.',
          'No customer directory to keep: the name is written at the time ' +
            'of sale.',
          'Part payment accepted: it is the most common case at the market.',
        ],
      },
      {
        slug: 'depenses',
        title: 'Expenses',
        summary: 'Feed, veterinarian, transport, staff, with receipts.',
        details: [
          'A draft can be picked up, a confirmed expense is locked: a ' +
            'margin does not change afterwards.',
          'Receipts kept privately: only your organisation sees them.',
        ],
      },
    ],
  },

  // -------------------------------------------------------------------
  {
    slug: 'creances',
    title: 'Receivables',
    intro:
      'What has been sold but not yet paid for, with the detail by ' +
      'customer and how late it is.',
    page: {
      lead:
        'A sale on credit at the market is kept in your head, then ' +
        'forgotten. Cash runs short without anyone knowing where it went: ' +
        'receivables exist so the answer can be read.',
      rules: [
        {
          title: 'Part payment is the norm',
          body:
            'The full amount is rarely paid at the time of sale. What is ' +
            'still owed becomes a receivable; the rest is already in the ' +
            'till, and the two are read separately.',
        },
        {
          title: 'Oldest first',
          body:
            'That is the order you chase payments in, and the order of the ' +
            'list. Sorting by amount would put a recent receivable ahead of ' +
            'the one that has been dragging on for four months.',
        },
        {
          title: 'Name, paid, outstanding, age',
          body:
            'Four columns, nothing more. To call a customer, you need to ' +
            'know who, how much they have already paid, what they still ' +
            'owe, and since when.',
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
          'Sorted from oldest to newest, the order for chasing payment.',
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
          'Each payment is a dated event: you know when the customer paid.',
        ],
      },
    ],
  },

  // -------------------------------------------------------------------
  {
    slug: 'pieces',
    title: 'Invoices and documents',
    intro:
      'Invoice, receipt, goods received note and goods issued note, ' +
      'numbered automatically and printed from the screen where the entry ' +
      'already exists.',
    page: {
      lead:
        'A document that never leaves the screen proves nothing to a bank ' +
        'or to the tax office. The four documents come from entries already ' +
        'made: they recalculate nothing, and nothing is entered twice.',
      rules: [
        {
          title: 'Numbering with no duplicates and no gaps',
          body:
            'Each kind of document has its own sequence, per organisation ' +
            'and per financial year. The number is assigned on ' +
            'confirmation: two phones confirming at the same moment get two ' +
            'different numbers.',
        },
        {
          title: 'The sequence restarts on 1 January',
          body:
            'The financial year is the calendar year. A draft gets no ' +
            'number: giving it one would leave a gap in the sequence the day ' +
            'it is abandoned, and a sequence with gaps gets rejected ' +
            'outright.',
        },
        {
          title: 'Nothing prints without an identifiable issuer',
          body:
            'Until the organisation has its registered name, tax number ' +
            '(NIF), trade register number (RCCM) and address, the app ' +
            'refuses to issue and names what is missing. These details are ' +
            'entered by Wousson: a tax number corrected afterwards would ' +
            'contradict documents already handed over.',
        },
        {
          title: 'The farm manager issues',
          body:
            'The supervisor reads the same entries but issues no documents: ' +
            'they did not record them.',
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
          'The invoice shows the net state of the sale: what was sold, what ' +
            'is already paid, and what is still due.',
          'The amounts come from the entries. A document that recalculated ' +
            'its total would end up contradicting your accounts.',
          'The same button prints on the phone, the tablet and the browser.',
        ],
      },
      {
        slug: 'bons-de-stock',
        title: 'Goods received and goods issued notes',
        summary:
          'Every stock movement produces its note, with the name of whoever ' +
          'entered it.',
        details: [
          'The direction of the note comes from the type of movement, never ' +
            'from the sign of the quantity.',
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
          'A button that refuses to print says exactly which detail is ' +
            'missing, and whom to ask.',
        ],
      },
    ],
  },

  // -------------------------------------------------------------------
  {
    slug: 'indicateurs',
    title: 'Indicators and margins',
    intro:
      'The real production cost per tray and the net margin are less than ' +
      'three clicks away.',
    page: {
      lead:
        'The calculation is not hard, it is tedious, so it does not get ' +
        'done. Farmers know how much they sell, rarely how much they earn. ' +
        'These screens exist for that.',
      rules: [
        {
          title: 'Every figure is recalculated',
          body:
            'Headcounts, rates and margins are rebuilt from the entries every ' +
            'time you look. A figure on screen is always the sum of what was ' +
            'entered, never a copied value that could have drifted.',
        },
        {
          title: 'Day, month, year',
          body:
            'The chosen time frame applies to production as well as ' +
            'finances: you compare a period, not a screen.',
        },
        {
          title: 'A period with no data counts as zero and stays in the table',
          body:
            'It does not disappear. That zero is only true if nobody ' +
            'collected: leaving it by mistake skews the whole week’s laying ' +
            'rate, and it is better to see it.',
        },
        {
          title: 'The detail can be opened',
          body:
            'Tapping an indicator opens what it is made of: the sales behind ' +
            'the sales total, the calculation behind the margin. A figure ' +
            'you cannot rebuild cannot be checked.',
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
          'Several currencies stay separate: adding two currencies gives a ' +
            'number that does not exist.',
        ],
      },
      {
        slug: 'cout-alveole',
        title: 'Production cost per tray',
        summary:
          'The figure that tells you whether the farm makes money, and on ' +
          'what.',
        details: [
          'Over the chosen period: day, month or year.',
          'The calculation nobody redoes by hand every week.',
        ],
      },
      {
        slug: 'periodes',
        title: 'Tracking by period',
        summary:
          'Production and finances read over the same time frame, so they ' +
          'can be compared.',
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
          'An alert only reaches its recipient: nobody reads someone else’s ' +
            'inbox.',
          'You choose what you want to be warned about, and the setting ' +
            'stops the alert at the source.',
        ],
      },
    ],
  },

  // -------------------------------------------------------------------
  {
    slug: 'organisation',
    title: 'Farms, teams and permissions',
    intro:
      'One organisation, several farms, and roles that follow the task ' +
      'rather than the rank.',
    features: [
      {
        slug: 'roles',
        title: 'Three roles, three jobs',
        summary: 'Farm manager, supervisor, and the Wousson team.',
        details: [
          'Each task belongs to one role only: the farm manager counts and ' +
            'keeps the books, the supervisor decides.',
          'A farm manager is attached to one farm; the supervisor covers ' +
            'the organisation.',
          'Nobody is deleted: a member who leaves is deactivated, and their ' +
            'entries keep their name.',
        ],
      },
      {
        slug: 'abonnement',
        title: 'Subscription and access',
        summary:
          'The plan, the current period and the account status can be read ' +
          'in the app.',
        details: [
          'An expired subscription suspends data entry, never reading: the ' +
            'figures already recorded stay available.',
          'When an entry is refused, the app says why, instead of failing ' +
            'silently.',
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
