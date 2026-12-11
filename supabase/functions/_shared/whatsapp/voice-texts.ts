// Les phrases de la saisie libre et vocale (ADR-056). En français seulement
// tant que l'analyseur ne comprend que le français.

import type { Category } from './conversation.ts';

const nf = new Intl.NumberFormat('fr-FR');
export const n = (x: number) => nf.format(x);

const plural = (count: number, one: string, many: string) => (count > 1 ? many : one);

export const voiceTexts = {
  heard: (source: 'voice' | 'text', transcript: string) =>
    source === 'voice' ? `J’ai entendu : « ${transcript} »` : `J’ai lu : « ${transcript} »`,
  willRecord: (farm: string, day: string) => `Je vais enregistrer pour ${farm}, le ${day} :`,
  lineEggs: (eggs: number) => `Œufs : ${n(eggs)}`,
  lineEggsAsTrays: (eggs: number, trays: number, units: number) =>
    units === 0
      ? `Œufs : ${n(eggs)} (${n(trays)} ${plural(trays, 'alvéole', 'alvéoles')})`
      : `Œufs : ${n(eggs)} (${n(trays)} ${plural(trays, 'alvéole', 'alvéoles')} et ${n(units)} à l’unité)`,
  lineBroken: (broken: number) => `Cassés : ${n(broken)}`,
  lineTrays: (trays: number) => `Alvéoles : ${n(trays)} (= ${n(trays * 30)} œufs)`,
  lineTotal: (total: number) => `Total : ${n(total)} œufs`,
  lineDeaths: (count: number, category: Category) =>
    `Mortalité : ${n(count)} ${category === 'chick' ? plural(count, 'poussin', 'poussins') : plural(count, 'pondeuse', 'pondeuses')}`,
  askConfirm: (source: 'voice' | 'text') =>
    source === 'voice'
      ? 'Répondez OUI pour enregistrer, NON pour annuler, ou renvoyez un vocal corrigé.'
      : 'Répondez OUI pour enregistrer, NON pour annuler, ou renvoyez la saisie corrigée.',
  nothingToRecord: 'Rien ne peut être enregistré tel quel. Renvoyez la saisie corrigée.',

  existing: (eggs: number) =>
    `Une collecte existe déjà : ${n(eggs)} œufs ; elle ne sera pas remplacée, corrigez-la dans l’application.`,
  brokenOverEggs: (broken: number, eggs: number) =>
    `Il y a plus de cassés (${n(broken)}) que d’œufs ramassés (${n(eggs)}) : la collecte ne peut pas s’enregistrer ainsi.`,
  brokenOnly: 'Des cassés seuls ne font pas une collecte : dites aussi combien d’œufs ont été ramassés.',
  tooManyDeaths: (present: number, category: Category) =>
    `La ferme ne compte que ${n(present)} ${category === 'chick' ? 'poussins' : 'pondeuses'} : la mortalité ne peut pas s’enregistrer ainsi.`,
  aboveAverage: (total: number, average: number) =>
    `Attention : ${n(total)} œufs, c’est plus du double de la moyenne des 7 derniers jours (${n(average)}). Vérifiez avant de répondre OUI.`,
  unitsOverTray: (units: number, total: number) =>
    `Attention : ${n(units)} œufs à l’unité en plus des alvéoles, soit ${n(total)} œufs en tout. Si ${n(units)} était le total, renvoyez la saisie sans les alvéoles.`,
  feedNotByVoice: 'L’aliment ne se saisit pas de cette façon : écrivez « bonjour » pour passer par le menu.',
  farmUnknownSingle: (name: string) => `Je ne trouve pas la ferme « ${name} » : j’ai pris votre ferme.`,

  saved: 'Saisie enregistrée ✅',
  savedCollection: (trays: number, units: number, total: number, broken: number) =>
    `Collecte : ${n(trays)} ${plural(trays, 'alvéole', 'alvéoles')} et ${n(units)} à l’unité, soit ${n(total)} œufs, dont ${n(broken)} ${plural(broken, 'cassé', 'cassés')}`,

  notUnderstood: (transcript: string) =>
    `Je n’ai pas compris de chiffres dans votre message. J’ai entendu : « ${transcript} ». Réessayez, par exemple : 240 œufs, 5 cassés.`,
  chooseFarm: (unknown?: string) =>
    unknown ? `Je ne trouve pas la ferme « ${unknown} ». Pour quelle ferme ?` : 'Pour quelle ferme ?',
  futureDate: 'Je ne peux pas enregistrer une date future. Renvoyez la saisie avec la bonne date.',
  invalidDate: 'Cette date n’existe pas. Renvoyez la saisie avec la bonne date.',
  expired: 'Cette saisie a expiré, renvoyez-la.',
  tooLong: 'Votre message est trop long, envoyez un vocal de moins d’une minute.',
  transcriptionFailed: 'Je n’ai pas réussi à écouter votre message. Réessayez ou envoyez la saisie par écrit.',
  quotaReached:
    'Vous avez envoyé 20 vocaux en 24 heures. Envoyez la saisie par écrit, ou réessayez plus tard.',
  voiceOff:
    'La saisie par message vocal n’est pas disponible pour l’instant. Écrivez la saisie, par exemple : 240 œufs, 5 cassés.',
  unsupportedAudio: 'Je n’arrive pas à lire ce fichier audio. Envoyez un message vocal enregistré dans WhatsApp.',
};
