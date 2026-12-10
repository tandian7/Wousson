// Les phrases de WhatsApp, dans la langue du compte (ADR-022).

export type Locale = 'fr' | 'en';

const fr = {
  welcome: 'Bonjour !',
  chooseGesture: 'Que voulez-vous saisir ?',
  gesturesButton: 'Choisir',
  gesture: { collection: 'Collecte d’œufs', mortality: 'Mortalité', feed: 'Sortie d’aliment' },
  chooseFarm: 'Pour quelle ferme ?',
  farmsButton: 'Choisir la ferme',
  other: 'Autre',

  collectionFor: (farm: string, day: string) => `Collecte de ${farm}, ${day}.`,
  askTrays: 'Combien d’alvéoles pleines (30 œufs) ?',
  askUnits: 'Et combien d’œufs à l’unité, hors alvéoles ?',
  askBroken: 'Combien d’œufs cassés ?',
  none: 'Aucun',
  notANumber: 'Je n’ai pas compris ce nombre.',
  emptyCollection: 'Une collecte sans aucun œuf ne s’enregistre pas.',
  recap: (farm: string, day: string, trays: number, units: number, broken: number) =>
    `${farm}, ${day} :\n${trays} alvéoles et ${units} œufs\nCassés : ${broken}\n\nJ’enregistre ?`,

  mortalityFor: (farm: string, day: string) => `Mortalité à ${farm}, ${day}.`,
  askCategory: 'Quelles bêtes ?',
  category: { layer: 'Pondeuses', chick: 'Poussins' },
  askDeaths: (category: string) => `Combien de ${category} mortes ?`,
  atLeastOne: 'Il faut au moins une bête.',
  tooManyDeaths: (present: number, category: string) => `La ferme ne compte que ${present} ${category} aujourd’hui.`,
  askCause: 'Quelle cause ?',
  causesButton: 'Choisir la cause',
  noCause: 'Sans cause',
  typeCause: 'Tapez la cause.',
  causeNotFound: (text: string) => `Je ne trouve pas « ${text} » parmi les causes de votre organisation.`,
  recapMortality: (farm: string, day: string, count: number, category: string, cause: string | null) =>
    `${farm}, ${day} :\n${count} ${category} mortes\nCause : ${cause ?? 'non précisée'}\n\nJ’enregistre ?`,

  feedFor: (farm: string, day: string) => `Sortie d’aliment à ${farm}, ${day}.`,
  noFeed: (farm: string) => `Aucun aliment n’est en stock à ${farm} : rien ne peut sortir.`,
  askItem: 'Quel aliment ?',
  itemsButton: 'Choisir l’aliment',
  typeItem: 'Tapez le nom de l’aliment.',
  itemNotFound: (text: string) => `Je ne trouve pas « ${text} » parmi les aliments en stock.`,
  askQuantity: (unit: string, item: string, available: string) =>
    `Combien (${unit}) de ${item} sortent ? Il en reste ${available} ${unit}.`,
  atLeastOneUnit: 'Il faut sortir au moins une unité.',
  tooMuch: (available: string, unit: string, item: string) =>
    `Il ne reste que ${available} ${unit} de ${item}.`,
  destination: { layer: 'pondeuses', chick: 'poussins', shared: 'commun' },
  recapFeed: (farm: string, day: string, quantity: string, unit: string, item: string, destination: string) =>
    `${farm}, ${day} :\nSortie de ${quantity} ${unit} de ${item}\nPour : ${destination}\n\nJ’enregistre ?`,

  confirm: 'Confirmer',
  cancel: 'Annuler',
  cancelled: 'C’est annulé, rien n’a été enregistré. Écrivez-moi quand vous voulez recommencer.',
  saved: (farm: string, day: string) => `Enregistré : collecte de ${farm}, ${day}.`,
  savedMortality: (farm: string, day: string) => `Enregistré : mortalité à ${farm}, ${day}.`,
  savedFeed: (farm: string, day: string) => `Enregistré : sortie d’aliment à ${farm}, ${day}.`,
  alreadySaved: (farm: string, day: string) =>
    `La collecte de ${farm} pour le ${day} est déjà saisie. Rien n’a été enregistré. Pour la corriger, passez par l’application.`,
  refused: (reason: string) => `Rien n’a été enregistré : ${reason}`,
  failed: 'La saisie n’a pas pu être enregistrée. Rien n’a été écrit ; réessayez dans un instant.',
  roleRefused: 'votre rôle ne permet pas cette saisie sur cette ferme.',
  noRight:
    'Votre rôle ne permet aucune saisie par WhatsApp. Demandez au responsable de vous confier le bloc Collecte ou le bloc Stocks.',
  noFarm: 'Aucune ferme ne vous est rattachée. Demandez au responsable de vous y ajouter.',
  unsupported: 'Je ne lis que le texte et les boutons. Répondez par un nombre, ou écrivez « annuler ».',
  unknownNumber:
    'Ce numéro n’est relié à aucun compte Wousson. Dans l’application, ouvrez Paramètres, onglet Sécurité, puis « Saisir par WhatsApp » pour le relier.',
  linked: 'C’est fait : ce numéro est relié à votre compte Wousson. Écrivez-moi pour saisir.',
  linkFailed:
    'Ce code ne vaut rien : il est faux, expiré ou déjà utilisé. Demandez-en un nouveau dans l’application.',
};

