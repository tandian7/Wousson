import type { HelpCategory } from '../help';

/** The help centre, in English. Same topics and slugs as `../help.ts`. */
export const HELP_CATEGORIES: readonly HelpCategory[] = [
  {
    slug: 'connexion',
    title: 'Sign-in and account',
    summary:
      'Creating your account, signing in, recovering your password, editing ' +
      'your profile.',
    articles: [
      {
        slug: 'creer-un-compte',
        question: 'I do not have an account yet',
        answer: [
          'From the website, “Try Wousson”: you create your account and ' +
            'your organisation yourself, with a fourteen-day trial and no ' +
            'card required.',
          'If your supervisor invited you, open the invitation link instead: ' +
            'it attaches you to their organisation.',
        ],
      },
      {
        slug: 'mot-de-passe-oublie',
        question: 'I forgot my password',
        answer: [
          'From the sign-in screen, ask for a reset. A link is sent to your ' +
            'sign-in address; it opens a page where you choose a new ' +
            'password.',
          'The link does not sign you in: go back to the sign-in screen and ' +
            'enter the new password.',
        ],
      },
      {
        slug: 'aucune-donnee',
        question: 'I sign in, but I see no data',
        answer: [
          'Most often, the account is not attached to any farm. A farm ' +
            'manager only sees the data of their farm.',
          'The supervisor of your organisation can fix it from the Users ' +
            'screen.',
        ],
      },
      {
        slug: 'compte-suspendu',
        question: 'My account shows “no access”',
        answer: [
          'Your account exists but has been suspended or deactivated. Your ' +
            'entry history is kept, and reactivation gives you your access ' +
            'back.',
          'Contact the supervisor of your organisation.',
        ],
      },
      {
        slug: 'changer-adresse',
        question: 'How do I change my sign-in address',
        answer: [
          'Settings, Security section. Your current password is required.',
          'The change is not immediate. A confirmation message goes to the ' +
            'NEW address; until it is opened, you still sign in with the ' +
            'old one.',
          'The link you receive does not sign you in: it only confirms the ' +
            'change. Your data, role and access stay the same.',
        ],
      },
      {
        slug: 'modifier-profil',
        question: 'How do I change my name or phone number',
        answer: [
          'Settings, My profile section. This name identifies your entries ' +
            'to the other members of your organisation.',
        ],
      },
    ],
  },
  {
    slug: 'organisation',
    title: 'Organisation and farms',
    summary: 'Opening a farm, renaming it, closing it.',
    articles: [
      {
        slug: 'ouvrir-ferme',
        question: 'How do I open a new farm',
        answer: [
          'The farm owner opens it from the Farms screen, with “Add a ' +
            'farm”: a name is enough. The app then opens the Flock screen ' +
            'to record its starting headcount.',
        ],
      },
      {
        slug: 'renommer-ferme',
        question: 'How do I rename a farm or change its address',
        answer: ['The supervisor does it from the Farms screen.'],
      },
      {
        slug: 'fermer-ferme',
        question: 'Can a farm be deleted',
        answer: [
          'No. A farm keeps its collections, deaths and sales.',
          'A farm is CLOSED. It leaves day-to-day work and keeps its history ' +
            'readable. It can be reopened.',
        ],
      },
    ],
  },
  {
    slug: 'cheptel',
    title: 'Flock and mortality',
    summary: 'Headcount, chicks and laying hens, deaths.',
    articles: [
      {
        slug: 'effectif-faux',
        question: 'The headcount shown does not match my count',
        answer: [
          'The headcount is not a number you type: it is rebuilt from the ' +
            'recorded movements, separately for chicks and for laying hens.',
          'A gap means an event is missing, an event is extra, or a start of ' +
            'lay was not recorded. Go through the incoming and outgoing ' +
            'movements of the Livestock tab to find which.',
        ],
      },
      {
        slug: 'mortalite-refusee',
        question: 'My death record is refused',
        answer: [
          'You cannot record more dead birds than are present in the chosen ' +
            'category.',
          'Check the category first, chicks or laying hens. If it is right, ' +
            'an arrival or a start of lay may be missing.',
        ],
      },
      {
        slug: 'effacer-mortalite',
        question: 'I recorded a death by mistake',
        answer: [
          'It can be deleted from the Deaths screen while its month is ' +
            'open: by whoever holds the Collection and flock block, or by the ' +
            'supervisor.',
          'The deletion stays on record: what was deleted, by whom and when.',
        ],
      },
    ],
  },
  {
    slug: 'collecte',
    title: 'Collection and laying',
    summary: 'Daily entry, catching up, corrections.',
    articles: [
      {
        slug: 'deuxieme-collecte',
        question: 'A second collection today is refused',
        answer: [
          'There is only one collection per farm per day. If the day is ' +
            'already recorded, someone counted before you.',
          'Correct it from History.',
        ],
      },
      {
        slug: 'journee-oubliee',
        question: 'I forgot to enter yesterday',
        answer: [
          'In the entry, “Change”, then yesterday’s date: a missed day can ' +
            'always be caught up, whatever its date.',
          'Only two dates are refused: a future date, and a date in a month ' +
            'that is already closed.',
        ],
      },
      {
        slug: 'qui-corrige',
        question: 'Who can correct or delete a collection',
        answer: [
          'Whoever holds the Collection and flock block corrects or deletes ' +
            'it while its month is open. The supervisor can delete it even ' +
            'without that block.',
          'Each collection keeps the name of whoever entered it, and a ' +
            'deletion stays on record.',
        ],
      },
    ],
  },
  {
    slug: 'stocks',
    title: 'Feed and stock',
    summary: 'Issues, deliveries, units, alert thresholds.',
    articles: [
      {
        slug: 'unite-figee',
        question: 'I cannot change the unit of an issue',
        answer: [
          'The unit is the item’s, set when it was created.',
          'To change the unit, change the item.',
        ],
      },
      {
        slug: 'corriger-mouvement',
        question: 'How do I correct a stock movement',
        answer: [
          'A movement is not edited: record a correction, upward or ' +
            'downward. Both traces remain.',
        ],
      },
      {
        slug: 'seuil-alerte',
        question: 'How do I get warned before running out',
        answer: [
          'Give the item an alert threshold, in the Stock tab. Below it, an ' +
            'alert warns you.',
        ],
      },
    ],
  },
  {
    slug: 'finances',
    title: 'Sales, expenses and finances',
    summary: 'Amounts, edits, closing, currency.',
    articles: [
      {
        slug: 'montant-different',
        question: 'The saved total differs from what I typed',
        answer: [
          'A sale’s total is recalculated from the quantity and the unit ' +
            'price. When it differs from what you typed, the gap is shown ' +
            'under the field, before saving.',
        ],
      },
      {
        slug: 'depense-figee',
        question: 'I can no longer edit a sale or an expense',
        answer: [
          'Its month is closed: nothing in it changes, and a closed month ' +
            'does not reopen.',
          'While the month is open, an entry, even confirmed, can be edited ' +
            'or cancelled by whoever holds the matching block.',
        ],
      },
      {
        slug: 'changer-de-devise',
        question: 'How do I change currency',
        answer: [
          'The supervisor chooses it in Settings, Farm settings section, as ' +
            'long as no amount has been recorded.',
          'After that, it no longer changes. Write to us if you need to ' +
            'change it.',
        ],
      },
    ],
  },
  {
    slug: 'pieces',
    title: 'Invoices, receipts and slips',
    summary: 'Issuing, numbering, legal details.',
    articles: [
      {
        slug: 'piece-refusee',
        question: 'My invoice shows “Xxxxx”',
        answer: [
          'A detail is missing from the header: company name, tax number, ' +
            'trade register number or address. The document is still ' +
            'issued, marked “Incomplete legal details”.',
          'The farm owner completes them in Settings, Company section. The ' +
            'next document shows them.',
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
        question: 'I do not see the print button',
        answer: [
          'Issuing an invoice or a receipt needs the Sales and payments ' +
            'block; a goods-in or goods-out slip, the Feed and stock block.',
          'On a sale, also check that it is confirmed: a draft has no ' +
            'document.',
        ],
      },
    ],
  },
  {
    slug: 'utilisateurs',
    title: 'Users and permissions',
    summary: 'Inviting, assigning actions, deactivating.',
    articles: [
      {
        slug: 'invitation-refusee',
        question: 'My invitation is refused',
        answer: [
          'A farm manager must be attached to a farm; a supervisor must not ' +
            'be.',
          'An address that is already a member of your organisation cannot ' +
            'be invited a second time.',
        ],
      },
      {
        slug: 'courriel-non-recu',
        question: 'The invitee did not receive the email',
        answer: [
          'The invitation exists even when the email is not sent. The link ' +
            'stays on screen after sending: copy it and pass it on however ' +
            'you like.',
        ],
      },
      {
        slug: 'membre-sans-saisie',
        question: 'A member cannot enter anything',
        answer: [
          'They are missing the block for that action: Collection and flock, ' +
            'Feed and stock, Sales and payments, or Expenses.',
          'The supervisor assigns it from the Users screen. With no block, a ' +
            'member reads everything and enters nothing.',
        ],
      },
      {
        slug: 'retirer-membre',
        question: 'How do I remove someone from my team',
        answer: [
          'You deactivate a member, you do not delete them. Their entries ' +
            'keep their name.',
          'A deactivated member loses all access at once.',
        ],
      },
    ],
  },
  {
    slug: 'abonnement',
    title: 'Subscription and payment',
    summary: 'Trial, subscription status, payment.',
    articles: [
      {
        slug: 'etat-abonnement',
        question: 'Where do I see the status of my subscription',
        answer: [
          'Settings, Subscription section: the current period and the account ' +
            'status are shown there.',
          'Payment is made by card, secured by Paddle, the official ' +
            'reseller of Wousson. The subscription renews automatically and ' +
            'can be cancelled at any time from the customer area; the period ' +
            'is extended as soon as the payment is confirmed.',
        ],
      },
      {
        slug: 'saisie-suspendue',
        question: 'I am told that entry is suspended',
        answer: [
          'Your organisation’s trial or subscription has expired. Your ' +
            'figures remain readable; only entry is suspended.',
          'Entry resumes as soon as the period is extended. No data is lost ' +
            'in the meantime.',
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
          'Without a network, the app cannot show the figures, and says so. ' +
            'Nothing is saved silently.',
          'Pull the screen down to try again.',
        ],
      },
      {
        slug: 'appareil-perdu',
        question: 'I lost my phone',
        answer: [
          'Nothing is stored on it. Change your password from another ' +
            'device, Security section.',
          'If you can no longer sign in, the supervisor of your organisation ' +
            'can suspend your account until it is found.',
        ],
      },
    ],
  },
];
