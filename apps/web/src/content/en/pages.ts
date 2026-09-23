import type { PageTexts } from '../pages';

/** The page texts, in English. Same keys as `../pages.ts`. */
export const PAGES: PageTexts = {
  chrome: {
    skipLink: 'Skip to content',
    mainNav: 'Main navigation',
    mainNavMobile: 'Main navigation, mobile',
    menu: 'Menu',
    signIn: 'Sign in',
    tryWousson: 'Try Wousson',
    footerTagline: 'The management software for laying hen farms.',
    footerWhatsapp: 'Message us on WhatsApp',
    publishedBy: 'published by',
    breadcrumb: 'Breadcrumb',
    labelled: (label, title) => `${label}: ${title}`,
    inGuide: 'In the guide',
    pending: 'To be provided',
    languageName: 'English',
    languageSwitch: 'Language',
    siteTitle: 'Wousson: management software for laying hen farms',
    ogLocale: 'en_GB',
  },

  home: {
    meta: {
      title: 'Wousson: management software for laying hen farms',
      description:
        'Track the flock, egg production, stock and margins of your laying ' +
        'hen farm. The production cost per tray and the net margin in less ' +
        'than three clicks.',
    },
    heroTitle: 'Know what your farm produces, and what it earns you',
    heroLead:
      'Wousson follows a laying hen farm day by day: the flock, the eggs, ' +
      'the stock and the money. The real production cost per tray and the ' +
      'net margin are less than three clicks away.',
    heroDevices: 'One app for the phone, the tablet and the computer.',
    seeFeatures: 'Explore the features',
    trackTitle: 'What Wousson covers',
    trackLead: 'Five areas out of seven, from the flock to the margin.',
    ctaTitle: 'Get started with Wousson',
    ctaBody:
      'Create your account and your farm in a few minutes, then invite ' +
      'your team. Fourteen-day trial, no card required. The guide then ' +
      'explains every screen, role by role.',
    ctaTry: 'Create my account',
    ctaResources: 'Getting started guide',
  },

  features: {
    meta: {
      title: 'Features',
      description:
        'Flock, egg production, feed and stock, expenses and sales, ' +
        'receivables, documents, indicators and margins: what Wousson ' +
        'actually tracks.',
    },
    lead:
      'Seven areas, in the order of a farm’s day: the flock first, what it ' +
      'produces, what it eats, then the money.',
    trackTitle: 'What you track',
    count: (n) => `${n} features`,
    doTitle: 'What you do',
    rulesTitle: 'The rules Wousson applies',
    rulesLead: 'An entry that breaks them is refused, with the reason.',
    nextDomain: 'Next area',
    notFound: 'Area not found',
  },

  resources: {
    meta: {
      title: 'Resources',
      description:
        'The user guide to learn Wousson, the help centre to get unstuck.',
    },
    lead: 'How to use Wousson: two documents, two uses.',
    guideTagline: (n) => `${n} walkthroughs to master Wousson, step by step.`,
    guideDescription:
      'From the first screen to day-to-day operations, each walkthrough ' +
      'guides you according to your role: farm manager or supervisor.',
    guideAction: 'Start the guide',
    helpTagline: 'An answer when something does not work as expected.',
    helpDescription: (n) =>
      `Find ${n} answers to common situations: a refused action, an ` +
      'empty screen, a wrong amount or an entry problem.',
    helpAction: 'Open the help centre',
    beginnerTitle: 'Just getting started?',
    beginnerBody: [
      'Begin with ',
      'Getting started',
      ', then choose the walkthrough for your role.',
    ],
    beginnerAction: 'Getting started',
    stuckTitle: 'Running into a problem?',
    stuckBody:
      'Check the Help centre first. If it does not cover your situation, ' +
      'contact us directly.',
  },

  about: {
    meta: {
      title: 'About',
      description:
        'Why Wousson exists, what we believe, what we guarantee, and how ' +
        'to reach us.',
    },
    title: 'About Wousson',
    lead:
      'Wousson exists so that a laying hen farmer knows, every day, what ' +
      'the farm produces and what it earns.',
    storyTitle: 'Why Wousson',
    story: [
      'On many farms, the egg collection goes into a notebook, feed ' +
        'purchases onto receipts, sales into memory. Every day is recorded, ' +
        'but nobody sees the whole picture.',
      'At the end of the month, the simplest question has no answer: what ' +
        'did a tray cost me, and how much did I really earn?',
      'A spreadsheet helps for a while. Then it has to be kept up to date, ' +
        'shared, and the right version found again. And a broken formula ' +
        'warns nobody.',
      'Wousson follows what the farm already does: count the eggs, record ' +
        'the losses, hand out feed, sell, pay. From those actions, it ' +
        'calculates the rest.',
    ],
    fieldTitle: 'Built for the life of a farm',
    field: [
      {
        title: 'Several people, clear roles',
        body:
          'The farm manager records the day, the supervisor follows the ' +
          'results of all their farms.',
      },
      {
        title: 'Entry that matches the field',
        body: 'Eggs are counted in trays of 30, then one by one.',
      },
      {
        title: 'A notebook you can catch up on',
        body: 'A forgotten day can be entered later, even months later.',
      },
      {
        title: 'A network that drops',
        body: 'The app says so at once, instead of pretending it has saved.',
      },
      {
        title: 'Phone, tablet or computer',
        body: 'One app, the same figures everywhere.',
      },
    ],
    beliefsTitle: 'What we believe',
    beliefs: [
      {
        title: 'The farm belongs to the farmer, and so do its figures',
        body: 'What you record serves your farm, and nothing else.',
      },
      {
        title: 'A wrong figure is worse than no figure',
        body:
          'A decision made on a wrong margin is expensive. Wousson refuses ' +
          'an inconsistent entry rather than accepting it silently.',
      },
      {
        title: 'Simple first',
        body:
          'One screen too many is a screen nobody opens. Each entry takes ' +
          'only a few steps.',
      },
      {
        title: 'Cost per tray above all',
        body:
          'Knowing what a tray costs is knowing what to sell it for. The ' +
          'cost per tray and the net margin are less than three clicks away.',
      },
    ],
    whoTitle: 'Who we are',
    who: (publisher) => [
      `Wousson is designed and published by ${publisher}.`,
      'We work alongside farmers. Wousson runs every day on a working ' +
        'laying hen farm, and that is where most of its improvements come ' +
        'from.',
      'We do not sell general-purpose software repainted for poultry. We ' +
        'build a tool for a single trade.',
    ],
    promiseTitle: 'What we guarantee',
    promises: [
      {
        title: 'Your data stays yours',
        body:
          'Each organisation only sees its own farms. The Wousson team has ' +
          'no access to your collections, your sales or your margins.',
      },
      {
        title: 'Figures recalculated, never retyped',
        body:
          'The headcount, the laying rate, the cost per tray and the margin ' +
          'are recalculated from what your team recorded. Nobody edits them ' +
          'by hand.',
      },
      {
        title: 'No network, no false save',
        body:
          'Without a connection, the app says so clearly and saves nothing. ' +
          'You always know what has been saved.',
      },
      {
        title: 'Your data stays readable',
        body:
          'If the subscription stops, only data entry stops. Everything you ' +
          'recorded stays readable.',
      },
      {
        title: 'A person answers you',
        body:
          'A question, a blocker: you write on WhatsApp, and someone from ' +
          'the team answers.',
      },
    ],
    contactTitle: 'Contact us',
    whatsappTitle: 'WhatsApp',
    whatsappBody:
      'The fastest way. It is also where subscription and payment ' +
      'questions are handled.',
    emailTitle: 'Email',
    emailBody: 'For a written request or a document to send us.',
    usersTitle: 'You already use Wousson',
    usersBody:
      'The help centre answers the situations that come up again and ' +
      'again: a refused entry, an empty screen, an amount that does not ' +
      'match.',
    ctaTitle: 'Try Wousson on your farm',
    ctaBody: (days) =>
      `${days}-day trial, no card required. Record your first collections ` +
      'and read your first indicators.',
    ctaPricing: 'See pricing',
  },

  pricing: {
    meta: {
      title: 'Pricing',
      description:
        'One Wousson subscription, everything included, with a fourteen-day ' +
        'trial and no card required.',
    },
    title: 'Pricing',
    lead: 'One subscription, everything included.',
    planName: 'Wousson',
    perMonth: 'per month',
    includedTitle: 'What the subscription includes',
    included: [
      'Every feature',
      'As many farms and members as you need',
      'Phone, tablet and computer',
      'The user guide and the help centre',
    ],
    trialTitle: 'The trial',
    trialBody: (days) =>
      `${days} days to record your collections and see your first ` +
      'indicators. No card is required.',
    paymentTitle: 'Payment',
    paymentBody:
      'By Orange Money or bank transfer. At the end of the trial, message ' +
      'us on WhatsApp: the subscription is extended as soon as payment ' +
      'arrives.',
    endTitle: 'If you do not pay',
    endBody: 'Your data stays readable. Only data entry stops, until payment.',
    cta: 'Start the trial',
    question: 'Ask a question',
  },

  guide: {
    meta: {
      title: 'User guide',
      description:
        'Wousson walkthroughs, step by step: getting started, recording ' +
        'the collection, tracking stock, reading the indicators.',
    },
    title: 'User guide',
    lead:
      'Thirteen walkthroughs, each taken from the first screen to the ' +
      'result.',
    audiences: {
      all: { label: 'Everyone', intro: 'Read this first, whatever your role.' },
      manager: {
        label: 'Farm manager',
        intro: 'A farm’s day: collection, deaths, stock, sales and expenses.',
      },
      lead: {
        label: 'Supervisor',
        intro: 'Running the organisation and its farms.',
      },
    },
    steps: (n) => `${n} steps`,
    neighbours: 'Continue the walkthrough',
    previous: 'Previous',
    next: 'Next',
    ifStuck: 'If you are stuck',
    allJourneys: 'All walkthroughs',
    notFound: 'Walkthrough not found',
  },

  help: {
    meta: {
      title: 'Help centre',
      description:
        'Answers to the questions that come up: signing in, flock, ' +
        'collection, stock, finances, users.',
    },
    title: 'Help centre',
    lead: (n) => `${n} answers, sorted by situation.`,
    answers: (n) => `${n} answer${n > 1 ? 's' : ''}`,
    notFoundTitle: 'Cannot find your answer?',
    notFoundLead:
      'The user guide describes the full walkthroughs, step by step. For ' +
      'anything else, message us on WhatsApp.',
    allCategories: 'All topics',
    notFound: 'Topic not found',
  },

  legal: {
    meta: {
      title: 'Legal information',
      description:
        'Legal notice, privacy policy, terms of use and cookie policy of ' +
        'Wousson, published by Badiar Tech.',
    },
    title: 'Legal information',
    lead: (name, place) =>
      `Wousson is published by ${name}, a private company based in ${place}.`,
    pending: (items) =>
      `Some information has yet to be provided by the publisher: ${items}. ` +
      'It is flagged in the documents concerned.',
    articles: (n) => `${n} sections`,
    questions: 'For any question:',
    updated: 'Last updated:',
    dateLocale: 'en-GB',
    others: 'Other documents',
    translationNotice:
      'This is a translation provided for convenience. The French version ' +
      'is the only one that is legally binding.',
    notFound: 'Document not found',
  },

  notFound: {
    title: 'This page does not exist',
    lead:
      'The requested address cannot be found. It may have changed, or the ' +
      'link that brought you here is out of date.',
    home: 'Home',
  },
};
