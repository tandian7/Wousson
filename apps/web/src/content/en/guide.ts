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
    slug: 'enregistrer-les-collectes',
    title: 'Recording collections',
    summary: 'One a day per farm, in trays, can be caught up.',
    audience: 'manager',
    steps: [
      {
        title: 'Open the entry',
        body: [
          'Collection tab, “Collection” button at the bottom right. Today’s ' +
            'collection is offered; “Change” picks another day.',
          'The action needs the Collection and flock block, which the ' +
            'supervisor assigns.',
        ],
      },
      {
        title: 'Count',
        body: [
          'Trays of 30 first, then single eggs. The total and the laying ' +
            'rate show while you enter them.',
        ],
      },
      {
        title: 'Broken and dirty',
        body: ['They are counted apart from what goes on sale.'],
      },
      {
        title: 'Catch up on or correct a day',
        body: [
          'The date picker goes back without limit: a farm that is starting ' +
            'out can enter the notebook of past years. Only a future date ' +
            'and a date in a closed month are refused.',
          'A collection entered by mistake is corrected or deleted from ' +
            'History, as long as its month is open.',
        ],
      },
    ],
  },
  {
    slug: 'enregistrer-les-mortalites',
    title: 'Recording deaths',
    summary: 'Record a death, by category, and correct it.',
    audience: 'manager',
    steps: [
      {
        title: 'Record',
        body: [
          'Deaths screen, under “More features” in the Account tab. Button ' +
            'at the bottom right.',
          'Choose the category, chicks or laying hens: the current ' +
            'headcount of that category is shown before you enter it. The ' +
            'presumed cause is optional.',
        ],
      },
      {
        title: 'Review and delete',
        body: [
          'The screen lists your recent records. A wrong record can be ' +
            'deleted while its month is open; the deletion stays on record.',
        ],
      },
    ],
  },
  {
    slug: 'gerer-l-aliment',
    title: 'Managing feed',
    summary: 'Daily issues, deliveries, alert threshold.',
    audience: 'manager',
    steps: [
      {
        title: 'Issue feed',
        body: [
          'Stock tab, Exit button. Choose the feed and the reason: ' +
            'consumption, loss, adjustment or transfer. The item’s stock is ' +
            'shown before you enter the quantity, and an exit beyond it is ' +
            'refused.',
        ],
      },
      {
        title: 'Record a delivery',
        body: [
          'Record the purchase in Expenses, Feed category: the item, what ' +
            'was delivered, the amount. The feed enters stock together with ' +
            'the expense. The action needs the Expenses block.',
        ],
      },
      {
        title: 'Be warned before running out',
        body: [
          'Give the item an alert threshold. Below it, an alert warns you.',
        ],
      },
    ],
  },
  {
    slug: 'gerer-les-ventes',
    title: 'Managing sales',
    summary: 'Quantity, unit, amounts, customer, payment, contacts.',
    audience: 'manager',
    steps: [
      {
        title: 'Enter a sale',
        body: [
          'Sales tab. The product, then the quantity and its unit. Type the ' +
            'first letters of the customer: their contact comes up, with their ' +
            'phone number and the last price charged.',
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
          'A partial payment is accepted. What is still owed becomes a ' +
            'receivable, and shows in the Receivables screen.',
          'A credit sale needs the customer’s contact. Paid in cash, a typed ' +
            'name is enough.',
        ],
      },
      {
        title: 'The contact book',
        body: [
          'Finances, then Contacts. Each contact shows what the customer ' +
            'bought, what they still owe, farm by farm, and their last ' +
            'purchase. A supplier contact shows their expenses and prices.',
          'Names already typed on sales are offered there: a contact is ' +
            'created in one tap and takes over those sales. Two duplicate ' +
            'contacts can be merged.',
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
          'Expenses tab. A draft does not count in the totals yet; a ' +
            'confirmed expense does.',
          'While its month is open, a confirmed expense can be edited or ' +
            'cancelled. Once the supervisor closes the month, nothing in it ' +
            'changes.',
        ],
      },
      {
        title: 'Receipts',
        body: [
          'Photograph the receipt when you record the expense, or later: ' +
            'the icon on the row opens its receipts. Five at most per ' +
            'expense, full screen in one tap.',
          'The “Without receipt” filter shows the expenses still to ' +
            'complete. A receipt can be added even to a closed month; it can ' +
            'only be removed while the month is open. A cancelled expense ' +
            'keeps its own.',
          'Receipts stay private: only members who can see the expense’s ' +
            'farm can open them.',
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
            'movement. Nothing is typed again: the document takes the ' +
            'amounts already recorded.',
          'A sale must be confirmed to produce its invoice. A draft has no ' +
            'number, and so no document.',
        ],
      },
      {
        title: 'The number',
        body: [
          'It is assigned automatically on confirmation, once, and never ' +
            'changes.',
          'The sequence belongs to your organisation and to the kind of ' +
            'document. It restarts on 1 January.',
        ],
      },
      {
        title: 'If the document shows “Xxxxx”',
        body: [
          'A detail is missing from the header: company name, tax number, ' +
            'trade register number or address. The document is still ' +
            'issued, marked “Incomplete legal details”. The farm owner ' +
            'completes them in Settings, Company section; the next ' +
            'document shows them.',
        ],
      },
    ],
  },
  {
    slug: 'gerer-le-cheptel',
    title: 'Managing the flock',
    summary: 'Arrivals, culls, transfers, start of lay.',
    audience: 'lead',
    steps: [
      {
        title: 'Record an event, not a headcount',
        body: [
          'You write “600 laying hens arrived on 12 March”, never “there ' +
            'are now 9,400 hens”. The Livestock tab keeps the chick and ' +
            'laying hen headcount from those events.',
        ],
      },
      {
        title: 'Arrivals, culls and transfers',
        body: [
          'Arrivals screen for what comes in, Movements screen for culls ' +
            'and transfers between farms. Each movement states its ' +
            'category, chicks or laying hens.',
        ],
      },
      {
        title: 'Start of lay',
        body: [
          'The day chicks start laying, a start of lay moves them to laying ' +
            'hens. The total does not change, only the category does.',
          'It is an action of the Collection and flock block: assign it to ' +
            'yourself if you do it.',
        ],
      },
    ],
  },
  {
    slug: 'suivre-la-production',
    title: 'Following laying',
    summary: 'Eggs, trays, laying rate, by period.',
    audience: 'lead',
    steps: [
      {
        title: 'Choose the period',
        body: [
          'Laying tab. Day, month or year: the choice also applies to the ' +
            'Money tab.',
        ],
      },
      {
        title: 'Reading an empty period',
        body: ['A period with no data is worth zero and stays in the table.'],
      },
      {
        title: 'Live',
        body: [
          'The screen updates as soon as a collection is recorded for the ' +
            'farm, without reloading.',
        ],
      },
    ],
  },
  {
    slug: 'comprendre-les-finances',
    title: 'Understanding the finances and indicators',
    summary: 'The month’s money, the margin, the cost per tray, closing.',
    audience: 'lead',
    steps: [
      {
        title: 'Home',
        body: [
          'The Home tab says whether all is well and carries the month’s ' +
            'money: sales, expenses and margin.',
        ],
      },
      {
        title: 'Margin and cost per tray',
        body: [
          'Margins and Monthly report screens, under “More features”. ' +
            'Tapping a figure opens what it is made of. They are all rebuilt ' +
            'from what was entered.',
        ],
      },
      {
        title: 'Closing the month',
        body: [
          'From the Monthly report. Once closed, nobody writes in that month ' +
            'any more, and it does not reopen: check it first.',
        ],
      },
    ],
  },
  {
    slug: 'gerer-les-utilisateurs',
    title: 'Managing users and their actions',
    summary: 'Invite, assign action blocks, deactivate.',
    audience: 'lead',
    steps: [
      {
        title: 'Invite',
        body: [
          'Users screen, under “More features”. Choose the role, then the ' +
            'farm a farm manager belongs to. A supervisor covers the whole ' +
            'organisation.',
        ],
      },
      {
        title: 'Assign the actions',
        body: [
          'Each member, you included, gets blocks: Collection and flock, ' +
            'Feed and stock, Sales and payments, Expenses.',
          'With no block, a member reads everything and enters nothing: a ' +
            'partner, an accountant.',
          'Managing members, closing a month, the subscription and the ' +
            'settings stay with the supervisor. To share them, appoint a ' +
            'second supervisor.',
        ],
      },
      {
        title: 'Removing someone',
        body: [
          'You deactivate, you do not delete. Their entries keep their ' +
            'name, and their access ends at once.',
        ],
      },
    ],
  },
];
