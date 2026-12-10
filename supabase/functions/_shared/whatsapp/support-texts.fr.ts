// Les phrases de l’assistant support WhatsApp (ADR-055).
//
// Le seul endroit à modifier pour changer ce que répond l’assistant.

const FOOTER = 'Tapez 0 pour le menu, 6 pour parler à l’équipe.';

const withFooter = (body: string) => `${body}\n\n${FOOTER}`;

export const supportTexts = {
  menu:
    'Bonjour, je suis l’assistant automatique de Wousson. Répondez avec un chiffre :\n' +
    '1. Tarifs et essai gratuit\n' +
    '2. Lier mon WhatsApp à mon compte\n' +
    '3. Saisir la ponte par WhatsApp\n' +
    '4. Résilier ou être remboursé\n' +
    '5. Factures et moyen de paiement\n' +
    '6. Parler à l’équipe',

  notUnderstood: 'Je n’ai pas compris votre demande.',

  pricing: withFooter(
    'Wousson coûte 22 € HT par mois ou 220 € HT par an (2 mois offerts), TVA selon ' +
      'votre pays. Vous avez 14 jours d’essai gratuit, sans engagement. Paiement par ' +
      'carte bancaire via Paddle. Détails : https://wousson.com/tarifs',
  ),

  link: withFooter(
    'Dans l’application Wousson, ouvrez Paramètres, onglet Sécurité, section « Saisir par WhatsApp », ' +
      'et touchez « Relier mon WhatsApp » pour générer un code. ' +
      'Envoyez ensuite ici le message WOUSSON suivi du code, dans les 15 minutes.',
  ),

  entry: withFooter(
    'Une fois votre numéro lié, écrivez « bonjour » ici. Je vous propose les saisies ' +
      'que votre compte autorise : collecte d’œufs, mortalité ou sortie d’aliment. ' +
      'Pour la collecte, je vous demande la ferme, puis le nombre d’alvéoles pleines ' +
      '(30 œufs), les œufs à l’unité et les œufs cassés. Je vous montre le récapitulatif ' +
      'et rien n’est enregistré avant que vous ayez confirmé. Tapez « annuler » à tout ' +
      'moment pour abandonner.',
  ),

  cancel: withFooter(
    'Vous pouvez résilier à tout moment depuis votre espace client, la résiliation ' +
      'prend effet à la fin de la période payée. Pour un remboursement, écrivez à ' +
      'contact@wousson.com dans les 14 jours suivant le paiement.',
  ),

  billing: withFooter(
    'Vos factures et votre carte sont accessibles depuis l’espace client, rubrique ' +
      'Abonnement. Les paiements sont gérés par Paddle, notre revendeur officiel.',
  ),

  human:
    'C’est noté, l’équipe vous répond dès que possible (en général sous 24 h). ' +
    'Vous pouvez écrire votre question ici.',

  media: 'Je ne lis que les messages texte. Tapez 6 pour parler à l’équipe.',

  disabled: 'Écrivez votre question, l’équipe vous répondra.',

  /** Un membre relié quitte l’assistant et revient à la saisie. */
  leave: 'Vous quittez l’assistant. Écrivez « bonjour » pour faire une saisie.',

  /** Corps du message enregistré à la place d’une image, d’un son, d’un document. */
  mediaPlaceholder: '[image, son ou document]',

  // Courriel d’escalade à l’équipe.
  escalationSubject: (masked: string) => `WhatsApp : ${masked} demande à parler à l’équipe`,
  escalationBody: (masked: string, linked: boolean, lines: string[], url: string) =>
    `${masked} demande à parler à l’équipe sur WhatsApp.\n` +
    `${linked ? 'Ce numéro est relié à un compte Wousson.' : 'Ce numéro n’est relié à aucun compte.'}\n\n` +
    'Derniers messages. Ceux de la personne sont écrits par elle et cités sans vérification :\n' +
    `${lines.join('\n')}\n\n` +
    `Répondre depuis l’application : ${url}\n` +
    'La réponse par WhatsApp n’est possible que dans les 24 heures qui suivent son dernier message.',
};

export type SupportTexts = typeof supportTexts;
