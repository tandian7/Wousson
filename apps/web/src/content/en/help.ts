import type { HelpCategory } from '../help';

/** The help centre, in English. Same topics and slugs as `../help.ts`. */
export const HELP_CATEGORIES: readonly HelpCategory[] = [
  {
    slug: 'connexion',
    title: 'Signing in and access',
    summary: 'Signing in, recovering your password, understanding a refusal.',
    articles: [
      {
        slug: 'mot-de-passe-oublie',
        question: 'I forgot my password',
        answer: [
          'From the sign-in screen, ask for a reset. A link is sent to your ' +
            'sign-in address; it opens the screen where you choose a new ' +
            'password.',
          'You are not asked for your current password: it is precisely the ' +
            'one you forgot.',
        ],
      },
      {
        slug: 'aucune-donnee',
        question: 'I can sign in, but I see no data',
        answer: [
          'Most often, the account is not attached to any farm. A farm ' +
            'manager works IN a farm: their scope is that farm, and without ' +
            'an attachment they see none of its data.',
          'Your organisation’s supervisor can fix this from the Users ' +
            'screen.',
        ],
      },
      {
        slug: 'compte-suspendu',
        question: 'My account shows “no access”',
        answer: [
          'Your account exists but has been suspended or deactivated. It is ' +
            'not a deletion: your entry history stays attributable, and ' +
            'reactivation gives you back your access intact.',
          'Contact your organisation’s supervisor.',
        ],
      },
    ],
  },
  {
    slug: 'compte',
    title: 'Managing your account',
    summary: 'Name, phone, sign-in address, password.',
    articles: [
      {
        slug: 'changer-adresse',
        question: 'How do I change my sign-in address',
        answer: [
          'Settings, Security section. Your current password is required: ' +
            'otherwise, an unlocked phone left on a table would be enough to ' +
            'take over the account.',
          'The change is not immediate. A confirmation message goes to the ' +
            'NEW address; until it is opened, you still sign in with the ' +
            'old one.',
          'The link you receive does not sign you in: it only confirms the ' +
            'change. Your data, your role and your access stay the same; ' +
            'only the sign-in address changes.',
        ],
      },
      {
        slug: 'modifier-profil',
        question: 'How do I change my name or phone number',
        answer: [
          'Settings, Profile section. This name identifies your entries to ' +
            'the other members of your organisation.',
        ],
      },
    ],
  },
  {
    slug: 'organisation',
    title: 'Organisation and farms',
    summary: 'Opening a farm, closing it, renaming it.',
    articles: [
      {
        slug: 'ouvrir-ferme',
        question: 'How do I open a new farm',
        answer: [
          'A farm is opened with Wousson. It is a structural step: it ' +
            'commits your organisation, and a farm with no flock skews the ' +
            'averages until an arrival is recorded.',
        ],
      },
      {
        slug: 'fermer-ferme',
        question: 'Can a farm be deleted',
        answer: [
          'No, and that is deliberate. A farm holds collections, deaths and ' +
            'sales: years of entries. Deleting it would take them with it.',
          'A farm is CLOSED. It leaves day-to-day work and keeps its history ' +
            'readable. It can be reopened.',
        ],
      },
    ],
  },
  {
    slug: 'cheptel',
    title: 'Flock and mortality',
    summary: 'Headcount, arrivals, transfers, death records.',
    articles: [
      {
        slug: 'effectif-faux',
        question: 'The headcount shown does not match my count',
        answer: [
          'The headcount is not a number that is typed in: it is rebuilt ' +
            'from the recorded movements.',
          'A gap therefore means an event is missing or one too many. Go ' +
            'through the incoming and outgoing movements in the Flock tab ' +
            'to find which.',
        ],
      },
      {
        slug: 'mortalite-refusee',
        question: 'My death record is refused',
        answer: [
          'You cannot record more dead hens than there are present. If the ' +
            'count is blocked, the recorded headcount is lower than what you ' +
            'count: an arrival may be missing.',
        ],
      },
    ],
  },
  {
    slug: 'collecte',
    title: 'Collection and production',
    summary: 'Daily entry, catching up, corrections.',
    articles: [
      {
        slug: 'deuxieme-collecte',
        question: 'A second collection today is refused',
        answer: [
          'There is only one collection per farm per day. If the day is ' +
            'already recorded, someone counted before you.',
          'It is not a permissions issue: the day already exists. Correct ' +
            'it from History rather than creating a second one.',
        ],
      },
      {
        slug: 'journee-oubliee',
        question: 'I forgot to enter yesterday',
        answer: [
          'Choose yesterday’s date in the picker: a missed day can always ' +
            'be caught up, whatever its date.',
          'The picker goes back without limit, to catch up a missed day as ' +
            'well as to bring in the history of a farm arriving on Wousson ' +
            'with years of notebooks.',
          'Only two dates are refused: a future date, and a date in an ' +
            'already closed month.',
        ],
      },
      {
        slug: 'qui-corrige',
        question: 'Who can correct a collection',
        answer: [
          'A farm manager of the farm. The supervisor reads the collection, ' +
            'but cannot rewrite its figures.',
          'Each collection keeps the name of the person who entered it: ' +
            'the question “who counted these eggs” always has an answer.',
        ],
      },
    ],
  },
  {
    slug: 'stocks',
    title: 'Feed and stock',
    summary: 'Hand-outs, deliveries, units, days left.',
    articles: [
      {
        slug: 'unite-figee',
        question: 'I cannot change the unit of a hand-out',
        answer: [
          'The unit is the item’s unit, set when it was created. Being able ' +
            'to take “5 bags” out of a stock kept in kilos would lower the ' +
            'level by five, and the inventory would be wrong without any ' +
            'check noticing.',
          'To change the unit, you change the item.',
        ],
      },
      {
        slug: 'corriger-mouvement',
        question: 'How do I correct a stock movement',
        answer: [
          'A movement is not edited: it is reversed by an opposite ' +
            'movement, and both traces remain.',
          'That is what lets you find out what really happened, rather than ' +
            'a figure that changed without explanation.',
        ],
      },
    ],
  },
  {
    slug: 'finances',
    title: 'Sales, expenses and finances',
    summary: 'Amounts, receivables, margins, currencies.',
    articles: [
      {
        slug: 'montant-different',
        question: 'The recorded total differs from what I typed',
        answer: [
          'The total of a sale is recalculated from the quantity and the ' +
            'unit price. When it differs from what you typed, the difference ' +
            'is shown under the field, before saving.',
        ],
      },
      {
        slug: 'depense-figee',
        question: 'I can no longer edit an expense',
        answer: [
          'A confirmed expense is locked. Otherwise, a margin already read ' +
            'could change afterwards.',
          'A draft, on the other hand, can be picked up freely.',
        ],
      },
      {
        slug: 'deux-devises',
        question: 'Why are my amounts not added up',
        answer: [
          'Two currencies do not add up. A total mixing Guinean francs and ' +
            'euros would look right and be wrong, with nothing to flag it.',
          'Each currency therefore has its own block and total.',
        ],
      },
    ],
  },
  {
    slug: 'pieces',
    title: 'Invoices, receipts and notes',
    summary: 'Issuing, numbering, legal details.',
    articles: [
      {
        slug: 'piece-refusee',
        question: 'The button refuses to print my invoice',
        answer: [
          'It names what is missing from the header: registered name, tax ' +
            'number, trade register number or address. Without these ' +
            'details, the document would look official without being so.',
          'This information is entered by Wousson, not in the app: it ' +
            'binds every document already handed over, and a tax number ' +
            'corrected afterwards would contradict those issued before.',
        ],
      },
      {
        slug: 'numero-piece',
        question: 'Can I choose a document’s number',
        answer: [
          'No. The number is assigned automatically on confirmation, and ' +
            'never changes afterwards.',
          'The sequence belongs to your organisation and to the kind of ' +
            'document; it restarts on 1 January.',
        ],
      },
      {
        slug: 'piece-introuvable',
        question: 'I cannot see the print button',
        answer: [
          'Issuing is reserved for the farm manager. The supervisor reads ' +
            'the entries, but does not issue their documents.',
          'On a sale, also check that it is confirmed: a draft has no ' +
            'document.',
        ],
      },
    ],
  },
  {
    slug: 'utilisateurs',
    title: 'Users and permissions',
    summary: 'Invite, attach to a farm, change a role, deactivate.',
    articles: [
      {
        slug: 'invitation-refusee',
        question: 'My invitation is refused',
        answer: [
          'A farm manager must be attached to a farm; a supervisor must ' +
            'not be.',
          'An address that is already a member of your organisation cannot ' +
            'be invited a second time.',
        ],
      },
      {
        slug: 'courriel-non-recu',
        question: 'The invited person did not receive the email',
        answer: [
          'The invitation exists even when the email is not sent. The link ' +
            'stays on screen after sending: copy it and pass it on however ' +
            'you like.',
          'An email quota may be reached temporarily; the link works in all ' +
            'cases.',
        ],
      },
      {
        slug: 'retirer-membre',
        question: 'How do I remove someone from my team',
        answer: [
          'A member is deactivated, not deleted. Their entries keep their ' +
            'name: “collection created by Mamadou” must stay readable after ' +
            'they leave.',
          'A deactivated member loses all access immediately.',
        ],
      },
    ],
  },
  {
    slug: 'abonnement',
    title: 'Subscription and payment',
    summary: 'Plan, period, payment status.',
    articles: [
      {
        slug: 'etat-abonnement',
        question: 'Where can I see my subscription status',
        answer: [
          'Settings, Billing section: the plan, the current period and the ' +
            'account status can be read there.',
          'Payment is made directly with Wousson: message us on WhatsApp ' +
            'and we will tell you how to pay. The period is extended as soon ' +
            'as the payment is received.',
        ],
      },
      {
        slug: 'saisie-suspendue',
        question: 'I am told data entry is suspended',
        answer: [
          'Your organisation’s subscription has expired. Reading is never ' +
            'cut off: your figures stay available, only writing is ' +
            'suspended.',
          'Data entry resumes as soon as the period is extended. No data is ' +
            'lost in the meantime.',
        ],
      },
    ],
  },
  {
    slug: 'technique',
    title: 'Technical problems',
    summary: 'Network, unavailable screens, lost device.',
    articles: [
      {
        slug: 'ecran-indisponible',
        question: 'A screen shows “unavailable”',
        answer: [
          'The app always shows the current figures and keeps no copy on ' +
            'the device. Without a network, it says so rather than showing ' +
            'figures from the day before yesterday.',
          'Pull the screen down to try again.',
        ],
      },
      {
        slug: 'appareil-perdu',
        question: 'I lost my phone',
        answer: [
          'Nothing is stored on it. Change your password from another ' +
            'device, in the Security section.',
          'If you can no longer sign in, your organisation’s supervisor can ' +
            'suspend your account until it is found.',
        ],
      },
    ],
  },
];
