/// Les messages que le serveur rédige lui-même, et leur traduction.
///
/// POURQUOI UN CATALOGUE ICI, ET PAS SUR LE SERVEUR (ADR-022). Les
/// fonctions PostgreSQL lèvent leurs refus en français, et ces phrases
/// s'affichent telles quelles : « dernier responsable actif : nommez-en un
/// autre », « période close ». Les réécrire dans chaque langue imposerait de
/// redéfinir chaque fonction dans une nouvelle migration. Le client les
/// reconnaît donc à leur texte, et les traduit.
///
/// `%` marque une valeur que le serveur insère ; elle passe telle quelle,
/// dans le même ordre, dans la traduction.
///
/// `server_messages_test.dart` lit les migrations et les Edge Functions, et
/// échoue si un message qu'elles peuvent renvoyer manque ici. Un message
/// nouveau exige donc sa traduction dans la même PR que sa migration.
library;

import '../i18n/l10n.dart';

class ServerMessage {
  const ServerMessage(this.fr, this.en);

  /// Le texte exact que le serveur envoie, `%` compris.
  final String fr;

  final String en;
}

const List<ServerMessage> serverMessages = <ServerMessage>[
  // --- PostgreSQL -------------------------------------------------------
  ServerMessage(
    '% ne règle pas en %. Aucun tarif n’est publié dans une devise qu’il accepte.',
    '% does not accept payments in %. No price is published in a currency it accepts.',
  ),
  ServerMessage(
    'abonnement échu : la saisie est suspendue, vos données restent consultables. Le responsable de l’organisation peut le renouveler',
    'subscription expired: data entry is suspended, your data stays available. The organisation’s supervisor can renew it',
  ),
  ServerMessage('adresse invalide', 'invalid address'),
  ServerMessage('aucun abonnement à résilier', 'no subscription to cancel'),
  ServerMessage('aucune alerte désignée', 'no alert selected'),
  ServerMessage('aucune organisation active', 'no active organisation'),
  ServerMessage('authentification requise', 'sign-in required'),
  ServerMessage(
    'ce compte appartient déjà à une autre organisation',
    'this account already belongs to another organisation',
  ),
  ServerMessage(
    'seul un membre actif relie un numéro WhatsApp',
    'only an active member links a WhatsApp number',
  ),
  ServerMessage(
    'ce geste n’appartient pas à votre rôle',
    'this action is not part of your role',
  ),
  ServerMessage(
    'ce paiement est ouvert chez le fournisseur : il ne peut pas être abandonné ici, reprenez-le ou laissez-le expirer',
    'this payment is open with the provider: it cannot be abandoned here, resume it or let it expire',
  ),
  ServerMessage(
    'ce règlement n’est plus annulable',
    'this payment can no longer be cancelled',
  ),
  ServerMessage(
    'Ce règlement porterait le total encaissé à % pour une vente de %',
    'This payment would bring the total collected to % for a sale of %',
  ),
  ServerMessage(
    'cette adresse est déjà membre de l’organisation',
    'this address is already a member of the organisation',
  ),
  ServerMessage(
    'cette adresse ne peut pas être invitée',
    'this address cannot be invited',
  ),
  ServerMessage(
    'cette alerte ne concerne pas votre rôle',
    'this alert does not concern your role',
  ),
  ServerMessage(
    'cette invitation ne concerne pas ce compte',
    'this invitation is not for this account',
  ),
  ServerMessage(
    'cette organisation doit conserver au moins un responsable actif',
    'this organisation must keep at least one active supervisor',
  ),
  ServerMessage(
    'Cette vente porte % déjà encaissé : contre-passer les règlements avant de la sortir des comptes',
    'This sale already has % collected: reverse the payments before removing it from the accounts',
  ),
  ServerMessage(
    'Cette vente tomberait à % alors que % a déjà été encaissé',
    'This sale would drop to % although % has already been collected',
  ),
  ServerMessage(
    'cinq justificatifs au plus par dépense : retirez-en un avant d’en joindre un autre',
    'five receipts at most per expense: remove one before attaching another',
  ),
  ServerMessage(
    'clôturez d’abord % : un mois antérieur porte des données et reste ouvert',
    'close % first: an earlier month has data and is still open',
  ),
  ServerMessage(
    'date future : le % n’a pas encore eu lieu',
    'future date: % has not happened yet',
  ),
  ServerMessage(
    'dernier responsable actif : demandez la suppression de l’organisation, ou nommez d’abord un autre responsable',
    'last active supervisor: request the deletion of the organisation, or appoint another supervisor first',
  ),
  ServerMessage(
    'dernier responsable actif : nommez-en un autre avant de le retirer',
    'last active supervisor: appoint another one before removing them',
  ),
  ServerMessage('droit insuffisant pour inviter', 'not allowed to invite'),
  ServerMessage('ferme hors de votre périmètre', 'farm outside your scope'),
  ServerMessage(
    'ferme inconnue dans cette organisation',
    'unknown farm in this organisation',
  ),
  ServerMessage('ferme introuvable', 'farm not found'),
  ServerMessage(
    'impossible de tirer une référence de paiement libre',
    'could not draw a free payment reference',
  ),
  ServerMessage('invitation déjà %', 'invitation already %'),
  ServerMessage('invitation expirée', 'invitation expired'),
  ServerMessage('invitation introuvable', 'invitation not found'),
  ServerMessage(
    'la demande de suppression ne se pose ni ne se retire à la main',
    'a deletion request cannot be set or removed by hand',
  ),
  ServerMessage(
    'la devise de l’organisation est % : rechargez l’application avant d’enregistrer ce montant',
    'the organisation’s currency is %: reload the app before recording this amount',
  ),
  ServerMessage(
    'la devise ne se change plus : des montants sont déjà enregistrés en %',
    'the currency can no longer change: amounts are already recorded in %',
  ),
  ServerMessage('arrivage introuvable', 'arrival not found'),
  ServerMessage('cet arrivage est annulé', 'this arrival is cancelled'),
  ServerMessage(
    'l’effectif des poussins passerait à % le %',
    'the chick count would fall to % on %',
  ),
  ServerMessage(
    'l’effectif des pondeuses passerait à % le %',
    'the layer count would fall to % on %',
  ),
  ServerMessage(
    'la mise en place ne s’annule pas : corrigez-la',
    'the initial placement cannot be cancelled: correct it instead',
  ),
  ServerMessage(
    'seul un arrivage se modifie ou s’annule',
    'only an arrival can be edited or cancelled',
  ),
  ServerMessage(
    'la ferme ne compte que % poussins disponibles à partir du %',
    'the farm only has % chicks available from %',
  ),
  ServerMessage(
    'la quantité mise en ponte doit être positive',
    'the quantity moved to laying must be positive',
  ),
  ServerMessage(
    'le délai d’annulation court encore : suppression possible à partir du %',
    'the cancellation period is still running: deletion possible from %',
  ),
  ServerMessage(
    'le mois % n’est pas révolu : il se clôture à partir du %',
    'month % is not over: it can be closed from %',
  ),
  ServerMessage(
    'le nom de l’organisation est obligatoire',
    'the organisation name is required',
  ),
  ServerMessage(
    'le nom saisi ne correspond pas à la ferme',
    'the name entered does not match the farm',
  ),
  ServerMessage(
    'le nom saisi ne correspond pas à l’organisation',
    'the name entered does not match the organisation',
  ),
  ServerMessage(
    'le numéro de bon est attribué par le serveur',
    'the note number is assigned by the server',
  ),
  ServerMessage(
    'le numéro de facture est attribué par le serveur',
    'the invoice number is assigned by the server',
  ),
  ServerMessage(
    'le numéro de reçu est attribué par le serveur',
    'the receipt number is assigned by the server',
  ),
  ServerMessage(
    'le numéro d’une pièce émise ne se modifie pas',
    'the number of an issued document cannot be changed',
  ),
  ServerMessage(
    'le responsable de cette organisation n’a pas demandé sa suppression',
    'the supervisor of this organisation has not requested its deletion',
  ),
  ServerMessage(
    'le rôle agent terrain n’existe plus',
    'the field agent role no longer exists',
  ),
  ServerMessage(
    'l’adresse de ce compte n’est pas confirmée',
    'this account’s address is not confirmed',
  ),
  ServerMessage('membre introuvable', 'member not found'),
  ServerMessage(
    'moyen de paiement indisponible : %',
    'payment method unavailable: %',
  ),
  ServerMessage(
    'Un abonnement est déjà en cours. Gérez-le depuis « Gérer mon abonnement ».',
    'A subscription is already running. Manage it from “Manage my subscription”.',
  ),
  ServerMessage(
    'Cet abonnement se résilie depuis « Gérer mon abonnement ».',
    'This subscription is cancelled from “Manage my subscription”.',
  ),
  ServerMessage(
    'Aucun abonnement en ligne à gérer.',
    'No online subscription to manage.',
  ),
  ServerMessage(
    'facture ou fin de période absente',
    'invoice or period end missing',
  ),
  ServerMessage(
    'statut d’abonnement inattendu : %',
    'unexpected subscription status: %',
  ),
  ServerMessage(
    'Le paiement par carte est momentanément indisponible. Réessayez plus tard.',
    'Card payment is temporarily unavailable. Try again later.',
  ),
  ServerMessage(
    'La page de paiement n’a pas pu être ouverte. Réessayez dans un instant.',
    'The payment page could not be opened. Try again in a moment.',
  ),
  ServerMessage('offre inconnue : %', 'unknown plan: %'),
  ServerMessage(
    'Wousson ne propose que l’abonnement mensuel.',
    'Wousson only offers the monthly subscription.',
  ),
  ServerMessage('organisation inconnue', 'unknown organisation'),
  ServerMessage('organisation introuvable', 'organisation not found'),
  ServerMessage('plan inconnu : %', 'unknown plan: %'),
  ServerMessage(
    'période close : % est clôturé pour cette ferme, plus aucune saisie ni correction n\'y entre',
    'period closed: % is closed for this farm, no more entries or corrections can go into it',
  ),
  ServerMessage('référence inconnue', 'unknown reference'),
  ServerMessage(
    'référence inconnue ou déjà réglée',
    'unknown or already paid reference',
  ),
  ServerMessage(
    'réservé au responsable de cette ferme',
    'reserved for this farm’s supervisor',
  ),
  ServerMessage(
    'réservé au responsable de l’organisation',
    'reserved for the organisation’s supervisor',
  ),
  ServerMessage('réservé à l’équipe Wousson', 'reserved for the Wousson team'),
  ServerMessage('conversation introuvable', 'conversation not found'),
  ServerMessage(
    'Trop de demandes pour cette adresse. Patientez quelques minutes, puis réessayez.',
    'Too many requests for this address. Wait a few minutes, then try again.',
  ),
  ServerMessage(
    'Ce lien a expiré ou a déjà servi. Connectez-vous : si votre adresse est déjà confirmée, vous entrerez. Sinon, inscrivez-vous de nouveau avec la même adresse, un nouveau lien partira.',
    'This link has expired or has already been used. Sign in: if your address is already confirmed, you will get in. Otherwise, sign up again with the same address and a new link will be sent.',
  ),
  ServerMessage(
    'Ce mot de passe est refusé. Choisissez-en un autre.',
    'This password is refused. Choose another one.',
  ),
  ServerMessage(
    'Le service d’inscription n’est pas configuré.',
    'The sign-up service is not configured.',
  ),
  ServerMessage(
    'Les conditions d’utilisation ont changé. Rechargez la page pour lire la nouvelle version.',
    'The terms of use have changed. Reload the page to read the new version.',
  ),
  ServerMessage(
    'L’inscription n’a pas pu aboutir. Réessayez.',
    'The sign-up could not be completed. Try again.',
  ),
  ServerMessage('Requête invalide.', 'Invalid request.'),
  ServerMessage(
    'Trop de demandes en peu de temps. Réessayez dans une heure.',
    'Too many requests in a short time. Try again in an hour.',
  ),
  ServerMessage(
    'acceptez d’abord les conditions d’utilisation',
    'first accept the terms of use',
  ),
  ServerMessage(
    'ce compte appartient déjà à une organisation',
    'this account already belongs to an organisation',
  ),
  ServerMessage(
    'identifiant d’opération manquant',
    'missing operation identifier',
  ),
  ServerMessage(
    'le nom de la ferme est obligatoire',
    'the farm name is required',
  ),
  ServerMessage(
    'un compte de l’équipe Wousson ne crée pas d’organisation cliente',
    'a Wousson team account does not create a customer organisation',
  ),
  ServerMessage(
    'ferme de destination inconnue dans votre organisation',
    'destination farm unknown in your organisation',
  ),
  ServerMessage(
    'ferme d’origine hors de votre périmètre',
    'origin farm outside your scope',
  ),
  ServerMessage(
    'la ferme d’origine ne compte que % bêtes de cette catégorie',
    'the origin farm only has % birds in this category',
  ),
  ServerMessage(
    'la quantité transférée doit être positive',
    'the transferred quantity must be positive',
  ),
  ServerMessage(
    'une ferme ne se transfère pas à elle-même',
    'a farm cannot transfer to itself',
  ),
  ServerMessage(
    'seul un responsable attribue les blocs de gestes',
    'only a supervisor assigns task groups',
  ),
  ServerMessage('précisez les blocs de gestes', 'specify the task groups'),
  ServerMessage(
    'ce compte n’est pas membre de votre organisation',
    'this account is not a member of your organisation',
  ),
  ServerMessage(
    'réservé à l’équipe plateforme',
    'reserved for the platform team',
  ),
  ServerMessage(
    'disposition de l’accueil invalide',
    'invalid home page layout',
  ),
  ServerMessage('statut d’échec inattendu : %', 'unexpected failure status: %'),
  ServerMessage(
    'Stock insuffisant : % disponible, % demandé',
    'Insufficient stock: % available, % requested',
  ),
  ServerMessage(
    'un compte de l’équipe ne se ferme pas depuis l’application',
    'a team account cannot be closed from the app',
  ),
  ServerMessage(
    'un compte de l’équipe Wousson n’appartient à aucune organisation',
    'a Wousson team account does not belong to any organisation',
  ),
  ServerMessage(
    'un gestionnaire doit être rattaché à une ferme',
    'a farm manager must be attached to a farm',
  ),
  ServerMessage(
    'un responsable couvre toute l’organisation, pas une ferme',
    'a supervisor covers the whole organisation, not one farm',
  ),
  ServerMessage(
    'vous ne pouvez pas modifier votre propre rôle',
    'you cannot change your own role',
  ),
  ServerMessage(
    'vous ne pouvez pas retirer votre propre accès',
    'you cannot remove your own access',
  ),
  ServerMessage(
    'vous ne pouvez pas vous retirer vous-même',
    'you cannot remove yourself',
  ),

  // --- Edge Functions ---------------------------------------------------
  ServerMessage(
    'Adresse et mot de passe actuel sont obligatoires.',
    'Address and current password are required.',
  ),
  ServerMessage(
    'Adresse et role sont obligatoires.',
    'Address and role are required.',
  ),
  ServerMessage('Adresse invalide.', 'Invalid address.'),
  ServerMessage('Authentification requise.', 'Sign-in required.'),
  ServerMessage(
    'Ce lien a expire ou a deja servi. Demandez-en un nouveau.',
    'This link has expired or has already been used. Request a new one.',
  ),
  ServerMessage(
    'Ce lien a expire ou a deja servi. Refaites la demande.',
    'This link has expired or has already been used. Make the request again.',
  ),
  ServerMessage(
    'Cette adresse est deja membre de votre organisation.',
    'This address is already a member of your organisation.',
  ),
  ServerMessage(
    'Cette adresse est deja utilisee par un autre compte.',
    'This address is already used by another account.',
  ),
  ServerMessage(
    'Indiquez un moyen de paiement et une offre.',
    'Choose a payment method and a plan.',
  ),
  ServerMessage('Jeton absent.', 'Missing token.'),
  ServerMessage(
    'Le mot de passe actuel ne correspond pas.',
    'The current password does not match.',
  ),
  ServerMessage(
    'Le paiement n a pas pu etre prepare.',
    'The payment could not be prepared.',
  ),
  ServerMessage(
    'Le service de reinitialisation n est pas configure.',
    'The reset service is not configured.',
  ),
  ServerMessage(
    'Le service de reinitialisation n est pas configure. Variables absentes : %.',
    'The reset service is not configured. Missing variables: %.',
  ),
  ServerMessage('Methode non supportee.', 'Method not supported.'),
  ServerMessage('Requete invalide.', 'Invalid request.'),
  ServerMessage(
    'Session expiree. Reconnectez-vous.',
    'Session expired. Sign in again.',
  ),
  ServerMessage('Session requise.', 'Session required.'),
  ServerMessage(
    'Trop de demandes en peu de temps. Reessayez dans une heure.',
    'Too many requests in a short time. Try again in an hour.',
  ),
  ServerMessage(
    'Trop de tentatives en peu de temps. Reessayez dans un moment.',
    'Too many attempts in a short time. Try again in a moment.',
  ),

  // --- Achats d'aliment et mouvements de stock (ADR-036) -----------------
  ServerMessage(
    'Ce mouvement est annulé : il ne se corrige plus',
    'This movement is cancelled: it can no longer be corrected',
  ),
  ServerMessage(
    'Ce mouvement est déjà annulé',
    'This movement is already cancelled',
  ),
  ServerMessage(
    'Ce mouvement vient d’une dépense : le corriger ou l’annuler depuis Dépenses',
    'This movement comes from an expense: correct or cancel it from Expenses',
  ),
  ServerMessage(
    'Cet article a déjà un stock : enregistrer une correction en hausse',
    'This item already has stock: record an upward correction',
  ),
  ServerMessage(
    'cette dépense a fait entrer de l’aliment en stock : la corriger ou l’annuler depuis sa feuille',
    'this expense brought feed into stock: correct or cancel it from its form',
  ),
  ServerMessage(
    'Cette dépense est déjà annulée',
    'This expense is already cancelled',
  ),
  ServerMessage(
    'Cette dépense n’a pas fait entrer d’aliment en stock',
    'This expense did not bring any feed into stock',
  ),
  ServerMessage(
    'Choisir un article d’aliment de cette ferme',
    'Choose a feed item from this farm',
  ),
  ServerMessage(
    'Conversion impossible : % ne se convertit pas en %',
    'Conversion impossible: % cannot be converted into %',
  ),
  ServerMessage(
    'Corriger le mouvement d’origine, pas sa correction',
    'Correct the original movement, not its correction',
  ),
  ServerMessage('Dépense introuvable', 'Expense not found'),
  ServerMessage(
    'La quantité achetée doit être positive',
    'The purchased quantity must be positive',
  ),
  ServerMessage(
    'La quantité corrigée doit être positive : pour l’effacer, annuler le mouvement',
    'The corrected quantity must be positive: to remove it, cancel the movement',
  ),
  ServerMessage('Mouvement introuvable', 'Movement not found'),
  // --- Annuler une vente (ADR-059) ----------------------------------------
  ServerMessage('Vente introuvable', 'Sale not found'),
  ServerMessage(
    'Cette vente est contre-passée : elle ne s’annule plus',
    'This sale has been reversed: it can no longer be cancelled',
  ),
  ServerMessage(
    'Un achat d’aliment s’enregistre dans Dépenses',
    'A feed purchase is recorded in Expenses',
  ),
  ServerMessage(
    'un achat d’aliment s’enregistre par la feuille Dépense',
    'a feed purchase is recorded through the expense form',
  ),
  ServerMessage(
    'Un article porte déjà ce nom dans cette ferme',
    'An item already has this name on this farm',
  ),
  ServerMessage(
    'Une correction ou une annulation passe par la fiche du mouvement',
    'A correction or cancellation goes through the movement details',
  ),
  ServerMessage(
    'Une dépense annulée ne se corrige plus',
    'A cancelled expense can no longer be corrected',
  ),
  ServerMessage(
    'une dépense existante ne devient pas un achat d’aliment',
    'an existing expense does not become a feed purchase',
  ),
  ServerMessage(
    'Une dépense porte un montant strictement positif',
    'An expense carries a strictly positive amount',
  ),
  ServerMessage('Une justification est obligatoire', 'A reason is required'),

  // --- Retours de l'essai du 18 novembre 2026 ---------------------------
  ServerMessage('votre nom est obligatoire', 'your name is required'),
  ServerMessage(
    'Stock d’œufs insuffisant : % œufs disponibles le %, la vente en demande %',
    'Not enough eggs: % eggs available on %, the sale requires %',
  ),
  ServerMessage('ferme inaccessible', 'farm not accessible'),
  ServerMessage(
    'seul le responsable ouvre une ferme',
    'only the farm owner can open a farm',
  ),
  ServerMessage(
    'une ferme porte déjà ce nom dans votre organisation',
    'a farm already has this name in your organisation',
  ),
  ServerMessage(
    'seul le responsable tient la fiche de l’entreprise',
    'only the farm owner can edit the company details',
  ),
  ServerMessage(
    'une mention dépasse la longueur permise',
    'one of the details is too long',
  ),
  ServerMessage(
    'ce numéro de téléphone n’est pas valide',
    'this phone number is not valid',
  ),
  ServerMessage(
    'cette adresse électronique n’est pas valide',
    'this email address is not valid',
  ),

  // --- Notifications, rédigées par `app.refresh_notifications` -----------
  ServerMessage('Stock bas : %', 'Low stock: %'),
  ServerMessage(
    'Il reste % % sur un seuil de % % à %.',
    '% % left, against a threshold of % % at %.',
  ),
  ServerMessage('Créance en retard : %', 'Overdue receivable: %'),
  ServerMessage(
    '% % restent dus depuis la vente du %.',
    '% % still owed since the sale of %.',
  ),
  ServerMessage('Collecte non saisie à %', 'Collection not entered at %'),
  ServerMessage(
    'Aucune collecte n’a été enregistrée pour la journée du %.',
    'No collection has been recorded for %.',
  ),
  // Le carnet des partenaires (ADR-049).
  ServerMessage(
    'Une vente à crédit nomme son client : choisissez ou créez sa fiche',
    'A credit sale names its customer: choose or create their contact',
  ),
  ServerMessage(
    'Cette fiche n’appartient pas à votre organisation',
    'This contact does not belong to your organisation',
  ),
  ServerMessage(
    'seul le responsable archive une fiche',
    'only the supervisor archives a contact',
  ),
  ServerMessage(
    'seul le responsable fusionne deux fiches de son organisation',
    'only the supervisor merges two contacts of their organisation',
  ),
  ServerMessage(
    'ajoutez un numéro à la fiche pour relancer ce client',
    'add a number to the contact card to remind this customer',
  ),
  ServerMessage(
    'ce client ne doit rien dans vos fermes',
    'this customer owes nothing on your farms',
  ),
  ServerMessage(
    'les ventes de ce client sont dans plusieurs devises',
    'this customer’s sales are in several currencies',
  ),
  ServerMessage(
    'une fiche ne se fusionne pas avec elle-même',
    'a contact cannot be merged with itself',
  ),
  ServerMessage(
    'Un règlement n’est jamais négatif',
    'A payment is never negative',
  ),
];

/// Le motif d'un message : `%` devient une capture, le reste se compare au
/// caractère près.
final List<(RegExp, ServerMessage)> _patterns = <(RegExp, ServerMessage)>[
  for (final entry in serverMessages)
    (
      RegExp(
        '^${entry.fr.split('%').map(RegExp.escape).join('(.+?)')}\$',
        dotAll: true,
      ),
      entry,
    ),
];

/// Le message du serveur dans la langue de l'interface.
///
/// En français, il passe tel quel. Dans une autre langue, il est reconnu et
/// traduit, ses valeurs reportées dans le même ordre. UN MESSAGE INCONNU NE
/// PASSE JAMAIS EN FRANÇAIS à un lecteur anglophone : il devient une phrase
/// générique, et le texte d'origine reste dans le détail technique.
String translateServerMessage(String message, AppLocalizations l) {
  if (l.localeName.startsWith('fr')) return message;

  for (final (pattern, entry) in _patterns) {
    final match = pattern.firstMatch(message.trim());
    if (match == null) continue;
    var i = 0;
    return entry.en.replaceAllMapped('%', (_) => match.group(++i) ?? '');
  }
  return l.errorServerGeneric;
}
