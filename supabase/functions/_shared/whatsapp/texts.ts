// Les phrases de WhatsApp, dans la langue du compte (ADR-022).

export type Locale = 'fr' | 'en';

const fr = {
  welcome: 'Bonjour ! Saisissons la collecte du jour.',
  chooseFarm: 'Pour quelle ferme ?',
  farmsButton: 'Choisir la ferme',
  collectionFor: (farm: string, day: string) => `Collecte de ${farm}, ${day}.`,
  askTrays: 'Combien d’alvéoles pleines (30 œufs) ?',
  askUnits: 'Et combien d’œufs à l’unité, hors alvéoles ?',
  askBroken: 'Combien d’œufs cassés ?',
  askDirty: 'Combien d’œufs sales ?',
  none: 'Aucun',
  notANumber: 'Je n’ai pas compris ce nombre.',
  emptyCollection: 'Une collecte sans aucun œuf ne s’enregistre pas.',
  recap: (farm: string, day: string, trays: number, units: number, broken: number, dirty: number) =>
    `${farm}, ${day} :\n${trays} alvéoles et ${units} œufs\nCassés : ${broken}, sales : ${dirty}\n\nJ’enregistre ?`,
  confirm: 'Confirmer',
  cancel: 'Annuler',
  cancelled: 'C’est annulé, rien n’a été enregistré. Écrivez-moi quand vous voulez recommencer.',
  saved: (farm: string, day: string) => `Enregistré : collecte de ${farm}, ${day}.`,
  alreadySaved: (farm: string, day: string) =>
    `La collecte de ${farm} pour le ${day} est déjà saisie. Rien n’a été enregistré. Pour la corriger, passez par l’application.`,
  refused: (reason: string) => `Rien n’a été enregistré : ${reason}`,
  failed: 'La saisie n’a pas pu être enregistrée. Rien n’a été écrit ; réessayez dans un instant.',
  roleRefused: 'votre rôle ne permet pas cette saisie sur cette ferme.',
  noRight: 'Votre rôle ne permet pas de saisir la collecte. Demandez au responsable de vous confier le bloc Collecte.',
  noFarm: 'Aucune ferme ne vous est rattachée. Demandez au responsable de vous y ajouter.',
  unsupported: 'Je ne lis que le texte et les boutons. Répondez par un nombre, ou écrivez « annuler ».',
  unknownNumber:
    'Ce numéro n’est relié à aucun compte Wousson. Dans l’application, ouvrez Paramètres, onglet Sécurité, puis « Saisir par WhatsApp » pour le relier.',
  linked: 'C’est fait : ce numéro est relié à votre compte Wousson. Écrivez-moi pour saisir la collecte.',
  linkFailed:
    'Ce code ne vaut rien : il est faux, expiré ou déjà utilisé. Demandez-en un nouveau dans l’application.',
};

type Texts = typeof fr;

const en: Texts = {
  welcome: 'Hello! Let’s record today’s collection.',
  chooseFarm: 'Which farm?',
  farmsButton: 'Choose the farm',
  collectionFor: (farm, day) => `Collection for ${farm}, ${day}.`,
  askTrays: 'How many full trays (30 eggs)?',
  askUnits: 'And how many loose eggs, outside trays?',
  askBroken: 'How many broken eggs?',
  askDirty: 'How many dirty eggs?',
  none: 'None',
  notANumber: 'I did not understand that number.',
  emptyCollection: 'A collection without any egg is not recorded.',
  recap: (farm, day, trays, units, broken, dirty) =>
    `${farm}, ${day}:\n${trays} trays and ${units} eggs\nBroken: ${broken}, dirty: ${dirty}\n\nShall I record it?`,
  confirm: 'Confirm',
  cancel: 'Cancel',
  cancelled: 'Cancelled, nothing was recorded. Write to me whenever you want to start again.',
  saved: (farm, day) => `Recorded: collection for ${farm}, ${day}.`,
  alreadySaved: (farm, day) =>
    `The collection for ${farm} on ${day} is already recorded. Nothing was recorded. To correct it, use the app.`,
  refused: (reason) => `Nothing was recorded: ${reason}`,
  failed: 'The entry could not be recorded. Nothing was written; try again in a moment.',
  roleRefused: 'your role does not allow this entry on this farm.',
  noRight: 'Your role does not allow recording the collection. Ask the supervisor to give you the Collection block.',
  noFarm: 'No farm is assigned to you. Ask the supervisor to add you to one.',
  unsupported: 'I only read text and buttons. Reply with a number, or write “cancel”.',
  unknownNumber:
    'This number is not linked to any Wousson account. In the app, open Settings, Security tab, then “Enter by WhatsApp” to link it.',
  linked: 'Done: this number is linked to your Wousson account. Write to me to record the collection.',
  linkFailed: 'This code is not valid: it is wrong, expired or already used. Ask for a new one in the app.',
};

export function texts(locale: Locale): Texts {
  return locale === 'en' ? en : fr;
}
