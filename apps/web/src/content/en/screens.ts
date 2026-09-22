import { screenSet } from '../screens';

export const SCREENSHOTS = screenSet({
  collecte: {
    alt:
      'Wousson Collection screen, in French: the list of the last few ' +
      'days’ collections and the New collection window, with counters for ' +
      '30-egg trays, loose eggs, broken and dirty eggs.',
    caption: 'Today’s collection, in trays and then loose eggs.',
  },
  historique: {
    alt:
      'Wousson History screen, in French: the month’s total in trays, then ' +
      'each dated collection, which can be edited.',
    caption: 'The month’s history, collection by collection.',
  },
  connexion: {
    alt:
      'Wousson sign-in page, in French: email address, password, and ' +
      'access by invitation.',
    caption: 'One account per person, invited by the supervisor.',
  },
});