type Texts = typeof fr;

const en: Texts = {
  welcome: 'Hello!',
  chooseGesture: 'What do you want to record?',
  gesturesButton: 'Choose',
  gesture: { collection: 'Egg collection', mortality: 'Deaths', feed: 'Feed used' },
  chooseFarm: 'Which farm?',
  farmsButton: 'Choose the farm',
  other: 'Other',

  collectionFor: (farm, day) => `Collection for ${farm}, ${day}.`,
  askTrays: 'How many full trays (30 eggs)?',
  askUnits: 'And how many loose eggs, outside trays?',
  askBroken: 'How many broken eggs?',
  none: 'None',
  notANumber: 'I did not understand that number.',
  emptyCollection: 'A collection without any egg is not recorded.',
  recap: (farm, day, trays, units, broken) =>
    `${farm}, ${day}:\n${trays} trays and ${units} eggs\nBroken: ${broken}\n\nShall I record it?`,

  mortalityFor: (farm, day) => `Deaths at ${farm}, ${day}.`,
  askCategory: 'Which birds?',
  category: { layer: 'Laying hens', chick: 'Chicks' },
  askDeaths: (category) => `How many ${category} died?`,
  atLeastOne: 'At least one bird is needed.',
  tooManyDeaths: (present, category) => `The farm only has ${present} ${category} today.`,
  askCause: 'What cause?',
  causesButton: 'Choose the cause',
  noCause: 'No cause',
  typeCause: 'Type the cause.',
  causeNotFound: (text) => `I cannot find “${text}” among your organisation’s causes.`,
  recapMortality: (farm, day, count, category, cause) =>
    `${farm}, ${day}:\n${count} ${category} died\nCause: ${cause ?? 'not given'}\n\nShall I record it?`,

  feedFor: (farm, day) => `Feed used at ${farm}, ${day}.`,
  noFeed: (farm) => `No feed is in stock at ${farm}: nothing can be used.`,
  askItem: 'Which feed?',
  itemsButton: 'Choose the feed',
  typeItem: 'Type the name of the feed.',
  itemNotFound: (text) => `I cannot find “${text}” among the feeds in stock.`,
  askQuantity: (unit, item, available) =>
    `How much (${unit}) of ${item} is used? ${available} ${unit} left.`,
  atLeastOneUnit: 'At least one unit is needed.',
  tooMuch: (available, unit, item) => `Only ${available} ${unit} of ${item} left.`,
  destination: { layer: 'laying hens', chick: 'chicks', shared: 'shared' },
  recapFeed: (farm, day, quantity, unit, item, destination) =>
    `${farm}, ${day}:\n${quantity} ${unit} of ${item} used\nFor: ${destination}\n\nShall I record it?`,

  confirm: 'Confirm',
  cancel: 'Cancel',
  cancelled: 'Cancelled, nothing was recorded. Write to me whenever you want to start again.',
  saved: (farm, day) => `Recorded: collection for ${farm}, ${day}.`,
  savedMortality: (farm, day) => `Recorded: deaths at ${farm}, ${day}.`,
  savedFeed: (farm, day) => `Recorded: feed used at ${farm}, ${day}.`,
  alreadySaved: (farm, day) =>
    `The collection for ${farm} on ${day} is already recorded. Nothing was recorded. To correct it, use the app.`,
  refused: (reason) => `Nothing was recorded: ${reason}`,
  failed: 'The entry could not be recorded. Nothing was written; try again in a moment.',
  roleRefused: 'your role does not allow this entry on this farm.',
  noRight:
    'Your role does not allow any entry by WhatsApp. Ask the supervisor to give you the Collection or the Stock block.',
  noFarm: 'No farm is assigned to you. Ask the supervisor to add you to one.',
  unsupported: 'I only read text and buttons. Reply with a number, or write “cancel”.',
  unknownNumber:
    'This number is not linked to any Wousson account. In the app, open Settings, Security tab, then “Enter by WhatsApp” to link it.',
  linked: 'Done: this number is linked to your Wousson account. Write to me to record an entry.',
  linkFailed: 'This code is not valid: it is wrong, expired or already used. Ask for a new one in the app.',
};

export function texts(locale: Locale): Texts {
  return locale === 'en' ? en : fr;
}
