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
    footerTagline:
      'Management software for laying hen farms, for Guinea and West Africa.',
    footerWhatsapp: 'Message us on WhatsApp',
    publishedBy: 'published by',
    breadcrumb: 'Breadcrumb',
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
        'Track your flock, egg production, stock and margins. Built for ' +
        'poultry farms in Guinea and West Africa.',
    },
    heroTitle: 'Know what your farm produces, and what it earns you',
    heroLead:
      'Wousson follows a laying hen farm day by day: the flock, the eggs, ' +
      'the stock and the money. The real production cost per tray and the ' +
      'net margin are less than three clicks away.',
    heroDevices: 'One app for the phone, the tablet and the computer.',
    seeFeatures: 'See the features',
    trackTitle: 'What you track',
    trackLead: 'Seven areas, from collection to margin. Here are five of them.',
    allFeatures: 'See all features',
    ctaTitle: 'Get started with Wousson',
    ctaBody:
      'Message us on WhatsApp: we set up your organisation and your farms, ' +
      'then each team member receives an invitation. The guide then ' +
      'explains every screen, role by role.',
    ctaWhatsapp: 'Message us on WhatsApp',
    ctaResources: 'Guide and help centre',
  },

  features: {
    meta: {
      title: 'Features',
      description:
        'Flock, egg production, feed and stock, expenses and sales, ' +
        'receivables, documents, indicators and margins: what Wousson ' +
        'actually tracks.',
    },
    lead: 'Seven areas, from collection to margin.',
    trackTitle: 'What you track',
    trackLead:
      'The order follows a farm’s day: the flock first, what it produces, ' +
      'what it eats, then the money.',
    count: (n) => `${n} features`,
    doTitle: 'What you do',
    rulesTitle: 'The rules Wousson applies',
    rulesLead: 'An entry that breaks them is refused, with the reason.',
    allDomains: 'All areas',
    notFound: 'Area not found',
  },

  resources: {
    meta: {
      title: 'Resources',
      description:
        'The user guide to learn Wousson, the help centre to get unstuck.',
    },
    lead: 'Two documents, two uses.',
    guideDescription:
      'How to use Wousson, from the first screen to the result. Thirteen ' +
      'walkthroughs, each written for the role that carries it out: ' +
      'farm manager or supervisor.',
    guideCount: (n) => `${n} walkthroughs`,
    helpDescription:
      'An action is refused, a screen stays empty, an amount does not match. ' +
      'Short answers, sorted by situation.',
    helpCount: (n) => `${n} answers`,
    beginnerTitle: 'You are just starting',
    beginnerBody:
      'Begin with the “Getting started” walkthrough, then read the one for ' +
      'your role.',
    beginnerAction: 'Getting started',
    stuckTitle: 'Something does not go through',
    stuckBody:
      'Some entries are refused on purpose: one collection per day, a ' +
      'headcount that cannot be typed in, a confirmed expense that is ' +
      'locked. The help centre explains each of these refusals.',
  },

  about: {
    meta: {
      title: 'About',
      description:
        'Who Wousson is built for, what it guarantees, and how to contact us.',
    },
    title: 'About Wousson',
    lead: 'Management software for laying hen farms in Guinea and West Africa.',
    forWhomTitle: 'Who it is for',
    forWhomLead:
      'A farm where several people work, with different responsibilities.',
    roles: [
      {
        title: 'The farm manager',
        body:
          'Runs a farm: counts eggs and deaths, keeps the stock, sales and ' +
          'expenses.',
      },
      {
        title: 'The supervisor',
        body:
          'Oversees all of the organisation’s farms, invites members and ' +
          'reads the consolidated indicators.',
      },
    ],
    promiseTitle: 'What Wousson guarantees',
    promiseLead: 'Four commitments.',
    principles: [
      {
        title: 'Your data stays yours',
        body: 'Each organisation only sees its own farms.',
      },
      {
        title: 'Recalculated figures',
        body:
          'The headcount, the laying rate and the margins are recalculated ' +
          'from what your team recorded.',
      },
      {
        title: 'The same tool on all your screens',
        body:
          'The phone, the tablet and the computer open the same app, with ' +
          'the same figures.',
      },
      {
        title: 'The product says when it cannot',
        body: 'Without a network, the app says so and saves nothing.',
      },
    ],
    contactTitle: 'Contact us',
    usersTitle: 'You already use Wousson',
    usersBody:
      'The help centre covers the situations that come up again and again. ' +
      'From the app, the Help centre screen also lets you report a problem ' +
      'to the platform administrator.',
    billingTitle: 'Your subscription',
    billingBody: [
      'To pay for or extend a subscription, message us on WhatsApp at ',
      '. The period is extended as soon as the payment is received.',
    ],
    discoverTitle: 'You are discovering the product',
    discoverBody: ['Write to ', '.'],
    publishedBy: (name, place) => `Wousson is published by ${name}, ${place}.`,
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
    neighbours: 'Nearby walkthroughs',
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
      'The user guide describes the full walkthroughs, step by step. From ' +
      'the app, the Help centre screen lets you report a problem to the ' +
      'platform administrator.',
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
