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
    inGuide: 'In the guide',
    pending: 'To be provided',
    languageName: 'English',
    languageSwitch: 'Language',
    siteTitle: 'Wousson: management software for laying hen farms',
    ogLocale: 'en_GB',
    ctaTry: (days) => `Try it for ${days} days`,
  },

  home: {
    meta: {
      title: 'Wousson: management software for laying hen farms',
      description:
        'Wousson is online software to manage a laying hen farm: flock, ' +
        'laying, stock, expenses, sales and margins in one place.',
    },
    heroTitle: 'Run your poultry farm. Master your numbers at last.',
    heroLead:
      'Wousson is online software to manage your laying hen farm: laying, ' +
      'stock, expenses and sales in one place. Your team records in the ' +
      'field, you see what each farm produces and earns.',
    seeFeatures: 'See the features',
    problemTitle: 'The farm runs, its numbers far less so',
    problemLead:
      'The work gets done every day. It is the record of it that gets lost.',
    problems: [
      {
        title: 'Stock poorly tracked',
        body: 'You find out feed is short the day the last bag is opened.',
      },
      {
        title: 'Forgotten collections',
        body:
          'A day written on a scrap of paper, then lost. The month no longer ' +
          'adds up.',
      },
      {
        title: 'Scattered expenses',
        body: 'Receipts in a pocket, purchases from memory, nothing in one place.',
      },
      {
        title: 'Profitability that is hard to work out',
        body:
          'At the end of the month, nobody can say what a tray cost or what ' +
          'the farm earned.',
      },
    ],
    solutionTitle: 'Six areas, from collection to margin',
    solutionLead:
      'Wousson follows what the farm already does, and works out the rest.',
    domains: [
      {
        slug: 'cheptel',
        body:
          'Arrivals, deaths, culls and moves into lay are recorded day by ' +
          'day. The chick and laying hen headcount follows.',
      },
      {
        slug: 'production',
        body:
          'The day’s collection is entered in trays and single eggs, with ' +
          'broken eggs.',
      },
      {
        slug: 'aliment-stocks',
        body:
          'Every feed delivery and issue is recorded. The remaining stock is ' +
          'shown before you enter it.',
      },
      {
        slug: 'depenses-ventes',
        body:
          'Sales and expenses entered on the day they happen, and what is ' +
          'still to be collected, customer by customer.',
      },
      {
        slug: 'pieces',
        body:
          'Invoice, receipt, goods-in and goods-out slips, numbered and ' +
          'printed from the transaction that produces them.',
      },
      {
        slug: 'indicateurs',
        body:
          'The cost of a tray and the net margin, for the day, the month or ' +
          'the year, in less than three clicks.',
      },
    ],
    resultsTitle: 'What you gain',
    results: [
      {
        title: 'A reliable history',
        body:
          'Compare a day, a month or a year with the previous one, on ' +
          'figures nobody copied by hand.',
      },
      {
        title: 'Purchases planned ahead',
        body:
          'An alert warns you when a stock falls below its threshold: you ' +
          'order before running out.',
      },
      {
        title: 'Better-informed decisions',
        body: 'Spot the months when the margin rises or falls, and what moved it.',
      },
      {
        title: 'Several farms, without travelling',
        body:
          'Each team member records their own part. You follow all your ' +
          'farms without calling them one by one.',
      },
    ],
    ctaTitle: 'Ready to see your numbers clearly?',
    ctaBody: (trialDays) =>
      `Ask us your questions on WhatsApp, or try Wousson for ${trialDays} ` +
      `days with no card required.`,
    ctaWhatsapp: 'Contact us on WhatsApp',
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
      'Six areas, in the order of a farm’s day: the flock first, what it ' +
      'produces, what it eats, then the money.',
  },

  about: {
    meta: {
      title: 'About',
      description:
        'Why Wousson exists, what we guarantee, and how to reach us.',
    },
    title: 'About Wousson',
    lead:
      'Wousson exists so that a laying hen farmer knows, every day, what ' +
      'the farm produces and what it earns.',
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
          'What you record serves your farm, and nothing else. Each ' +
          'organisation only sees its own farms, and the Wousson team has ' +
          'no access to your collections, your sales or your margins.',
      },
      {
        title: 'A right figure, or no figure',
        body:
          'Wousson refuses an inconsistent entry rather than accepting it ' +
          'silently. Figures are rebuilt from what your team recorded: ' +
          'nobody retypes them.',
      },
      {
        title: 'Simple first',
        body:
          'One screen too many is a screen nobody opens. Each entry takes ' +
          'only a few steps.',
      },
      {
        title: 'Your data stays readable',
        body:
          'If the subscription stops, only data entry stops. Everything you ' +
          'recorded stays readable.',
      },
    ],
  },

  contact: {
    meta: {
      title: 'Contact',
      description:
        'A question before you start, a blocker, a payment: write to the ' +
        'Wousson team on WhatsApp or by email.',
    },
    title: 'Contact us',
    lead: 'Someone from the team answers you.',
    whatsappTitle: 'WhatsApp',
    whatsappBody: 'The quickest way to ask a question.',
    emailTitle: 'Email',
    emailBody: 'For a document or a written request.',
    usersTitle: 'You already use Wousson',
    usersBody: 'Answers to the most common blockers.',
  },

  pay: {
    meta: {
      title: 'Subscription payment',
      description: 'Secure payment page for the Wousson subscription.',
    },
    title: 'Subscription payment',
    lead: 'The secure payment page opens here. You have nothing to enter on this page itself.',
    loading: 'Opening the payment page.',
    missingTitle: 'No payment to open',
    missingBody:
      'This link does not point to a payment. Go back to the app and choose your plan from the Subscription screen.',
    unavailableTitle: 'The payment page could not open',
    unavailableBody:
      'Check your connection and disable any ad blocker, then reload this page. No payment is confirmed from this page.',
    doneTitle: 'Back to the app',
    doneBody:
      'This page confirms nothing. Reopen the app: your subscription status is read from our servers there, and confirmation can take a few moments.',
    openApp: 'Open the app',
  },

  pricing: {
    meta: {
      title: 'Pricing',
      description:
        'Wousson monthly at €22 excl. VAT or yearly at €220 excl. VAT, ' +
        'everything included, with a fourteen-day free trial and no card. ' +
        'Payment secured by Paddle.',
    },
    title: 'Pricing',
    lead:
      'Online software to manage your laying hen farm. Two plans, the same ' +
      'features.',
    monthlyName: 'Monthly',
    perMonth: 'excl. VAT, per month',
    monthlyNote: 'That is €26.40 incl. VAT per month for a customer in France.',
    yearlyName: 'Yearly',
    perYear: 'excl. VAT, per year',
    yearlyNote: 'Two months free compared with the monthly plan.',
    vatNote:
      'Applicable VAT is calculated according to the customer’s country at ' +
      'the time of payment.',
    includedTitle: 'What both plans include',
    included: [
      'Daily laying records',
      'Feed stock and consumption',
      'Expenses and sales',
      'Margins and production cost',
      'As many farms and members as you need',
      'Data entry by WhatsApp',
      'PDF export',
      'Phone, tablet and computer',
    ],
    trialTitle: 'Fourteen-day trial',
    trialBody: (days) =>
      `${days}-day free trial, no card required, to record your ` +
      'collections and see your first indicators. No commitment.',
    paymentTitle: 'Payment secured by Paddle',
    paymentBody:
      'Card payment is processed by Paddle, the official reseller of ' +
      'Wousson, which issues the invoice and applies VAT. The subscription ' +
      'renews automatically and can be cancelled at any time from the ' +
      'customer area.',
    endTitle: 'Without a subscription',
    endBody: 'Your data stays readable. Only data entry stops, until payment.',
    refundText: 'Refunds are possible within fourteen days:',
    refundLink: 'refund policy',
    termsLink: 'terms and conditions',
    cta: 'Start the trial',
    demo: 'Try the demo',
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

  blog: {
    meta: {
      title: 'Blog',
      description:
        'Articles for laying hen farmers: the collection, the flock, and ' +
        'what a tray earns you.',
    },
    title: 'Blog',
    lead: 'Short articles to help you run your laying hen farm.',
    dateLocale: 'en-GB',
    published: (date) => `Published on ${date}`,
    otherArticles: 'All articles',
    notFound: 'Article not found',
  },

  legal: {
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
