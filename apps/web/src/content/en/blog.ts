import type { BlogArticle } from '../blog';

/** The blog, in English. Same slugs and same order as `../blog.ts`. */
export const BLOG_ARTICLES: readonly BlogArticle[] = [
  {
    slug: 'tenir-la-collecte-au-quotidien',
    title: 'Keeping the collection day by day',
    summary:
      'One collection a day, entered in a few steps: what makes a reliable ' +
      'laying record.',
    published: '2026-09-27',
    sections: [
      {
        body: [
          'The collection is the most repeated task on a laying hen farm. ' +
            'It is also the one every later figure depends on: a forgotten ' +
            'day, or a day counted twice, skews the whole month.',
        ],
      },
      {
        title: 'One collection per farm per day',
        body: [
          'Wousson accepts a single collection per farm per day, with no set ' +
            'time: you collect when you collect. If the day is already ' +
            'recorded, it is corrected, not entered a second time.',
        ],
      },
      {
        title: 'Count the way you do on the farm',
        body: [
          'Eggs are counted in trays of 30, then one by one. Broken and ' +
            'dirty eggs are noted separately, at the same time. The total is ' +
            'worked out while you enter.',
        ],
      },
      {
        title: 'Catching up on a missed day',
        body: [
          'A past day can still be recorded, even months later. Only a ' +
            'future date and an already closed month are refused. Past ' +
            'years’ paper records can be brought in the same way.',
        ],
      },
    ],
  },
  {
    slug: 'poussins-et-pondeuses',
    title: 'Chicks and laying hens: two populations, one flock',
    summary:
      'Why Wousson counts chicks separately, and how a chick becomes a ' +
      'laying hen.',
    published: '2026-09-27',
    sections: [
      {
        body: [
          'A laying hen farm often raises two populations at once: chicks ' +
            'that are growing, and hens that are laying. Mixing them into ' +
            'one figure blurs everything you want to read afterwards.',
        ],
      },
      {
        title: 'A category, not a new object',
        body: [
          'In Wousson, the category is carried by each movement: an ' +
            'arrival, a death or a cull says whether it concerns chicks or ' +
            'laying hens. There is nothing to create before you start.',
        ],
      },
      {
        title: 'Moving into lay is a decision',
        body: [
          'A chick does not become a laying hen with age: it becomes one ' +
            'when you decide, by moving it into lay. The number of birds ' +
            'does not change, only their category.',
        ],
      },
      {
        title: 'A headcount that keeps itself up to date',
        body: [
          'The headcount is never typed in. It is rebuilt from the recorded ' +
            'movements, for each category, and each indicator looks at the ' +
            'population it concerns.',
        ],
      },
    ],
  },
  {
    slug: 'ce-que-rapporte-une-alveole',
    title: 'Knowing what a tray earns you',
    summary:
      'The production cost per tray and the net margin, with no ' +
      'spreadsheet and no sums by hand.',
    published: '2026-09-27',
    sections: [
      {
        body: [
          'At the end of the month, two questions come back: what did a tray ' +
            'cost me, and how much did I really earn? Without a tool, you ' +
            'answer from memory, often too late to decide.',
        ],
      },
      {
        title: 'Record what happens, when it happens',
        body: [
          'Expenses, sales and payments are recorded when they happen, with ' +
            'their receipts. What is still owed becomes a receivable, ' +
            'followed until it is paid.',
        ],
      },
      {
        title: 'Read, do not recalculate',
        body: [
          'Wousson brings these entries together and shows the production ' +
            'cost per tray and the net margin, for the day, the month or the ' +
            'year. Nobody retypes a figure.',
        ],
      },
      {
        title: 'A closed month no longer moves',
        body: [
          'Once the month is closed, its figures are fixed. What you showed ' +
            'a partner or a bank stays true the following month.',
        ],
      },
    ],
  },
];
