// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get settingsTabLanguage => 'Langue';

  @override
  String get languageTitle => 'Langue de l’application';

  @override
  String get languageNotSaved =>
      'La langue a changé sur cet appareil, mais votre compte ne l’a pas enregistrée. Vérifiez votre connexion, puis choisissez-la de nouveau.';

  @override
  String get languageMenuTooltip => 'Changer de langue';

  @override
  String get settingsTabProfile => 'Mon profil';

  @override
  String get settingsTabSecurity => 'Sécurité';

  @override
  String get settingsTabNotifications => 'Notifications';

  @override
  String get settingsTabOperations => 'Exploitation';

  @override
  String get settingsTabBilling => 'Abonnement';

  @override
  String get emailLabel => 'Adresse e-mail';

  @override
  String get emailRequired => 'Saisissez votre adresse.';

  @override
  String get emailInvalid => 'Cette adresse ne semble pas valide.';

  @override
  String get passwordLabel => 'Mot de passe';

  @override
  String get passwordRequired => 'Saisissez votre mot de passe.';

  @override
  String get passwordShow => 'Afficher';

  @override
  String get passwordHide => 'Masquer';

  @override
  String get cancel => 'Annuler';

  @override
  String get serverUnreachable =>
      'Serveur injoignable. Vérifiez votre connexion et réessayez.';

  @override
  String get signInButton => 'Se connecter';

  @override
  String get signInRejected => 'Adresse ou mot de passe incorrect.';

  @override
  String signInFailed(String reason) {
    return 'Connexion impossible. $reason';
  }

  @override
  String get signInLinkUnusable => 'Lien inutilisable';

  @override
  String get signInForgotPassword => 'Mot de passe oublié ?';

  @override
  String get resetTitle => 'Mot de passe oublié';

  @override
  String get resetIntro =>
      'Saisissez l’adresse de votre compte. Vous recevrez un lien pour choisir un nouveau mot de passe.';

  @override
  String get resetSend => 'Envoyer le lien';

  @override
  String get resetSentTitle => 'Vérifiez vos courriels';

  @override
  String resetSentMessage(String email) {
    return 'Si un compte existe pour $email, un lien vient d’y être envoyé. Il expire au bout d’une heure.';
  }

  @override
  String get resetSentDelay =>
      'Le courriel peut mettre quelques minutes à arriver, et finir dans les indésirables.';

  @override
  String get resetDone => 'Terminer';

  @override
  String get navAccount => 'Compte';

  @override
  String get navCollection => 'Collecte';

  @override
  String get navStock => 'Stocks';

  @override
  String get navSales => 'Ventes';

  @override
  String get navExpenses => 'Dépenses';

  @override
  String get navFlock => 'Effectif';

  @override
  String get navFinances => 'Finances';

  @override
  String get navFarm => 'Ferme';

  @override
  String get navOrganisation => 'Organisation';

  @override
  String get navHome => 'Accueil';

  @override
  String get navFeedStock => 'Stock d’aliment';

  @override
  String get navMoney => 'Argent';

  @override
  String homeLayingRateOn(String day) {
    return 'Taux de ponte, $day';
  }

  @override
  String get homeNoLayingYet => 'Aucune collecte sur les sept derniers jours.';

  @override
  String get homeEggsToday => 'Œufs du jour';

  @override
  String homeTraysAndUnits(String trays, String units) {
    return '$trays alvéoles et $units œufs';
  }

  @override
  String homeLayersAndChicks(String layers, String chicks) {
    return '$layers pondeuses, $chicks poussins';
  }

  @override
  String get homeToWatch => 'À surveiller';

  @override
  String get homeNothingToWatch => 'Rien à signaler pour le moment.';

  @override
  String get homeSeeAlerts => 'Toutes les alertes';

  @override
  String get homeUnreadable => 'Lecture impossible';

  @override
  String get feedStockEmpty => 'Aucun aliment n’est déclaré pour cette ferme.';

  @override
  String get feedStockNoRation =>
      'Ration non déclarée : autonomie non calculée';

  @override
  String get moneyCostPerTray => 'Coût d’une alvéole';

  @override
  String get moneyCostPerTrayHint =>
      'Dépenses des pondeuses et dépenses communes de la période, rapportées aux alvéoles produites.';

  @override
  String get navProduction => 'Production';

  @override
  String get navCustomers => 'Clients';

  @override
  String get navCustomer => 'Client';

  @override
  String get navFarms => 'Fermes';

  @override
  String get navSupport => 'Support';

  @override
  String get navPayment => 'Paiement';

  @override
  String get navSettings => 'Paramètres';

  @override
  String get navHelpCentre => 'Centre d’aide';

  @override
  String get navUserGuide => 'Guide d’utilisation';

  @override
  String get navAboutWousson => 'À propos de Wousson';

  @override
  String get navContact => 'Contact';

  @override
  String get navLegalNotice => 'Mentions légales';

  @override
  String get navPrivacy => 'Confidentialité';

  @override
  String get navTermsShort => 'Conditions générales';

  @override
  String get navLivestock => 'Cheptel';

  @override
  String get navArrivals => 'Arrivages';

  @override
  String get navMovements => 'Mouvements';

  @override
  String get navLaying => 'Ponte';

  @override
  String get navCollections => 'Collectes';

  @override
  String get navHistory => 'Historique';

  @override
  String get navDeaths => 'Mortalités';

  @override
  String get navMortality => 'Mortalité';

  @override
  String get navOverview => 'Vue d’ensemble';

  @override
  String get navReceivables => 'Créances';

  @override
  String get navMargins => 'Marges';

  @override
  String get navMonthlyReport => 'Bilan mensuel';

  @override
  String get navUsers => 'Utilisateurs';

  @override
  String get navPlatform => 'Plateforme';

  @override
  String get navSubscription => 'Abonnement';

  @override
  String get navAlerts => 'Alertes';

  @override
  String get navMyProfile => 'Mon profil';

  @override
  String get navHelpAndSupport => 'Aide et support';

  @override
  String get navPrivacyPolicy => 'Politique de confidentialité';

  @override
  String get navTermsOfUse => 'Conditions d’utilisation';

  @override
  String get navSignOut => 'Déconnexion';

  @override
  String get navSignOutFailed => 'La déconnexion a échoué.';

  @override
  String get navExpandMenu => 'Déployer le menu';

  @override
  String get navCollapseMenu => 'Réduire le menu';

  @override
  String get navContactWousson => 'Contacter Wousson';

  @override
  String get commonRetry => 'Réessayer';

  @override
  String get commonLoading => 'Chargement';

  @override
  String get commonClose => 'Fermer';

  @override
  String get commonDecrease => 'Diminuer';

  @override
  String get commonIncrease => 'Augmenter';

  @override
  String commonCounterAtMost(int maximum) {
    return 'Ramené à $maximum, le maximum possible ici.';
  }

  @override
  String commonCounterAtLeast(int minimum) {
    return 'Ramené à $minimum, le minimum possible ici.';
  }

  @override
  String commonPercent(int value) {
    return '$value %';
  }

  @override
  String get commonSignOut => 'Se déconnecter';

  @override
  String get routerUnknownTitle => 'Adresse inconnue';

  @override
  String get routerUnknownDescription =>
      'Cette adresse ne correspond à aucune page de Wousson. Le lien est peut-être incomplet.';

  @override
  String get routerUnknownAction => 'Aller à la connexion';

  @override
  String get routerNoAccessTitle => 'Aucun accès';

  @override
  String get routerNoAccessDescription =>
      'Votre compte existe mais n’est rattaché à aucune ferme active. Contactez le responsable de votre organisation.';

  @override
  String get errorOfflineTitle => 'Serveur injoignable';

  @override
  String get errorOfflineDescription =>
      'L’application a besoin du réseau pour enregistrer. Vérifiez votre connexion, puis réessayez sans quitter cet écran.';

  @override
  String get errorTechnicalDetail => 'Détail technique';

  @override
  String errorServiceNoResponse(String action) {
    return '$action Le service n’a pas répondu.';
  }

  @override
  String errorFileNotProcessed(String action) {
    return '$action Le fichier n’a pas pu être traité.';
  }

  @override
  String errorNetwork(String action) {
    return '$action Le serveur n’est pas joignable. Vérifiez votre connexion, puis réessayez.';
  }

  @override
  String errorUnexpected(String action) {
    return '$action Réessayez ; si cela se reproduit, signalez-le à Wousson.';
  }

  @override
  String get errorForbidden =>
      'Vous n’avez pas le droit d’effectuer cette opération.';

  @override
  String errorConflict(String action) {
    return '$action Cet enregistrement existe déjà.';
  }

  @override
  String errorMissing(String action) {
    return '$action L’élément visé n’existe pas, ou il est encore rattaché à autre chose.';
  }

  @override
  String errorValidation(String action) {
    return '$action Une valeur saisie ne convient pas.';
  }

  @override
  String errorBusinessRule(String action) {
    return '$action Une règle de gestion s’y oppose.';
  }

  @override
  String get siteLinkNotOpened => 'Page non ouverte';

  @override
  String get siteNotConfigured =>
      'L’adresse du site Wousson n’est pas configurée dans cette installation. Signalez-le au responsable de votre organisation.';

  @override
  String siteBrowserNotOpenedAt(String address) {
    return 'Le navigateur ne s’est pas ouvert. La page reste accessible à l’adresse $address';
  }

  @override
  String get siteBrowserNotOpened =>
      'Le navigateur ne s’est pas ouvert. Réessayez.';

  @override
  String get unitTray => 'Alvéole';

  @override
  String get unitTrayPlural => 'Alvéoles';

  @override
  String get unitPiece => 'Unité';

  @override
  String get unitPiecePlural => 'Unités';

  @override
  String get unitHen => 'Poule';

  @override
  String get unitHenPlural => 'Poules';

  @override
  String get unitBag => 'Sac';

  @override
  String get unitBagPlural => 'Sacs';

  @override
  String get unitKilogram => 'Kilogramme (kg)';

  @override
  String get unitKilogramPlural => 'kg';

  @override
  String get unitTonne => 'Tonne';

  @override
  String get unitTonnePlural => 'Tonnes';

  @override
  String get unitLitre => 'Litre';

  @override
  String get unitLitrePlural => 'Litres';

  @override
  String get unitDose => 'Dose';

  @override
  String get unitDosePlural => 'Doses';

  @override
  String get unitFieldLabel => 'Unité';

  @override
  String get authLinkExpired =>
      'Ce lien a expiré ou a déjà servi. Demandez-en un nouveau ci-dessous.';

  @override
  String get authLinkInvalid =>
      'Ce lien n’est plus valable. Demandez-en un nouveau ci-dessous.';

  @override
  String get authLinkUnusable =>
      'Ce lien n’a pas pu être utilisé. Demandez-en un nouveau ci-dessous.';

  @override
  String get authSignInFailedAction => 'La connexion a échoué.';

  @override
  String get authRequestNotSentAction =>
      'La demande n’a pas pu être transmise.';

  @override
  String get authTooManyRequests =>
      'Trop de demandes en peu de temps. Réessayez dans une heure.';

  @override
  String get authAddressInvalid => 'Cette adresse ne semble pas valide.';

  @override
  String get authRequestNotSentLater =>
      'La demande n’a pas pu être transmise. Réessayez dans un moment.';

  @override
  String get authPasswordRefused =>
      'Ce mot de passe est refusé. Choisissez-en un autre.';

  @override
  String get authPasswordNotChanged =>
      'Le mot de passe n’a pas pu être changé. Réessayez.';

  @override
  String get authPasswordNotChangedAction =>
      'Le mot de passe n’a pas pu être changé.';

  @override
  String get authEmailInvalid =>
      'Cette adresse n’est pas une adresse de courriel valide.';

  @override
  String get authEmailSame => 'C’est déjà votre adresse de connexion.';

  @override
  String get authEmailTaken =>
      'Cette adresse est déjà utilisée par un autre compte.';

  @override
  String get authTooManyEmails =>
      'Trop d’envois en peu de temps. Réessayez dans une heure.';

  @override
  String get authTooManyAttempts =>
      'Trop de tentatives en peu de temps. Réessayez dans un moment.';

  @override
  String get authSessionExpired =>
      'Votre session a expiré. Reconnectez-vous, puis recommencez.';

  @override
  String get authRequestNotSent =>
      'La demande n’a pas pu être transmise. Réessayez.';

  @override
  String get authChangeNotConfirmedAction =>
      'Le changement n’a pas pu être confirmé.';

  @override
  String get authChangeNotConfirmed =>
      'Le changement n’a pas pu être confirmé. Réessayez.';

  @override
  String get commonContinue => 'Continuer';

  @override
  String get commonSave => 'Enregistrer';

  @override
  String get commonConfirm => 'Confirmer';

  @override
  String get authBackToSignIn => 'Retour à la connexion';

  @override
  String get authInvalidLinkTitle => 'Lien invalide';

  @override
  String get emailChangeConfirming => 'Confirmation en cours';

  @override
  String get emailChangeDoneTitle => 'Adresse de connexion changée';

  @override
  String get emailChangeDoneNoEmail =>
      'Votre compte utilise désormais votre nouvelle adresse. Vos données, votre rôle et vos accès sont inchangés.';

  @override
  String emailChangeDoneWithEmail(String email) {
    return 'Vous vous connectez désormais avec $email. Vos données, votre rôle et vos accès sont inchangés.';
  }

  @override
  String get emailChangeHalfTitle => 'Encore un lien à ouvrir';

  @override
  String get emailChangeHalfMessage =>
      'Cette moitié est confirmée. Votre organisation demande une confirmation depuis chacune des deux boîtes : ouvrez le second lien, envoyé à votre ancienne adresse, pour terminer. Jusque-là, la connexion se fait avec l’ancienne adresse.';

  @override
  String get emailChangeInvalidMessage =>
      'Ce lien a expiré ou a déjà servi. Votre adresse de connexion n’a pas changé : refaites la demande depuis Paramètres, rubrique Sécurité.';

  @override
  String get emailChangeFailedTitle => 'Confirmation impossible';

  @override
  String get emailChangeUnchanged =>
      'Votre adresse de connexion n’a pas changé.';

  @override
  String get newPasswordFailedAction =>
      'Le mot de passe n’a pas pu être changé. Le lien a peut-être expiré : demandez-en un nouveau.';

  @override
  String get newPasswordLinkUsed =>
      'Ce lien a expiré ou a déjà servi. Demandez-en un nouveau depuis l’écran de connexion.';

  @override
  String get newPasswordDoneTitle => 'Mot de passe changé';

  @override
  String get newPasswordDoneByToken =>
      'Toutes les sessions du compte ont été fermées. Connectez-vous avec votre nouveau mot de passe.';

  @override
  String get newPasswordDoneInSession =>
      'Vous pouvez désormais vous connecter avec ce mot de passe.';

  @override
  String get newPasswordTitle => 'Nouveau mot de passe';

  @override
  String newPasswordHint(int count) {
    return 'Choisissez un mot de passe d’au moins $count caractères.';
  }

  @override
  String newPasswordTooShort(int count) {
    return '$count caractères au minimum.';
  }

  @override
  String get newPasswordMismatch => 'Les deux saisies ne correspondent pas.';

  @override
  String get commonSaveChanges => 'Enregistrer les modifications';

  @override
  String get commonSaveFailedAction => 'L’enregistrement a échoué.';

  @override
  String get commonSaveFailedCheckNetwork =>
      'L’enregistrement a échoué. Vérifiez votre connexion, puis réessayez.';

  @override
  String get commonOperationFailedAction => 'L’opération a échoué.';

  @override
  String get commonOperationFailedCheckNetwork =>
      'L’opération a échoué. Vérifiez votre connexion, puis réessayez.';

  @override
  String get commonNotProvided => 'Non renseigné';

  @override
  String get commonLastName => 'Nom';

  @override
  String get commonFirstName => 'Prénom';

  @override
  String get commonPhone => 'Téléphone';

  @override
  String get commonSignOutFailedAction => 'La déconnexion a échoué.';

  @override
  String get roleFarmManager => 'Responsable ferme';

  @override
  String get roleFarmOperator => 'Gestionnaire ferme';

  @override
  String get roleNone => 'Sans rôle';

  @override
  String get passwordCurrent => 'Mot de passe actuel';

  @override
  String get passwordCurrentWrong => 'Mot de passe actuel incorrect.';

  @override
  String get passwordCurrentMismatch =>
      'Le mot de passe actuel ne correspond pas.';

  @override
  String get passwordNew => 'Nouveau mot de passe';

  @override
  String get passwordChanged => 'Mot de passe modifié.';

  @override
  String get passwordChange => 'Changer le mot de passe';

  @override
  String get passwordMinEight => 'Huit caractères au minimum.';

  @override
  String get passwordConfirmNew => 'Confirmer le nouveau mot de passe';

  @override
  String get passwordEntriesDiffer => 'Les deux saisies diffèrent.';

  @override
  String get passwordChangedOthersSignedOut =>
      'Votre mot de passe est changé et les autres appareils sont déconnectés. Vous restez connecté ici.';

  @override
  String get emailNewSignIn => 'Nouvelle adresse de connexion';

  @override
  String get emailNew => 'Nouvelle adresse';

  @override
  String get emailChange => 'Changer l’adresse';

  @override
  String get emailChangeSection => 'Changer l’adresse de connexion';

  @override
  String get emailConfirmationHint =>
      'Un message de confirmation y sera envoyé. L’ancienne adresse reste valable jusque-là.';

  @override
  String emailConfirmationSentUntilOpened(String email) {
    return 'Un message de confirmation a été envoyé à $email. Votre adresse actuelle reste valable tant que vous ne l’avez pas ouvert.';
  }

  @override
  String emailConfirmationSentOpenLink(String email) {
    return 'Un message de confirmation est parti vers $email. Ouvrez son lien pour terminer. Jusque-là, vous vous connectez avec votre adresse actuelle.';
  }

  @override
  String get emailPendingTitle => 'Changement d’adresse en attente';

  @override
  String emailPendingMessage(String pending, String current) {
    return 'Ouvrez le lien de confirmation envoyé à $pending. Tant qu’il n’est pas ouvert, connectez-vous avec $current.';
  }

  @override
  String get emailYourCurrentAddress => 'votre adresse actuelle';

  @override
  String get accountSettingsTitle => 'Paramètres du compte';

  @override
  String get accountSegmentPassword => 'Mot de passe';

  @override
  String get accountSegmentAddress => 'Adresse';

  @override
  String get profileTitle => 'Profil';

  @override
  String get profileContactDetails => 'Coordonnées';

  @override
  String get profileSignInAddress => 'Adresse de connexion';

  @override
  String get profileSaved => 'Vos informations sont enregistrées.';

  @override
  String get profilePhotoTooHeavy =>
      'Image trop lourde. Deux mégaoctets au maximum.';

  @override
  String get profilePhotoFormat => 'Format refusé. JPEG, PNG ou WebP.';

  @override
  String get profilePhotoFailedAction =>
      'La photo n’a pas pu être enregistrée.';

  @override
  String get profilePhotoAdd => 'Ajouter une photo';

  @override
  String get profilePhotoChange => 'Changer';

  @override
  String get profilePhotoRemove => 'Retirer la photo';

  @override
  String get profileLoading => 'Chargement de votre profil';

  @override
  String get profileUnavailableTitle => 'Profil indisponible';

  @override
  String get profileUnavailableDescription =>
      'Vos informations n’ont pas pu être chargées.';

  @override
  String get profileSectionMore => 'Autres fonctionnalités';

  @override
  String get profileSectionHelp => 'Aide';

  @override
  String get profileSectionLegal => 'Légal';

  @override
  String get profileNoName => 'Sans nom';

  @override
  String get profileWoussonAdmin => 'Admin Wousson';

  @override
  String get settingsTitle => 'Paramètres';

  @override
  String get opsTitle => 'Exploitation';

  @override
  String get currencyGnf => 'Franc guinéen (GNF)';

  @override
  String get currencyXof => 'Franc CFA d’Afrique de l’Ouest (XOF)';

  @override
  String get currencyXaf => 'Franc CFA d’Afrique centrale (XAF)';

  @override
  String get currencyEur => 'Euro (EUR)';

  @override
  String get currencyUsd => 'Dollar américain (USD)';

  @override
  String get opsCurrency => 'Devise';

  @override
  String opsCurrencyLocked(String currency) {
    return 'Des montants sont déjà enregistrés en $currency : la devise ne se change plus. Pour en changer, contactez le support.';
  }

  @override
  String get opsCurrencyUnknown =>
      'Impossible de vérifier si la devise peut encore changer. Vérifiez la connexion et rouvrez les réglages.';

  @override
  String get opsLateDelay => 'Délai avant retard';

  @override
  String get opsSaved => 'Les réglages sont enregistrés.';

  @override
  String opsDays(int days) {
    return '$days jours';
  }

  @override
  String opsDaysAboutOneMonth(int days) {
    return '$days jours, environ un mois';
  }

  @override
  String opsDaysAboutMonths(int days, int months) {
    return '$days jours, environ $months mois';
  }

  @override
  String opsDaysAboutOneYear(int days) {
    return '$days jours, environ un an';
  }

  @override
  String opsDaysShort(int days) {
    return '$days j';
  }

  @override
  String get notifPrefsReadFailedAction =>
      'Vos réglages n’ont pas pu être lus.';

  @override
  String get notifPrefSaveFailedAction =>
      'Le réglage n’a pas pu être enregistré.';

  @override
  String get notifPrefsNoneForRole =>
      'Aucune alerte ne concerne votre rôle pour le moment.';

  @override
  String get billingState => 'État';

  @override
  String get billingPay => 'Régler l’abonnement';

  @override
  String get billingSeeAll => 'Voir les abonnements';

  @override
  String get securityTitle => 'Sécurité';

  @override
  String get farmScopeLoading => 'Résolution de votre périmètre';

  @override
  String get farmScopeUnavailableTitle => 'Périmètre indisponible';

  @override
  String get farmScopeUnavailableDescription =>
      'Vos fermes n’ont pas pu être déterminées. Sans elles, aucun écran métier ne peut s’afficher.';

  @override
  String get farmNoneTitle => 'Aucune ferme';

  @override
  String get farmNoneAttached =>
      'Votre compte n’est rattaché à aucune ferme. Contactez le responsable de votre organisation.';

  @override
  String get farmChange => 'Changer de ferme';

  @override
  String get farmsLoading => 'Chargement des fermes';

  @override
  String get farmsUnavailableTitle => 'Fermes indisponibles';

  @override
  String get farmsUnavailableDescription =>
      'La liste des fermes n’a pas pu être lue. Vérifiez votre connexion, puis réessayez.';

  @override
  String get farmsNoneDescription =>
      'Votre organisation n’a pas encore de ferme, ou aucune ne vous a été rattachée. Le responsable peut en ouvrir une.';

  @override
  String get farmAdd => 'Ajouter une ferme';

  @override
  String get farmAddHint =>
      'La ferme s’ouvre vide. Vous enregistrerez ensuite son cheptel de départ.';

  @override
  String get farmAddName => 'Nom de la ferme';

  @override
  String get farmAddLocation => 'Localité (facultatif)';

  @override
  String get farmAddSubmit => 'Ouvrir la ferme';

  @override
  String get farmAddFailedAction => 'La ferme n’a pas pu être ouverte.';

  @override
  String farmAdded(String name) {
    return '$name est ouverte. Enregistrez maintenant son cheptel de départ.';
  }

  @override
  String get farmClosed => 'Fermée';

  @override
  String get farmCurrent => 'En cours';

  @override
  String get notifKindInventoryLow => 'Rupture de stock';

  @override
  String get notifKindReceivableOverdue => 'Créance en retard';

  @override
  String get notifKindCollectionMissing => 'Collecte non saisie';

  @override
  String get notifChannelInApp => 'Application';

  @override
  String get notifChannelEmail => 'E-mail';

  @override
  String get notifChannelSms => 'SMS';

  @override
  String get notifLoading => 'Chargement des alertes';

  @override
  String get notifUnavailableTitle => 'Alertes indisponibles';

  @override
  String get notifUnavailableDescription =>
      'Vos alertes n’ont pas pu être chargées.';

  @override
  String get notifEmptyTitle => 'Rien à signaler';

  @override
  String get notifEmptyDescription =>
      'Wousson vous préviendra d’un stock sous son seuil, d’une créance en retard ou d’une collecte non saisie.';

  @override
  String get notifSettings => 'Régler mes alertes';

  @override
  String get notifMarkOneRead => 'Marquer comme lue';

  @override
  String get notifMarkAllRead => 'Tout marquer comme lu';

  @override
  String notifUnreadTooltip(int count) {
    return '$count alerte(s) non lue(s)';
  }

  @override
  String get periodDay => 'Jour';

  @override
  String get periodMonth => 'Mois';

  @override
  String get periodYear => 'Année';

  @override
  String get periodToday => 'Aujourd’hui';

  @override
  String get periodThisMonth => 'Ce mois-ci';

  @override
  String get periodThisYear => 'Cette année';

  @override
  String get periodPrevious => 'Période précédente';

  @override
  String get periodNext => 'Période suivante';

  @override
  String get liveOn => 'En direct';

  @override
  String get liveInterrupted => 'Direct interrompu';

  @override
  String get liveInterruptedHint =>
      'Mise à jour en direct interrompue : les chiffres affichés peuvent dater. Ils se rattrapent dès le retour du réseau, ou en tirant vers le bas.';

  @override
  String get periodFilterTitle => 'Période';

  @override
  String get periodCustom => 'Période personnalisée';

  @override
  String get periodPick => 'Choisir une période précise';

  @override
  String get periodOptions => 'Raccourcis, jour, mois ou année';

  @override
  String get periodLastMonth => 'Mois dernier';

  @override
  String get periodLastYear => 'Année dernière';

  @override
  String periodYearLabel(int year) {
    return 'Année $year';
  }

  @override
  String get filtersReset => 'Effacer les filtres';

  @override
  String get filterCategoryTitle => 'Catégorie';

  @override
  String get finTotalConfirmed => 'Total confirmé de la période';

  @override
  String get finTotalNone => 'Rien de confirmé';

  @override
  String get finTotalLoading => 'Calcul du total…';

  @override
  String get finTotalUnavailable =>
      'Total indisponible : tirez vers le bas pour réessayer.';

  @override
  String get metricNotComputed => 'Non calculé';

  @override
  String prodTraysAndUnits(int trays, int units) {
    return '$trays alvéoles et $units œufs';
  }

  @override
  String prodBrokenSuffix(int count) {
    return ', $count cassés';
  }

  @override
  String prodEggs(String count) {
    return '$count œufs';
  }

  @override
  String prodLost(int count) {
    return '$count perdus';
  }

  @override
  String get prodRecorded => 'Collecte enregistrée';

  @override
  String get prodCollectionsSubtitle => 'De la plus récente à la plus ancienne';

  @override
  String get prodHistoryUnreadable =>
      'L’historique n’a pas pu être lu. Vous pouvez tout de même enregistrer une collecte.';

  @override
  String get prodNoCollectionYet =>
      'Aucune collecte enregistrée pour le moment.';

  @override
  String get prodOrgUnknown => 'Votre organisation n’a pas pu être déterminée.';

  @override
  String prodEggsSaved(int count) {
    return '$count œufs enregistrés.';
  }

  @override
  String get prodAlreadyTodayNoCount =>
      'Une collecte est déjà enregistrée pour cette ferme aujourd’hui.';

  @override
  String get prodAlreadyThatDayNoCount =>
      'Une collecte est déjà enregistrée pour cette ferme ce jour-là.';

  @override
  String prodAlreadyToday(int eggs) {
    return 'Une collecte de $eggs œufs est déjà enregistrée pour cette ferme aujourd’hui.';
  }

  @override
  String prodAlreadyThatDay(int eggs) {
    return 'Une collecte de $eggs œufs est déjà enregistrée pour cette ferme ce jour-là.';
  }

  @override
  String get prodSaveFailedAction => 'La collecte n’a pas pu être enregistrée.';

  @override
  String get prodNewCollection => 'Nouvelle collecte';

  @override
  String get prodTraysOf30 => 'Alvéoles de 30 œufs';

  @override
  String get prodLooseEggs => 'Œufs à l’unité';

  @override
  String get prodTotal => 'Total';

  @override
  String get prodBroken => 'Cassés';

  @override
  String get prodNoLayers =>
      'Aucune pondeuse déclarée : pas de taux de ponte. La collecte s’enregistre quand même.';

  @override
  String prodLayingRateOf(String rate, String layers) {
    return 'Taux de ponte : $rate % sur $layers pondeuses';
  }

  @override
  String get prodTodayCollection => 'Collecte d’aujourd’hui';

  @override
  String prodCatchUp(String date) {
    return 'Rattrapage du $date';
  }

  @override
  String get prodChange => 'Changer';

  @override
  String prodMonthClosedTitle(String month) {
    return '$month est clôturé';
  }

  @override
  String get prodMonthClosedMessage =>
      'Ce mois a été arrêté par votre responsable : plus aucune collecte n’y entre. Choisissez une autre date, ou signalez-lui l’oubli.';

  @override
  String get prodAlreadyTitle => 'Collecte déjà enregistrée';

  @override
  String get prodOnePerDay =>
      'Une seule collecte par jour. Choisissez une autre journée, ou corrigez celle-ci depuis Historique si le compte n’est pas bon.';

  @override
  String get prodCorrectionFailedAction =>
      'La correction n’a pas pu être enregistrée.';

  @override
  String prodCorrectTitle(String date) {
    return 'Corriger la collecte du $date';
  }

  @override
  String prodCorrectHint(int eggs) {
    return 'Saisie à $eggs œufs. Ajustez ce qui ne correspond pas ; la saisie n’est jamais supprimée.';
  }

  @override
  String prodNewTotal(int count) {
    return 'Nouveau total : $count œufs';
  }

  @override
  String get prodSaveCorrection => 'Enregistrer la correction';

  @override
  String get entryDelete => 'Supprimer';

  @override
  String get entryDeleteIrreversible =>
      'Elle disparaît de l’historique et de tous les calculs. Le journal garde qui l’a supprimée et ce qu’elle contenait. Cela ne se défait pas.';

  @override
  String prodDeleteQuestion(String date) {
    return 'Supprimer la collecte du $date ?';
  }

  @override
  String get prodDeleteFailedAction => 'La collecte n’a pas été supprimée.';

  @override
  String get prodDeleted => 'Collecte supprimée.';

  @override
  String lsMortalityDeleteQuestion(String date, String count) {
    return 'Supprimer la mortalité du $date ($count) ?';
  }

  @override
  String get lsMortalityDeleteFailedAction =>
      'La mortalité n’a pas été supprimée.';

  @override
  String get lsMortalityDeleted =>
      'Mortalité supprimée : l’effectif est recalculé.';

  @override
  String get lsArrivalActions => 'Actions sur l’arrivage';

  @override
  String get lsArrivalEdit => 'Modifier';

  @override
  String get lsArrivalCancel => 'Annuler';

  @override
  String get lsArrivalEditTitle => 'Modifier l’arrivage';

  @override
  String get lsArrivalEditHint =>
      'L’effectif se recalcule. La modification est refusée si, à une date, l’effectif passait sous zéro.';

  @override
  String lsArrivalCancelQuestion(String date, String count) {
    return 'Annuler l’arrivage du $date ($count) ?';
  }

  @override
  String get lsArrivalCancelExplanation =>
      'La ligne reste dans l’historique, barrée, et ne compte plus dans l’effectif. Une annulation ne se défait pas.';

  @override
  String get lsArrivalCancelConfirm => 'Annuler l’arrivage';

  @override
  String lsArrivalDeleteQuestion(String date, String count) {
    return 'Supprimer l’arrivage du $date ($count) ?';
  }

  @override
  String get lsArrivalDate => 'Date de l’arrivage';

  @override
  String get lsArrivalDeleteExplanation =>
      'Il disparaît de l’historique et de tous les calculs. Le journal garde qui l’a supprimé et ce qu’il contenait. Cela ne se défait pas.';

  @override
  String get lsArrivalCancelled => 'Annulé';

  @override
  String get lsArrivalUpdated => 'Arrivage modifié : l’effectif est recalculé.';

  @override
  String get lsArrivalCancelDone =>
      'Arrivage annulé : l’effectif est recalculé.';

  @override
  String get lsArrivalDeleted =>
      'Arrivage supprimé : l’effectif est recalculé.';

  @override
  String get lsArrivalFailedAction => 'L’arrivage n’a pas été modifié.';

  @override
  String get prodHistoryUnavailableTitle => 'Historique indisponible';

  @override
  String get prodHistoryUnavailableDescription =>
      'Vos saisies n’ont pas pu être lues. Vérifiez votre connexion, puis réessayez.';

  @override
  String get prodPreviousMonth => 'Mois précédent';

  @override
  String get prodNextMonth => 'Mois suivant';

  @override
  String get prodNothingThisMonthTitle => 'Aucune saisie ce mois-ci';

  @override
  String get prodNothingThisMonthDescription =>
      'Aucune collecte n’a été enregistrée pour ce mois. Choisissez un autre mois, ou saisissez les journées manquantes depuis l’onglet Collecte.';

  @override
  String get prodMonthTotal => 'Total du mois';

  @override
  String prodDaysRecorded(int count) {
    return '$count journées enregistrées';
  }

  @override
  String get prodOneDayRecorded => '1 journée enregistrée';

  @override
  String prodTraysAndEggsTail(int eggs) {
    return 'alvéoles et $eggs œufs';
  }

  @override
  String get prodBrokenIncludedOne =>
      'Dont 1 œuf cassé, compté dans la ponte mais pas dans ce qui se vend.';

  @override
  String prodBrokenIncludedMany(int count) {
    return 'Dont $count œufs cassés, comptés dans la ponte mais pas dans ce qui se vend.';
  }

  @override
  String get prodMyCollections => 'Mes collectes';

  @override
  String get prodMyMortality => 'Mes déclarations de mortalité';

  @override
  String prodMortalityWithNote(String note) {
    return 'Mortalité : $note';
  }

  @override
  String get prodUnavailableTitle => 'Production indisponible';

  @override
  String get prodUnavailableDescription =>
      'Les chiffres n’ont pas pu être lus. Vérifiez votre connexion, puis réessayez.';

  @override
  String get prodTodayUnreadable =>
      'La collecte du jour n’a pas pu être lue. Sans elle, impossible de dire si elle a déjà été saisie.';

  @override
  String get prodAlreadyRecordedShort => 'Collecte déjà enregistrée';

  @override
  String get prodEggsCollected => 'œufs ramassés';

  @override
  String get prodNoCollectionShort => 'Aucune collecte enregistrée';

  @override
  String get prodEggsProduced => 'Œufs produits';

  @override
  String get prodTrays => 'Alvéoles';

  @override
  String get prodLayingRate => 'Taux de ponte';

  @override
  String get prodBrokenEggs => 'Œufs cassés';

  @override
  String get prodTrend => 'Évolution';

  @override
  String get prodEggsPerDay => 'Œufs par jour';

  @override
  String get prodEggsPerMonth => 'Œufs par mois';

  @override
  String get prodSeeDaily => 'Voir le détail jour par jour';

  @override
  String get prodNoDataTitle => 'Aucune donnée sur cette période';

  @override
  String get prodNoDataDescription =>
      'Aucune collecte n’a été enregistrée. Une période sans donnée vaut zéro, elle ne disparaît pas du tableau.';

  @override
  String get catChicks => 'Poussins';

  @override
  String get catLayers => 'Pondeuses';

  @override
  String get catChickOne => 'poussin';

  @override
  String get catChickMany => 'poussins';

  @override
  String get catLayerOne => 'pondeuse';

  @override
  String get catLayerMany => 'pondeuses';

  @override
  String get catLabel => 'Catégorie';

  @override
  String get lsEvInitial => 'Mise en place';

  @override
  String get lsEvArrival => 'Arrivage';

  @override
  String get lsEvMortality => 'Mortalité';

  @override
  String get lsEvCulling => 'Réforme';

  @override
  String get lsEvTransferIn => 'Transfert entrant';

  @override
  String get lsEvTransferOut => 'Transfert sortant';

  @override
  String get lsEvLayingStart => 'Mise en ponte';

  @override
  String get lsNewArrival => 'Nouvel arrivage';

  @override
  String get lsTransferOutTitle => 'Transfert vers une autre ferme';

  @override
  String get lsHintArrival => 'Renfort de poules ajouté au cheptel existant.';

  @override
  String get lsHintTransferIn => 'Poules reçues d’une autre ferme.';

  @override
  String get lsHintTransferOut => 'Les deux fermes sont mises à jour ensemble.';

  @override
  String get lsHintCulling =>
      'Bêtes sorties en fin de cycle sans être vendues. Une réforme vendue s’enregistre dans Ventes : elle sort du cheptel avec la vente.';

  @override
  String get lsHintMortality => 'Poules mortes.';

  @override
  String get lsHintLayingStart => 'Des poussins passent en pondeuses.';

  @override
  String get lsActionIn => 'Entrant';

  @override
  String get lsActionOut => 'Sortant';

  @override
  String lsMovementSaved(String count, String movement) {
    return '$count : $movement enregistré.';
  }

  @override
  String get lsMovementFailedAction =>
      'Le mouvement n’a pas pu être enregistré.';

  @override
  String lsNumberOf(String animals) {
    return 'Nombre de $animals';
  }

  @override
  String lsPresent(String count) {
    return 'Effectif présent : $count.';
  }

  @override
  String lsPresentBoth(String layers, String chicks) {
    return 'Effectif présent : $layers, $chicks.';
  }

  @override
  String lsRemaining(String count) {
    return 'Effectif restant : $count.';
  }

  @override
  String get lsNote => 'Note';

  @override
  String get lsNoteHintOut => 'Transporteur, motif.';

  @override
  String get lsNoteHintIn => 'Provenance, race, motif.';

  @override
  String get lsNoOtherFarm => 'Aucune autre ferme dans votre organisation.';

  @override
  String get lsDestination => 'Ferme de destination';

  @override
  String get lsChooseFarm => 'Choisir la ferme';

  @override
  String get lsSaved => 'Enregistré';

  @override
  String get lsMovementsUnreadableCanRecord =>
      'Les mouvements n’ont pas pu être lus. Vous pouvez tout de même en enregistrer un.';

  @override
  String get lsMovementsUnreadable => 'Les mouvements n’ont pas pu être lus.';

  @override
  String get lsNoArrival =>
      'Aucun arrivage enregistré. Le premier porte l’effectif de départ de la ferme.';

  @override
  String get lsNoMovement =>
      'Aucun transfert, réforme ni mise en ponte enregistré.';

  @override
  String get lsLoading => 'Chargement du cheptel';

  @override
  String get lsUnavailableTitle => 'Cheptel indisponible';

  @override
  String get lsUnavailableDescription =>
      'L’effectif n’a pas pu être lu. Vérifiez votre connexion, puis réessayez.';

  @override
  String get lsNoHenTitle => 'Aucune poule';

  @override
  String get lsNoHenDeclare =>
      'Déclarez la mise en place du cheptel. C’est elle qui porte l’effectif de départ, et tout se compte à partir d’elle.';

  @override
  String get lsDeclarePlacement => 'Déclarer la mise en place';

  @override
  String get lsReceiveChicks => 'Recevoir une bande de poussins';

  @override
  String lsTotalAnimals(String count) {
    return 'Total : $count bêtes. Le taux de ponte ne compte que les pondeuses.';
  }

  @override
  String get lsMovementsIn => 'Mouvements d’entrée';

  @override
  String get lsMovementsOut => 'Mouvements de sortie';

  @override
  String lsAgeWeeks(int count) {
    return '$count semaines';
  }

  @override
  String get lsChickPresentOne => 'poussin présent';

  @override
  String get lsChickPresentMany => 'poussins présents';

  @override
  String get lsLayerPresentOne => 'pondeuse présente';

  @override
  String get lsLayerPresentMany => 'pondeuses présentes';

  @override
  String get lsMortalityRateUnreadable =>
      'Le taux de mortalité n’a pas pu être lu.';

  @override
  String get lsMortalityThisMonth => 'Mortalité ce mois-ci';

  @override
  String get lsDeathsThisMonth => 'Morts ce mois-ci';

  @override
  String get lsStartLaying => 'Mettre en ponte';

  @override
  String lsHowManyArrive(String animals) {
    return 'Indiquez combien de $animals arrivent.';
  }

  @override
  String get lsPlacementFailedAction =>
      'La mise en place n’a pas pu être enregistrée.';

  @override
  String get lsPlacementLayers => 'Mise en place des pondeuses';

  @override
  String get lsPlacementChicks => 'Arrivée d’une bande de poussins';

  @override
  String get lsBreed => 'Race';

  @override
  String get lsBreedHint => 'Facultatif. Par exemple : Isa Brown.';

  @override
  String get lsPlacementDate => 'Date de mise en place';

  @override
  String get lsHatchDate => 'Date d’éclosion';

  @override
  String get lsHatchHint =>
      'Donne l’âge du cheptel, qui interprète le taux de ponte.';

  @override
  String get lsNotProvidedFem => 'Non renseignée';

  @override
  String lsLayingStartSaved(String chicks, int layers) {
    return '$chicks mis en ponte. Pondeuses : $layers.';
  }

  @override
  String get lsLayingStartFailedAction =>
      'La mise en ponte n’a pas pu être enregistrée.';

  @override
  String get lsChicksJoinLayers => 'Les poussins rejoignent les pondeuses.';

  @override
  String lsChicksPresentAndLayers(String chicks, String layers) {
    return '$chicks présents, $layers.';
  }

  @override
  String get lsLayingStartDay => 'Jour de la mise en ponte';

  @override
  String get lsHowManyChicksMove => 'Combien de poussins passent en ponte';

  @override
  String get lsLayingRateFromThatDay =>
      'Le taux de ponte les comptera à partir de ce jour.';

  @override
  String get lsDeclarationSaved => 'Déclaration enregistrée';

  @override
  String get lsMortalitiesDeclared => 'Mortalités déclarées';

  @override
  String get lsMortalityHistoryUnreadable =>
      'L’historique n’a pas pu être lu. Vous pouvez tout de même déclarer une mortalité.';

  @override
  String get lsNoMortality =>
      'Aucune mortalité déclarée. C’est la bonne nouvelle que cet écran peut donner.';

  @override
  String get lsCauseUnspecified => 'Cause non précisée';

  @override
  String get lsNothingToDeclare =>
      'Il n’y a rien à déclarer tant que la mise en place du cheptel n’est pas enregistrée.';

  @override
  String get lsMortalityFailedAction =>
      'La déclaration n’a pas pu être enregistrée.';

  @override
  String get lsDeclareMortality => 'Déclarer une mortalité';

  @override
  String get lsMortalityDay => 'Jour de la mortalité';

  @override
  String get lsHowManyLayersDied => 'Combien de pondeuses mortes';

  @override
  String get lsHowManyChicksDied => 'Combien de poussins morts';

  @override
  String get lsSuspectedCause => 'Cause présumée';

  @override
  String get lsDeclare => 'Déclarer';

  @override
  String lsLabelWithNote(String label, String note) {
    return '$label : $note';
  }

  @override
  String get invCatFeed => 'Aliment';

  @override
  String get invCatHealth => 'Santé animale';

  @override
  String get invCatEnergy => 'Énergie';

  @override
  String get invCatEquipment => 'Matériel';

  @override
  String get invCatPackaging => 'Emballage';

  @override
  String get invCatOther => 'Autre';

  @override
  String get invMvPurchase => 'Achat';

  @override
  String get invMvAdjustmentIn => 'Correction en hausse';

  @override
  String get invMvTransferIn => 'Transfert entrant';

  @override
  String get invMvConsumption => 'Consommation';

  @override
  String get invMvLoss => 'Perte';

  @override
  String get invMvAdjustmentOut => 'Correction en baisse';

  @override
  String get invMvTransferOut => 'Transfert sortant';

  @override
  String get invStateAll => 'Tous';

  @override
  String get invStateNormal => 'Normal';

  @override
  String get invStateLow => 'Sous le seuil';

  @override
  String get invUnknown => 'Inconnu';

  @override
  String get invEntry => 'Entrée';

  @override
  String get invExit => 'Sortie';

  @override
  String get invCurrentStock => 'Stock actuel';

  @override
  String get invCategory => 'Catégorie';

  @override
  String get invState => 'État';

  @override
  String get invAll => 'Toutes';

  @override
  String get invArticle => 'Article';

  @override
  String get invThreshold => 'Seuil minimal';

  @override
  String get invAlertThreshold => 'Seuil d’alerte';

  @override
  String get invNoThreshold => 'Aucun seuil';

  @override
  String get invWithoutThreshold => 'Sans seuil';

  @override
  String get invNone => 'Aucun';

  @override
  String get invNoneFem => 'Aucune';

  @override
  String feedExitSaved(
    String quantity,
    String unit,
    String item,
    String elision,
  ) {
    String _temp0 = intl.Intl.selectLogic(elision, {
      'vowel': ' d’',
      'other': ' de ',
    });
    return 'Sortie de $quantity $unit$_temp0$item enregistrée.';
  }

  @override
  String get feedExitFailedAction => 'La sortie n’a pas pu être enregistrée.';

  @override
  String get feedNewExit => 'Nouvelle sortie';

  @override
  String get feedType => 'Type d’aliment';

  @override
  String get feedChoose => 'Choisir l’aliment';

  @override
  String get feedExitDay => 'Jour de la sortie';

  @override
  String get feedQuantityOut => 'Quantité sortie';

  @override
  String feedQuantityOutUnit(String unit) {
    return 'Quantité sortie ($unit)';
  }

  @override
  String get feedChooseToSeeStock =>
      'Choisissez l’aliment pour voir le stock disponible.';

  @override
  String get feedAvailableStock => 'Stock disponible';

  @override
  String get feedBelowThreshold => 'Sous le seuil d’alerte.';

  @override
  String get feedLoading => 'Chargement de l’aliment';

  @override
  String get feedUnavailableTitle => 'Aliment indisponible';

  @override
  String get feedUnavailableDescription =>
      'La liste des aliments n’a pas pu être lue. Vérifiez votre connexion, puis réessayez.';

  @override
  String get feedNoneTitle => 'Aucun aliment en stock';

  @override
  String get feedNoneDescription =>
      'Le gestionnaire n’a pas encore déclaré d’article d’aliment. Il n’y a donc rien à sortir.';

  @override
  String get feedExitsTitle => 'Sorties d’aliment';

  @override
  String get feedHistoryUnreadable =>
      'L’historique n’a pas pu être lu. Vous pouvez tout de même enregistrer une sortie.';

  @override
  String get feedNoExitYet => 'Aucune sortie enregistrée pour le moment.';

  @override
  String get invLoading => 'Chargement des stocks';

  @override
  String get invUnavailableTitle => 'Stocks indisponibles';

  @override
  String get invUnavailableDescription =>
      'Le stock n’a pas pu être lu. Vérifiez votre connexion, puis réessayez.';

  @override
  String get invNoItemTitle => 'Aucun article';

  @override
  String get invNoItemDescription =>
      'Déclarez ce que la ferme tient en stock : aliment, produits vétérinaires, emballages.';

  @override
  String get invCreateItem => 'Créer un article';

  @override
  String get invSearch => 'Rechercher un article';

  @override
  String get invClearSearch => 'Effacer la recherche';

  @override
  String get invFilter => 'Filtrer';

  @override
  String get invBelowOnly => 'Sous le seuil uniquement';

  @override
  String get invFilterTitle => 'Filtrer les articles';

  @override
  String get invClearAll => 'Tout effacer';

  @override
  String get invSeeItems => 'Voir les articles';

  @override
  String get invActions => 'Actions';

  @override
  String get invStockMovement => 'Mouvement de stock';

  @override
  String invNoneShown(int total) {
    return 'Aucun article affiché sur $total';
  }

  @override
  String invShowingOne(int from, int to, int total) {
    return 'Affichage de $from à $to sur $total article';
  }

  @override
  String invShowingMany(int from, int to, int total) {
    return 'Affichage de $from à $to sur $total articles';
  }

  @override
  String get invPreviousPage => 'Page précédente';

  @override
  String get invNextPage => 'Page suivante';

  @override
  String invPerPage(int size) {
    return '$size / page';
  }

  @override
  String get invNoMatch => 'Aucun article ne correspond';

  @override
  String get invClearFilters => 'Effacer les filtres';

  @override
  String get invCloseDetail => 'Fermer le détail';

  @override
  String invAutonomy(int days, String animals) {
    return 'Environ $days jours d’autonomie pour $animals';
  }

  @override
  String invBirds(String count) {
    return '$count bêtes';
  }

  @override
  String get invInformation => 'Informations';

  @override
  String get invUnit => 'Unité';

  @override
  String get invLastUpdate => 'Dernière mise à jour';

  @override
  String get invFullHistory => 'Historique complet';

  @override
  String get invRecentHistory => 'Historique récent';

  @override
  String get invHistoryUnreadable =>
      'L’historique n’a pas pu être lu. Le niveau ci-dessus, lui, est à jour.';

  @override
  String get invNoMovement => 'Aucun mouvement sur cet article.';

  @override
  String invSeeAllHistoryCount(int count) {
    return 'Voir tout l’historique ($count)';
  }

  @override
  String get invSeeAllHistory => 'Voir tout l’historique';

  @override
  String get invColDate => 'Date';

  @override
  String get invColType => 'Type';

  @override
  String get invColQuantity => 'Quantité';

  @override
  String get invColUser => 'Utilisateur';

  @override
  String get invReversalReason => 'Annulation par le gestionnaire';

  @override
  String get invReversalFailedAction => 'L’annulation a échoué.';

  @override
  String get invReverseQuestion => 'Annuler ce mouvement ?';

  @override
  String get invReverseExplanation =>
      'Le mouvement reste dans l’historique. Un mouvement inverse sera écrit à la date du jour pour le compenser : c’est ainsi qu’une correction reste traçable.';

  @override
  String get commonNo => 'Non';

  @override
  String get invReverseConfirm => 'Annuler le mouvement';

  @override
  String invReversalSuffix(String type) {
    return '$type (annulation)';
  }

  @override
  String get invEnterQuantity => 'Indiquez la quantité.';

  @override
  String get invStockEntry => 'Entrée de stock';

  @override
  String get invStockExit => 'Sortie de stock';

  @override
  String invQuantityIn(String unit) {
    return 'Quantité en $unit';
  }

  @override
  String invUnitCost(String currency) {
    return 'Coût unitaire ($currency)';
  }

  @override
  String get invUnitCostHelper =>
      'Facultatif. Laissé vide, le coût reste inconnu : il ne vaut jamais zéro.';

  @override
  String get invNoteHelper => 'Facultatif. Fournisseur, motif de la perte.';

  @override
  String get invMovementDate => 'Date du mouvement';

  @override
  String get invNameRequired => 'Donnez un nom à l’article.';

  @override
  String get invCreateFailedAction => 'L’article n’a pas pu être créé.';

  @override
  String get invNewItem => 'Nouvel article';

  @override
  String get invStockUnit => 'Unité de tenue du stock';

  @override
  String get invThresholdHelper => 'Facultatif. En dessous, l’écran prévient.';

  @override
  String get invFeeds => 'Nourrit';

  @override
  String invRationPerDay(String animal) {
    return 'Ration par $animal et par jour';
  }

  @override
  String get invRationHelper =>
      'En unité de stock. Par exemple 0,12 kg pour une pondeuse, 0,045 kg pour un poussin. C’est elle qui donne l’autonomie en jours.';

  @override
  String get invCreate => 'Créer l’article';

  @override
  String get invReverseTooltip => 'Annuler ce mouvement';

  @override
  String get finStatusDraft => 'Brouillon';

  @override
  String get finStatusConfirmed => 'Confirmé';

  @override
  String get finStatusCancelled => 'Annulé';

  @override
  String get finStatusReversed => 'Contre-passé';

  @override
  String get finExpFeed => 'Aliment';

  @override
  String get finExpHealth => 'Santé animale';

  @override
  String get finExpEnergy => 'Énergie';

  @override
  String get finExpStaff => 'Personnel';

  @override
  String get finExpTransport => 'Transport';

  @override
  String get finExpMaintenance => 'Entretien';

  @override
  String get finExpOther => 'Autre';

  @override
  String get finSaleEggs => 'Œufs';

  @override
  String get finSaleCullHens => 'Poules de réforme';

  @override
  String get finSaleManure => 'Fiente';

  @override
  String get finSaleOther => 'Autre';

  @override
  String get finPayCash => 'Espèces';

  @override
  String get finPayOrangeMoney => 'Orange Money';

  @override
  String get finPayMtnMoney => 'MTN MoMo';

  @override
  String get finPayWave => 'Wave';

  @override
  String get finPayMobileMoney => 'Autre mobile money';

  @override
  String get finPayBankTransfer => 'Virement';

  @override
  String get finPayOther => 'Autre';

  @override
  String get finScopeAll => 'Toutes';

  @override
  String get finScopeChicks => 'Poussins';

  @override
  String get finScopeLayers => 'Pondeuses';

  @override
  String get finScopeShared => 'Communes';

  @override
  String get finEntryLockedExpense =>
      'Cette dépense a été contre-passée. Elle ne se modifie plus : la contre-écriture qui la corrige en dépend.';

  @override
  String get finEntryLockedSale =>
      'Cette vente a été contre-passée. Elle ne se modifie plus : la contre-écriture qui la corrige en dépend.';

  @override
  String get finSales => 'Ventes';

  @override
  String get finExpenses => 'Dépenses';

  @override
  String get finMargin => 'Marge';

  @override
  String get finCollected => 'Encaissé';

  @override
  String get finCostPerTray => 'Coût par alvéole';

  @override
  String get finTraysProduced => 'Alvéoles produites';

  @override
  String get finActions => 'Actions';

  @override
  String get finCorrect => 'Corriger';

  @override
  String get finRestore => 'Rétablir';

  @override
  String get finGoBack => 'Revenir';

  @override
  String get finCancel => 'Annuler';

  @override
  String finMonthClosed(String month) {
    return '$month est clôturé';
  }

  @override
  String finMonthClosedNoEntry(String month) {
    return '$month est clôturé : aucune écriture n’y entre plus. Choisissez une autre date.';
  }

  @override
  String get finCustomerUnknown => 'Client non renseigné';

  @override
  String finOutstanding(String amount) {
    return 'Reste dû : $amount';
  }

  @override
  String get finToday => 'Aujourd’hui';

  @override
  String get finDayOne => '1 jour';

  @override
  String finDaysMany(int count) {
    return '$count jours';
  }

  @override
  String get finNoMovementTitle => 'Aucun mouvement';

  @override
  String get finExpEnterAmount => 'Indiquez le montant de la dépense.';

  @override
  String get finExpSaveFailedAction =>
      'La dépense n’a pas pu être enregistrée.';

  @override
  String get finExpResume => 'Reprendre la dépense';

  @override
  String get finExpNew => 'Nouvelle dépense';

  @override
  String get finExpCategory => 'Catégorie';

  @override
  String get finExpAttachedTo => 'Rattachée à';

  @override
  String get finExpShared => 'Commune';

  @override
  String get finExpHintChicks => 'Coût d’élevage : hors du coût par alvéole.';

  @override
  String get finExpHintLayers => 'Entre dans le coût par alvéole.';

  @override
  String get finExpHintShared =>
      'Électricité, gardien, transport : ce qui sert à toute la ferme. Entre dans le coût par alvéole.';

  @override
  String finExpAmount(String currency) {
    return 'Montant ($currency)';
  }

  @override
  String get finExpSupplier => 'Fournisseur';

  @override
  String get finExpDescription => 'Description';

  @override
  String get finExpDescriptionHelper => 'Ce que couvre la dépense.';

  @override
  String get finExpDate => 'Date de la dépense';

  @override
  String get finSaveExpense => 'Enregistrer la dépense';

  @override
  String get finExpUnavailableTitle => 'Dépenses indisponibles';

  @override
  String get finExpUnavailableDescription =>
      'Les dépenses n’ont pas pu être lues. Vérifiez votre connexion, puis réessayez.';

  @override
  String get finExpNoneChicks => 'Aucune dépense poussins';

  @override
  String get finExpNoneLayers => 'Aucune dépense pondeuses';

  @override
  String get finExpNoneShared => 'Aucune dépense commune';

  @override
  String get finExpNone => 'Aucune dépense';

  @override
  String get finExpOthersInAll =>
      'Les autres dépenses de la ferme restent dans « Toutes ».';

  @override
  String get finExpNoneDescription =>
      'Aliment, santé animale, personnel : ce que la ferme paie. C’est ce qui donne le coût de production par alvéole.';

  @override
  String get finExpRecord => 'Enregistrer une dépense';

  @override
  String get finExpShort => 'Dépense';

  @override
  String get finExpCancel => 'Annuler la dépense';

  @override
  String get finExpCancelQuestion => 'Annuler cette dépense ?';

  @override
  String get finExpCancelExplanation =>
      'Elle sortira de la marge et du coût par alvéole. Elle restera visible dans la liste, barrée : une dépense ne s’efface pas.';

  @override
  String get finExpUpdateFailedAction => 'La dépense n’a pas pu être modifiée.';

  @override
  String get finUnavailableTitle => 'Finances indisponibles';

  @override
  String get finUnavailableDescription =>
      'Les chiffres n’ont pas pu être lus. Vérifiez votre connexion, puis réessayez.';

  @override
  String get finReceivablesTotal => 'Total des créances';

  @override
  String get finNoEntryYet => 'Ni vente ni dépense enregistrée sur cette ferme';

  @override
  String get finFiguresWillAppear =>
      'Les chiffres apparaîtront dès la première écriture du gestionnaire.';

  @override
  String get finMarginUnavailableTitle => 'Marge indisponible';

  @override
  String get finMarginUnavailableDescription =>
      'Le calcul n’a pas pu être lu. Vérifiez votre connexion, puis réessayez.';

  @override
  String finMarginIn(String currency) {
    return 'Marge en $currency';
  }

  @override
  String get finAlreadyCollected => 'Dont déjà encaissé';

  @override
  String get finStillToCollect => 'Reste à encaisser sur la période';

  @override
  String get finProductionCost => 'Coût de production';

  @override
  String get finPerTray => 'Par alvéole de 30 œufs';

  @override
  String get finCostUnreadable => 'Le coût par alvéole n’a pas pu être lu.';

  @override
  String finRearingCost(String amount) {
    return 'Élevage des poussins : $amount, hors du coût par alvéole.';
  }

  @override
  String get finTrend => 'Évolution';

  @override
  String finMarginPerPeriod(String currency) {
    return 'Marge par période, en $currency';
  }

  @override
  String get finNoMarginTitle => 'Aucune marge à calculer';

  @override
  String get finNoSaleOrExpense => 'Ni vente ni dépense sur cette ferme';

  @override
  String get finMarginWillAppear =>
      'La marge apparaîtra dès la première écriture.';

  @override
  String get finClosureUnreadable =>
      'L’état de clôture de ce mois n’a pas pu être lu. Rafraîchissez pour réessayer.';

  @override
  String get finReportUnavailableTitle => 'Bilan indisponible';

  @override
  String get finReportUnavailableDescription =>
      'Les chiffres du mois n’ont pas pu être lus. Vérifiez votre connexion, puis réessayez.';

  @override
  String get finMonthClosedTitle => 'Mois clôturé';

  @override
  String finClosedOn(String date) {
    return 'Arrêté le $date. Ces chiffres ne bougeront plus.';
  }

  @override
  String get finClosedBadge => 'Clos';

  @override
  String finMonthNotOver(String month) {
    return 'Ce mois n’est pas terminé. Il pourra être clôturé à partir du 1er $month.';
  }

  @override
  String finCloseMonth(String month) {
    return 'Clôturer $month';
  }

  @override
  String finCloseMonthQuestion(String month) {
    return 'Clôturer $month ?';
  }

  @override
  String get finCloseExplanation =>
      'Plus aucune saisie ni correction n’entrera dans ce mois : ni collecte, ni mortalité, ni mouvement de stock, ni dépense, ni vente, ni encaissement.\n\nCette action est définitive. Une erreur découverte ensuite se répare par une écriture datée du mois en cours.';

  @override
  String get finCloseForGood => 'Clôturer définitivement';

  @override
  String finAlreadyClosed(String month) {
    return '$month était déjà clôturé.';
  }

  @override
  String finNowClosed(String month) {
    return '$month est clôturé.';
  }

  @override
  String get finCloseFailedAction => 'Le mois n’a pas pu être clôturé.';

  @override
  String get finExpenseDetailUnreadable =>
      'Le détail des dépenses n’a pas pu être lu. Les totaux ci-dessus restent justes.';

  @override
  String get finExpensesByItem => 'Dépenses payées, par poste';

  @override
  String get finExpensesByAttachment => 'Dépenses par rattachement';

  @override
  String get finChicksOutsideCost =>
      'Les poussins restent hors du coût par alvéole';

  @override
  String get finShared => 'Communes';

  @override
  String get finOneDraft =>
      'Une écriture de ce mois est encore en brouillon : elle ne compte dans aucun chiffre ci-dessus, et la clôture l’y laissera pour toujours.';

  @override
  String finManyDrafts(int count) {
    return '$count écritures de ce mois sont encore en brouillon : elles ne comptent dans aucun chiffre ci-dessus, et la clôture les y laissera pour toujours.';
  }

  @override
  String finNoEntryIn(String month) {
    return 'Ni vente ni dépense en $month';
  }

  @override
  String get finEmptyMonthCanClose =>
      'Un mois sans écriture peut tout de même être clôturé : c’est ce qui permet d’arrêter les mois suivants.';

  @override
  String get finPayEnterAmount => 'Indiquez le montant réglé.';

  @override
  String get finPaySaveFailedAction =>
      'Le règlement n’a pas pu être enregistré.';

  @override
  String get finPaymentsOfSale => 'Règlements de cette vente';

  @override
  String get finRecordPayment => 'Enregistrer un règlement';

  @override
  String finSaleOf(String date, String amount) {
    return 'Vente du $date, $amount';
  }

  @override
  String get finSaleSettled => 'Vente soldée';

  @override
  String get finAmountDue => 'Reste dû';

  @override
  String finAmountPaid(String currency) {
    return 'Montant réglé ($currency)';
  }

  @override
  String get finReference => 'Référence';

  @override
  String get finReferenceHelper =>
      'Numéro de transaction mobile money, bordereau. C’est ce qui permet de retrouver un règlement contesté.';

  @override
  String get finPaymentDate => 'Date du règlement';

  @override
  String get finWillBeSettled => 'La vente sera entièrement réglée.';

  @override
  String finWillRemain(String amount) {
    return 'Il restera $amount.';
  }

  @override
  String get finSavePayment => 'Enregistrer le règlement';

  @override
  String get finPayments => 'Règlements';

  @override
  String get finRecLoading => 'Chargement des créances';

  @override
  String get finRecUnavailableTitle => 'Créances indisponibles';

  @override
  String get finRecUnavailableDescription =>
      'Les créances n’ont pas pu être lues. Vérifiez votre connexion, puis réessayez.';

  @override
  String get finRecNoneTitle => 'Aucune créance';

  @override
  String get finRecNoneDescription =>
      'Toutes les ventes confirmées sont réglées. C’est la bonne nouvelle que cet écran peut donner.';

  @override
  String get finTotalDue => 'Total dû';

  @override
  String get finUnpaidSaleOne => '1 vente non soldée';

  @override
  String finUnpaidSalesMany(int count) {
    return '$count ventes non soldées';
  }

  @override
  String finRecIn(String currency) {
    return 'Créances en $currency';
  }

  @override
  String get finPaid => 'Réglé';

  @override
  String get finRemaining => 'Restant';

  @override
  String get finAge => 'Durée';

  @override
  String get finCustomer => 'Client';

  @override
  String get finQuantity => 'Quantité';

  @override
  String get finNumberOfTrays => 'Nombre d’alvéoles';

  @override
  String get finNumberOfHens => 'Nombre de poules';

  @override
  String get finNumberOfBags => 'Nombre de sacs';

  @override
  String get finNumberOfUnits => 'Nombre d’unités';

  @override
  String get finEnterQuantitySold => 'Indiquez la quantité vendue.';

  @override
  String get finSaleCorrectFailedAction => 'La vente n’a pas pu être corrigée.';

  @override
  String get finSaleSaveFailedAction => 'La vente n’a pas pu être enregistrée.';

  @override
  String get finCorrectSale => 'Corriger la vente';

  @override
  String get finNewSale => 'Nouvelle vente';

  @override
  String get finProduct => 'Produit';

  @override
  String finUnitPrice(String currency) {
    return 'Prix unitaire ($currency)';
  }

  @override
  String finTotalAmount(String currency) {
    return 'Montant total ($currency)';
  }

  @override
  String finStoredAs(String amount, String currency) {
    return 'Sera enregistré $amount $currency : le prix unitaire déduit est arrondi au centième.';
  }

  @override
  String get finCustomerNameHelper =>
      'Facultatif. Une vente au comptant peut rester anonyme.';

  @override
  String get finCustomerPhoneHelper => 'Utile pour relancer une créance.';

  @override
  String get finPaymentSection => 'Règlement';

  @override
  String finAlreadyPaid(String currency) {
    return 'Montant déjà réglé ($currency)';
  }

  @override
  String get finAlreadyPaidHelper =>
      'Laissez à zéro pour une vente entièrement à crédit.';

  @override
  String get finFullyPaid => 'Vente entièrement réglée.';

  @override
  String finStillDue(String amount, String currency) {
    return 'Reste dû : $amount $currency';
  }

  @override
  String get finSaleDate => 'Date de la vente';

  @override
  String get finSaveSale => 'Enregistrer la vente';

  @override
  String get finSaleLoading => 'Chargement des ventes';

  @override
  String get finSaleUnavailableTitle => 'Ventes indisponibles';

  @override
  String get finSaleUnavailableDescription =>
      'Les ventes n’ont pas pu être lues. Vérifiez votre connexion, puis réessayez.';

  @override
  String get finSaleNoneTitle => 'Aucune vente';

  @override
  String get finSaleNoneDescription =>
      'Œufs, poules de réforme, fiente. Le client se saisit au moment de la vente.';

  @override
  String get finRecordSale => 'Enregistrer une vente';

  @override
  String get finSaleShort => 'Vente';

  @override
  String finSoldTo(String customer) {
    return ', vendu à $customer';
  }

  @override
  String get finCancelSale => 'Annuler la vente';

  @override
  String get finCancelSaleQuestion => 'Annuler cette vente ?';

  @override
  String get finCancelSaleExplanation =>
      'Elle sortira du chiffre d’affaires et des créances, et ses encaissements seront annulés avec elle. Elle restera visible dans la liste : une vente ne s’efface pas, et son numéro de facture reste émis.';

  @override
  String get finSaleUpdateFailedAction => 'La vente n’a pas pu être modifiée.';

  @override
  String get finBadgeDraft => 'Brouillon';

  @override
  String get finBadgePaid => 'Payée';

  @override
  String get finBadgePartial => 'Partielle';

  @override
  String get finBadgeCredit => 'À crédit';

  @override
  String finQuantityOf(String quantity, String product) {
    return '$quantity de $product';
  }

  @override
  String finQuantityOfVowel(String quantity, String product) {
    return '$quantity d’$product';
  }

  @override
  String get usrRoleSupervisor => 'Responsable';

  @override
  String get usrRoleFarmManager => 'Gestionnaire';

  @override
  String get usrRoleUnknown => 'Rôle inconnu';

  @override
  String get usrStatusActive => 'Actif';

  @override
  String get usrStatusInvited => 'Invité';

  @override
  String get usrStatusSuspended => 'Suspendu';

  @override
  String get usrStatusDisabled => 'Désactivé';

  @override
  String get usrStatusUnknown => 'Statut inconnu';

  @override
  String get invStatusPending => 'En attente';

  @override
  String get invStatusAccepted => 'Acceptée';

  @override
  String get invStatusRevoked => 'Révoquée';

  @override
  String get invStatusExpired => 'Expirée';

  @override
  String get usrNoName => 'Membre sans nom';

  @override
  String get usrRepoSessionExpired =>
      'Votre session a expiré. Reconnectez-vous pour inviter.';

  @override
  String get usrRepoInviteFailed =>
      'L’invitation n’a pas pu être créée. Réessayez.';

  @override
  String get usrRepoUnreadable =>
      'L’invitation a peut-être été créée, mais la réponse du serveur est illisible. Vérifiez la liste avant de recommencer.';

  @override
  String get usrRepoDutiesNotRecorded =>
      'L’invitation a été annulée : le serveur n’a pas enregistré les gestes choisis. La fonction d’invitation doit être mise à jour avant de recommencer.';

  @override
  String get dutiesTitle => 'Gestes de saisie';

  @override
  String get dutiesHint =>
      'Chaque bloc ouvre ses gestes de saisie. Tout membre lit les données de ses fermes.';

  @override
  String get dutiesNone =>
      'Aucun geste de saisie : ce membre lit sans rien enregistrer.';

  @override
  String get dutyCollection => 'Collecte et cheptel';

  @override
  String get dutyInventory => 'Aliment et stocks';

  @override
  String get dutySales => 'Ventes et encaissements';

  @override
  String get dutyExpenses => 'Dépenses';

  @override
  String get accPasswordNotSaved =>
      'Votre mot de passe n’a pas pu être enregistré. Réessayez : c’est lui qui vous permettra de revenir.';

  @override
  String get accNameNotSaved =>
      'Votre nom n’a pas pu être enregistré. Réessayez : c’est lui qui signera vos saisies auprès de votre équipe.';

  @override
  String get accWrongAccount =>
      'Cette invitation ne concerne pas ce compte, ou elle n’existe plus. Vérifiez que vous êtes connecté avec l’adresse invitée.';

  @override
  String get accExpired =>
      'Cette invitation a expiré. Demandez-en une nouvelle au responsable de votre organisation.';

  @override
  String get accAlreadyUsed =>
      'Cette invitation a déjà été utilisée. Vous êtes sans doute déjà membre : connectez-vous simplement.';

  @override
  String get accOtherOrganisation =>
      'Ce compte appartient déjà à une autre organisation. Faites-vous retirer de celle-ci, ou utilisez une autre adresse.';

  @override
  String get accTitle => 'Votre invitation';

  @override
  String get accAddress => 'Adresse';

  @override
  String get accChecking => 'Vérification de votre invitation';

  @override
  String get accSignInRequiredTitle => 'Connexion requise';

  @override
  String get accSignInRequired =>
      'Ce lien n’a pas ouvert de session. Connectez-vous avec l’adresse invitée : votre invitation vous attend.';

  @override
  String get accCreateAccount => 'Créer votre compte';

  @override
  String get accPassword => 'Mot de passe';

  @override
  String accPasswordHelper(int count) {
    return '$count caractères au minimum. C’est lui qui vous permettra de revenir.';
  }

  @override
  String get accConfirmPassword => 'Confirmer le mot de passe';

  @override
  String get accCreateMyAccount => 'Créer mon compte';

  @override
  String get accJoin => 'Rejoindre';

  @override
  String get accWelcome => 'Bienvenue';

  @override
  String get accJoinedYours => 'Vous avez rejoint votre organisation.';

  @override
  String accJoinedNamed(String organisation) {
    return 'Vous avez rejoint $organisation.';
  }

  @override
  String get accOpenSpace => 'Ouvrir mon espace';

  @override
  String get accNotAccepted => 'Invitation non acceptée';

  @override
  String get invRoleFarmManagerDescription =>
      'Compte les œufs, tient les stocks, les ventes et les dépenses d’une ferme.';

  @override
  String get invRoleSupervisorDescription =>
      'Lit les indicateurs de toutes les fermes, gère le cheptel et invite les membres.';

  @override
  String get invChooseFarm => 'Choisissez la ferme de rattachement.';

  @override
  String get invFailedAction => 'L’invitation n’a pas pu être créée.';

  @override
  String get invErrSession =>
      'Votre session a expiré. Reconnectez-vous, puis réessayez.';

  @override
  String get invErrForbidden =>
      'Vous n’avez pas le droit d’inviter dans cette organisation.';

  @override
  String get invErrAlreadyMember =>
      'Cette adresse appartient déjà à un membre. Utilisez-en une autre, ou réactivez le compte existant depuis la liste.';

  @override
  String get invErrInvalidEmail =>
      'Cette adresse n’est pas valide. Vérifiez la saisie.';

  @override
  String get invErrQuota =>
      'Le quota de courriels est atteint pour le moment. Réessayez plus tard, ou transmettez le lien à la main.';

  @override
  String get invErrNotSent =>
      'Le courriel n’a pas pu partir. Transmettez le lien à la main.';

  @override
  String get invErrProvider =>
      'Le service d’envoi a refusé le message. Transmettez le lien à la main, et prévenez Wousson : le SMTP du projet est en cause.';

  @override
  String get invErrKey =>
      'Le service d’envoi a refusé notre clé. Transmettez le lien à la main, et prévenez Wousson.';

  @override
  String get invErrLink =>
      'L’adresse d’arrivée du lien n’est pas autorisée. Transmettez le lien à la main, et prévenez Wousson.';

  @override
  String get invErrMisconfigured =>
      'Le service d’invitation n’est pas configuré. Prévenez Wousson : ce n’est pas quelque chose que vous pouvez corriger.';

  @override
  String get invErrServer =>
      'L’invitation n’a pas pu être créée. Réessayez dans un moment.';

  @override
  String get invTitle => 'Inviter un membre';

  @override
  String get invEnterAddress => 'Saisissez une adresse.';

  @override
  String get invRole => 'Rôle';

  @override
  String get invSupervisorCoversAll =>
      'Un responsable couvre toutes les fermes de l’organisation.';

  @override
  String get invSend => 'Envoyer l’invitation';

  @override
  String get invSent => 'Invitation envoyée';

  @override
  String get invCreated => 'Invitation créée';

  @override
  String invEmailSent(String email) {
    return 'Un courriel a été envoyé à $email. Il contient le lien pour rejoindre votre organisation.';
  }

  @override
  String get invDone => 'Terminer';

  @override
  String invDelQuota(String email) {
    return 'Le quota de courriels est atteint : rien n’a été envoyé à $email. L’invitation existe, transmettez le lien ci-dessous.';
  }

  @override
  String invDelProvider(String email) {
    return 'Le service d’envoi a refusé le message : rien n’est parti vers $email. Vérifiez le SMTP du projet et le modèle « Invite user ». L’invitation existe, transmettez le lien ci-dessous.';
  }

  @override
  String invDelKey(String email) {
    return 'La clé serveur a été refusée : rien n’a été envoyé à $email. L’invitation existe, transmettez le lien ci-dessous.';
  }

  @override
  String invDelLink(String email) {
    return 'L’adresse d’arrivée du lien n’est pas autorisée par le projet : rien n’a été envoyé à $email. L’invitation existe, transmettez le lien ci-dessous.';
  }

  @override
  String invDelMisconfigured(String email) {
    return 'L’envoi de courriels n’est pas configuré : rien n’a été envoyé à $email. L’invitation existe, transmettez le lien ci-dessous.';
  }

  @override
  String invDelOther(String email) {
    return 'Le courriel n’a pas pu partir vers $email. L’invitation existe, transmettez le lien ci-dessous.';
  }

  @override
  String invLinkOnce(String date, String email) {
    return 'Ce lien ne sera plus affiché. Il expire le $date et ne fonctionne que pour $email.';
  }

  @override
  String get invCopyLink => 'Copier le lien';

  @override
  String get invLinkCopied => 'Lien copié';

  @override
  String get invFarmsUnreadable =>
      'Les fermes n’ont pas pu être lues. Sans elles, impossible de rattacher ce membre.';

  @override
  String get invNoFarm =>
      'Aucune ferme à proposer. Ouvrez-en une avant d’inviter un gestionnaire.';

  @override
  String get invAttachFarm => 'Ferme de rattachement';

  @override
  String get mbrRemoveQuestion => 'Retirer ce membre ?';

  @override
  String mbrRemoveExplanation(String name) {
    return '$name sortira de votre organisation et perdra tout accès. Ses saisies passées gardent son nom.\n\nPour lui rendre l’accès, il faudra une nouvelle invitation.';
  }

  @override
  String get mbrRemove => 'Retirer';

  @override
  String get mbrLastSupervisor =>
      'Cette organisation doit garder au moins un responsable actif. Nommez-en un autre avant de retirer celui-ci.';

  @override
  String get mbrOwnAccess =>
      'Vous ne pouvez pas réduire votre propre accès. Un autre responsable doit le faire.';

  @override
  String get mbrChangeFailedAction => 'La modification a échoué.';

  @override
  String get mbrOwnAccessShort =>
      'Vous ne pouvez pas réduire votre propre accès.';

  @override
  String get mbrLastSupervisorRole =>
      'Dernier responsable actif : son rôle ne peut pas changer tant qu’un autre n’a pas été nommé.';

  @override
  String get mbrDeactivate => 'Désactiver ce membre';

  @override
  String get mbrReactivate => 'Réactiver ce membre';

  @override
  String get mbrRemoveFromOrg => 'Retirer de l’organisation';

  @override
  String get mbrThisMember => 'Ce membre';

  @override
  String get mbrFarms => 'Fermes';

  @override
  String get mbrSupervisorSeesAll =>
      'Un responsable voit toutes les fermes de son organisation, rattachement ou non.';

  @override
  String get mbrSeesCheckedOnly =>
      'Ce membre ne voit que les fermes cochées ici.';

  @override
  String get teamLoading => 'Chargement de votre équipe';

  @override
  String get teamContextUnavailableTitle => 'Contexte indisponible';

  @override
  String get teamContextUnavailable =>
      'Impossible de déterminer votre organisation. Vérifiez votre connexion et réessayez.';

  @override
  String get teamNoOrgTitle => 'Aucune organisation';

  @override
  String get teamNoOrgPlatform =>
      'Votre compte administre la plateforme Wousson. Il n’est rattaché à aucune organisation cliente, et n’a donc aucune équipe à afficher.';

  @override
  String get teamNoOrg =>
      'Votre compte n’est rattaché à aucune organisation active. Contactez le responsable de votre ferme.';

  @override
  String get teamMembersLoading => 'Chargement des membres';

  @override
  String get teamMembersUnavailableTitle => 'Membres indisponibles';

  @override
  String get teamMembersUnavailable => 'La liste n’a pas pu être chargée.';

  @override
  String get teamNoMemberTitle => 'Aucun membre';

  @override
  String teamInviteColleagues(String organisation) {
    return 'Invitez vos collègues pour qu’ils rejoignent $organisation.';
  }

  @override
  String get teamYourOrganisation => 'votre organisation';

  @override
  String get teamNoActiveMember =>
      'Votre organisation ne compte aucun membre actif.';

  @override
  String get teamInviteMember => 'Inviter un membre';

  @override
  String get teamInvite => 'Inviter';

  @override
  String get teamMemberOne => '1 membre';

  @override
  String teamMembersMany(int count) {
    return '$count membres';
  }

  @override
  String teamMemberSince(String date) {
    return 'Membre depuis le $date';
  }

  @override
  String get teamInvitations => 'Invitations';

  @override
  String get teamNothingToPurge => 'Aucune invitation à effacer.';

  @override
  String get teamPurgedOne => '1 invitation effacée.';

  @override
  String teamPurgedMany(int count) {
    return '$count invitations effacées.';
  }

  @override
  String get teamPurgeFailedAction => 'La purge a échoué.';

  @override
  String teamPurgeClosed(int count) {
    return 'Effacer les $count closes';
  }

  @override
  String teamInvitationExpires(String role, String date) {
    return '$role, expire le $date';
  }

  @override
  String get teamRevoke => 'Révoquer';

  @override
  String get payStatusPending => 'En attente';

  @override
  String get payStatusProcessing => 'En cours';

  @override
  String get payStatusSucceeded => 'Réglé';

  @override
  String get payStatusFailed => 'Échoué';

  @override
  String get payStatusCancelled => 'Annulé';

  @override
  String get payStatusRefunded => 'Remboursé';

  @override
  String get payStatusExpired => 'Expiré';

  @override
  String get billPrepareFailed => 'Le paiement n’a pas pu être préparé.';

  @override
  String get billPrepareFailedAction => 'Le règlement n’a pas pu être préparé.';

  @override
  String get billLoading => 'Chargement de l’abonnement';

  @override
  String get billUnavailableTitle => 'Abonnement indisponible';

  @override
  String get billUnavailableDescription =>
      'L’état de votre abonnement n’a pas pu être lu. Vérifiez votre connexion, puis réessayez.';

  @override
  String get billChooseMethod => 'Choisir un moyen de paiement';

  @override
  String get billPayTitle => 'Régler votre abonnement';

  @override
  String get billOnlineClosed =>
      'Le paiement en ligne n’est pas encore ouvert. Pour régler ou prolonger votre abonnement, contactez l’équipe Wousson : la période est prolongée dès réception du règlement.';

  @override
  String billMethodUnavailable(String method) {
    return '$method, indisponible';
  }

  @override
  String billMethodPrice(String method, String price) {
    return '$method, $price';
  }

  @override
  String billPerMonthExclTax(String price) {
    return '$price HT par mois';
  }

  @override
  String get billMobileBrowserHint =>
      'Le paiement s’ouvre dans le navigateur de votre téléphone, sur une page sécurisée.';

  @override
  String get billConfirmingTitle => 'Paiement en cours de confirmation';

  @override
  String get billConfirmingBody =>
      'Nous attendons la confirmation du service de paiement. Votre abonnement sera mis à jour dès qu’elle sera arrivée, en général en quelques secondes.';

  @override
  String get billConfirmingLong =>
      'La confirmation prend plus de temps que d’habitude. Vous pouvez quitter cet écran : l’abonnement se mettra à jour dès que le paiement sera confirmé.';

  @override
  String get billCheckAgain => 'Vérifier à nouveau';

  @override
  String get billConfirmedTitle => 'Paiement confirmé';

  @override
  String get billConfirmedBody =>
      'Votre abonnement est à jour. La saisie est ouverte.';

  @override
  String get billOfflineTitle => 'Connexion perdue';

  @override
  String get billOfflineBody =>
      'Nous ne pouvons pas vérifier votre paiement : le réseau est coupé. S’il a été effectué, il n’est pas perdu. Vérifiez à nouveau une fois reconnecté.';

  @override
  String get billOverlayUnavailable =>
      'La page de paiement n’a pas pu s’ouvrir. Vérifiez votre connexion et désactivez un éventuel bloqueur de publicités, puis réessayez.';

  @override
  String get billDeclined =>
      'Le paiement n’a pas abouti. Vous pouvez réessayer.';

  @override
  String get billDismiss => 'Fermer';

  @override
  String get billExemptTitle => 'Accès offert';

  @override
  String get billExemptBody =>
      'Votre organisation bénéficie d’un accès offert par l’équipe Wousson. Aucun paiement n’est demandé et la saisie reste ouverte.';

  @override
  String get billManage => 'Gérer mon abonnement';

  @override
  String get billManageHint =>
      'Carte bancaire, factures, changement de formule et résiliation se gèrent sur une page de paiement sécurisée.';

  @override
  String get billPortalFailedAction =>
      'La page de gestion n’a pas pu être ouverte.';

  @override
  String get billPastDue => 'Paiement refusé';

  @override
  String billGraceUntil(String date) {
    return 'La saisie reste ouverte jusqu’au $date. Mettez à jour votre carte pour éviter la suspension.';
  }

  @override
  String get billInvoice => 'Facture';

  @override
  String billTrialUntil(String date) {
    return 'Essai jusqu’au $date';
  }

  @override
  String get billNoneTitle => 'Aucun abonnement';

  @override
  String get billNoneDescription =>
      'Votre organisation n’a pas encore d’abonnement. La saisie reste ouverte.';

  @override
  String get billSubscription => 'Abonnement';

  @override
  String get billEntrySuspended => 'Saisie suspendue';

  @override
  String get billActive => 'Actif';

  @override
  String billPeriodEnded(String date) {
    return 'Période terminée le $date';
  }

  @override
  String billValidUntil(String date) {
    return 'Valable jusqu’au $date';
  }

  @override
  String get billNoRenewal =>
      'Vous avez demandé à ne pas renouveler. La période en cours va à son terme.';

  @override
  String get billDataReadable =>
      'Vos données restent consultables. Réglez pour rouvrir la saisie.';

  @override
  String get billHistory => 'Historique';

  @override
  String get billSeeHistory => 'Historique des paiements';

  @override
  String get billHistoryEmptyTitle => 'Aucun paiement';

  @override
  String get billHistoryEmptyBody =>
      'Vos paiements d’abonnement apparaîtront ici.';

  @override
  String get navSubscriptionHistory => 'Historique des paiements';

  @override
  String get docInvoice => 'Facture';

  @override
  String get docReceipt => 'Reçu';

  @override
  String get docEntryVoucher => 'Bon d’entrée';

  @override
  String get docExitVoucher => 'Bon de sortie';

  @override
  String get docInvoiceHeading => 'FACTURE';

  @override
  String get docReceiptHeading => 'REÇU DE PAIEMENT';

  @override
  String get docEntryHeading => 'BON D’ENTRÉE';

  @override
  String get docExitHeading => 'BON DE SORTIE';

  @override
  String get docDraftSale =>
      'Cette vente est un brouillon : elle n’a pas encore de numéro de facture. Confirmez-la d’abord.';

  @override
  String get docCustomer => 'Client';

  @override
  String get docCashCustomer => 'Client comptant';

  @override
  String get docTotal => 'Total';

  @override
  String get docAmountPaid => 'Montant réglé';

  @override
  String get docAmountDue => 'Reste dû';

  @override
  String get docSettled => 'Soldé, plus rien dû';

  @override
  String get docObservation => 'Observation';

  @override
  String get docNoReceiptNumber =>
      'Cet encaissement n’a pas de numéro de reçu.';

  @override
  String get docReceivedFrom => 'Reçu de';

  @override
  String docPaymentForSaleOf(String date) {
    return 'Règlement sur vente du $date';
  }

  @override
  String docPaymentForInvoice(String number) {
    return 'Règlement de la facture $number';
  }

  @override
  String get docAmountReceived => 'Montant reçu';

  @override
  String get docPaymentMethod => 'Mode de règlement';

  @override
  String get docReference => 'Référence';

  @override
  String get docVoucherBeforeNumbering =>
      'Ce mouvement est antérieur à la numérotation des bons : il n’en a pas.';

  @override
  String get docMovementValue => 'Valeur du mouvement';

  @override
  String get docNature => 'Nature';

  @override
  String get docCorrection => 'Correction';

  @override
  String get docCancelledEarlier => 'Annule un mouvement antérieur';

  @override
  String get docEnteredBy => 'Saisi par';

  @override
  String get docReason => 'Motif';

  @override
  String docDateOn(String date) {
    return 'Le $date';
  }

  @override
  String docTaxId(String value) {
    return 'NIF : $value';
  }

  @override
  String docTradeRegister(String value) {
    return 'RCCM : $value';
  }

  @override
  String docTaxRegime(String value) {
    return 'Régime fiscal : $value';
  }

  @override
  String get docFarm => 'Ferme';

  @override
  String get docRecipient => 'Destinataire';

  @override
  String get docDesignation => 'Désignation';

  @override
  String get docQuantity => 'Quantité';

  @override
  String get docUnitPrice => 'Prix unitaire';

  @override
  String get docAmount => 'Montant';

  @override
  String get docSignCustomer => 'Le client';

  @override
  String get docSignDeliverer => 'Le livreur';

  @override
  String get docSignReceiver => 'Le receveur';

  @override
  String get docSignFarm => 'Pour l’exploitation';

  @override
  String docPageOf(int page, int pages) {
    return 'Page $page sur $pages';
  }

  @override
  String get docMissingLegalName => 'la raison sociale';

  @override
  String get docMissingTaxId => 'le NIF';

  @override
  String get docMissingTradeRegister => 'le RCCM';

  @override
  String get docMissingAddress => 'l’adresse';

  @override
  String get docPreparing => 'Préparation…';

  @override
  String get docNoIssuer =>
      'Aucune organisation rattachée à ce compte : il n’y a pas d’émetteur à inscrire sur la pièce.';

  @override
  String get docIncompleteMentions => 'Mentions légales incomplètes';

  @override
  String docMissingMentions(String items) {
    return 'Pièce émise sans $items : « Xxxxx » figure à la place. Complétez la fiche dans Paramètres, rubrique Entreprise : sans ces mentions, le document n’est pas opposable.';
  }

  @override
  String get docIssueFailedAction => 'La pièce n’a pas pu être émise.';

  @override
  String docAnd(String first, String last) {
    return '$first et $last';
  }

  @override
  String get platRepoOpenFailed =>
      'Le client n’a pas pu être ouvert. Réessayez.';

  @override
  String get platRepoUnreadable =>
      'Le client a peut-être été ouvert, mais la réponse du serveur est illisible. Vérifiez la liste des clients avant de recommencer.';

  @override
  String get platNoNameAccount => 'Compte sans nom';

  @override
  String get platFarmOne => '1 ferme';

  @override
  String platFarmsMany(int count) {
    return '$count fermes';
  }

  @override
  String platFarmsAndMembers(String farms, String members) {
    return '$farms, $members';
  }

  @override
  String get platFarmCreateFailedAction => 'La ferme n’a pas pu être créée.';

  @override
  String get platNewFarm => 'Nouvelle ferme';

  @override
  String get platFarmName => 'Nom de la ferme';

  @override
  String get platFarmNameRequired => 'Le nom de la ferme est obligatoire.';

  @override
  String get platCreateFarm => 'Créer la ferme';

  @override
  String get platLegalSaveFailedAction =>
      'L’identité légale n’a pas pu être enregistrée.';

  @override
  String get platLegalIdentity => 'Identité légale';

  @override
  String platLegalIntro(String organisation) {
    return 'Ces mentions s’impriment en tête des factures, des reçus et des bons de $organisation. Tant que la raison sociale, le NIF, le RCCM et l’adresse manquent, le client ne peut émettre aucune pièce.';
  }

  @override
  String get platLegalName => 'Raison sociale';

  @override
  String get platLegalNameHelper => 'Telle qu’elle figure au RCCM.';

  @override
  String get platLegalForm => 'Forme juridique';

  @override
  String get platLegalFormHelper =>
      'Entreprise individuelle, SARLU, SARL, GIE.';

  @override
  String get platTaxIdHelper => 'Numéro d’identification fiscale.';

  @override
  String get platTaxRegime => 'Régime fiscal';

  @override
  String get platTaxRegimeHelper => 'Tel que le centre des impôts l’a notifié.';

  @override
  String get platAddress => 'Adresse';

  @override
  String get platEmail => 'Courriel';

  @override
  String get platClientLoading => 'Chargement du client';

  @override
  String get platClientUnavailableTitle => 'Client indisponible';

  @override
  String get platClientUnavailable =>
      'La fiche n’a pas pu être lue. Vérifiez votre connexion, puis réessayez.';

  @override
  String get platClientNotFoundTitle => 'Client introuvable';

  @override
  String get platClientNotFound =>
      'Cette organisation n’existe plus, ou vous n’y avez pas accès.';

  @override
  String get platNoFarmInOrg =>
      'Aucune ferme. Une organisation sans ferme ne peut rien enregistrer.';

  @override
  String get platDeleteOrganisation => 'Supprimer cette organisation';

  @override
  String get platFarm => 'Ferme';

  @override
  String get platNameEmpty => 'Le nom ne peut pas être vide.';

  @override
  String get platNameSaveFailedAction => 'Le nom n’a pas pu être enregistré.';

  @override
  String get platOrganisationName => 'Nom de l’organisation';

  @override
  String get platOrganisationNameHelper =>
      'Il figure sur les documents et dans la facturation. Le changer ne renomme aucune ferme.';

  @override
  String get platEdit => 'Modifier';

  @override
  String get platComplete => 'Compléter';

  @override
  String get platCanIssue => 'Ce client peut émettre des pièces opposables.';

  @override
  String platCannotIssue(String items) {
    return 'Aucune pièce ne peut être émise : il manque $items.';
  }

  @override
  String get platSupervisor => 'Responsable';

  @override
  String get platSupervisorSubtitle =>
      'Il pilote l’organisation et invite son équipe';

  @override
  String get platNoActiveSupervisor =>
      'Aucun responsable actif. Personne ne peut inviter ni piloter cette organisation.';

  @override
  String get platReinviteSupervisor => 'Réinviter le responsable';

  @override
  String get platActive => 'Actif';

  @override
  String get platDisabled => 'Désactivé';

  @override
  String get platCopyAddress => 'Copier l’adresse';

  @override
  String get platAddressCopied => 'Adresse copiée';

  @override
  String get platDeactivate => 'Désactiver';

  @override
  String get platReactivate => 'Réactiver';

  @override
  String get platFarmActive => 'Active';

  @override
  String get platFarmClosed => 'Fermée';

  @override
  String get platRename => 'Renommer';

  @override
  String get platClose => 'Fermer';

  @override
  String get platReopen => 'Rouvrir';

  @override
  String get platDelete => 'Supprimer';

  @override
  String get platOrganisation => 'Organisation';

  @override
  String get platClientsLoading => 'Chargement des clients';

  @override
  String get platOrgsUnavailableTitle => 'Organisations indisponibles';

  @override
  String get platOrgsUnavailable =>
      'La liste des clients n’a pas pu être chargée.';

  @override
  String get platNoClientTitle => 'Aucun client';

  @override
  String get platNoClient =>
      'Ouvrez une première organisation cliente : sa ferme et son responsable seront créés avec elle.';

  @override
  String get platClientOrgOne => '1 organisation cliente';

  @override
  String platClientOrgsMany(int count) {
    return '$count organisations clientes';
  }

  @override
  String get platSeeFarmsAndSupervisor => 'Voir les fermes et le responsable';

  @override
  String get platNoActiveSupervisorShort =>
      'Aucun responsable actif. Personne ne peut inviter dans cette organisation.';

  @override
  String get platDeleteFailedAction => 'La suppression a échoué.';

  @override
  String get platDeleteForever => 'Supprimer définitivement';

  @override
  String get platDeleteFarmWarning =>
      'Toutes les collectes, ventes, dépenses, mouvements de stock et mouvements de cheptel de cette ferme seront effacés. Rien ne peut être rétabli.';

  @override
  String get platDeleteOrgWarning =>
      'Cette organisation, ses fermes et tous leurs enregistrements seront effacés. Les comptes des membres survivent, leur appartenance non. Rien ne peut être rétabli.';

  @override
  String get platRetypeFarmName =>
      'Recopiez le nom de la ferme pour confirmer.';

  @override
  String get platRetypeOrgName =>
      'Recopiez le nom de l’organisation pour confirmer.';

  @override
  String get platExactName => 'Nom exact';

  @override
  String get platFarmsLoading => 'Chargement des fermes';

  @override
  String get platFarmsUnavailableTitle => 'Fermes indisponibles';

  @override
  String get platListUnavailable =>
      'La liste n’a pas pu être lue. Vérifiez votre connexion, puis réessayez.';

  @override
  String get platNoFarmTitle => 'Aucune ferme';

  @override
  String get platNoFarmYet =>
      'Aucune organisation cliente n’a encore de ferme. Ouvrez-en une depuis la fiche d’une organisation.';

  @override
  String get platFarmsOnPlatformOne => '1 ferme sur la plateforme';

  @override
  String platFarmsOnPlatformMany(int count) {
    return '$count fermes sur la plateforme';
  }

  @override
  String get platPayment => 'Paiement';

  @override
  String get platNoSupervisor => 'Aucun responsable';

  @override
  String get platNoSubscription => 'Aucun abonnement';

  @override
  String get platFarmActiveLong => 'Ferme active';

  @override
  String get platFarmClosedLong => 'Ferme fermée';

  @override
  String get platSubUpToDate => 'À jour';

  @override
  String get platSubTrial => 'Période d’essai';

  @override
  String get platSubLate => 'En retard';

  @override
  String get platSubCancelled => 'Résilié';

  @override
  String get platSubActive => 'Actif';

  @override
  String get platSubUnpaid => 'Impayé';

  @override
  String get platSubsLoading => 'Chargement des abonnements';

  @override
  String get platSubsUnavailableTitle => 'Abonnements indisponibles';

  @override
  String get platNoSubYet =>
      'Aucune organisation cliente n’a encore d’abonnement enregistré.';

  @override
  String get platReadOnly =>
      'Lecture seule. Un abonnement change quand un paiement aboutit, jamais depuis cet écran.';

  @override
  String get platUnnamedOrg => 'Organisation sans nom';

  @override
  String get platTrial => 'Essai';

  @override
  String platPeriodUntil(String date) {
    return 'Période en cours jusqu’au $date';
  }

  @override
  String get platAuditLoading => 'Chargement du journal';

  @override
  String get platAuditUnavailableTitle => 'Journal indisponible';

  @override
  String get platAuditUnavailable =>
      'Le journal d’audit n’a pas pu être lu. Vérifiez votre connexion, puis réessayez.';

  @override
  String get platAuditEmptyTitle => 'Journal vide';

  @override
  String get platAuditEmpty => 'Aucune écriture tracée pour le moment.';

  @override
  String get platAuditTitle => 'Journal d’audit';

  @override
  String platAuditLatest(int count) {
    return '$count dernières écritures';
  }

  @override
  String get platProvisionFailedAction =>
      'L’organisation n’a pas pu être créée.';

  @override
  String get platOpenClient => 'Ouvrir un client';

  @override
  String get platProvisionIntro =>
      'L’organisation, sa première ferme et l’invitation de son responsable sont créées ensemble.';

  @override
  String get platOrgNameHint => 'Ferme avicole de Coyah';

  @override
  String get platNameRequired => 'Le nom est obligatoire.';

  @override
  String get platFirstFarm => 'Première ferme';

  @override
  String get platFirstFarmHelper =>
      'Facultatif. Le responsable pourra en créer d’autres.';

  @override
  String get platSupervisorAddress => 'Adresse du responsable';

  @override
  String get platSupervisorAddressHelper =>
      'Il recevra une invitation et gérera son équipe.';

  @override
  String get platOpenTheClient => 'Ouvrir le client';

  @override
  String platOrgOpened(String organisation) {
    return '$organisation est ouverte';
  }

  @override
  String platProvisionEmailSent(String email) {
    return 'Un courriel a été envoyé à $email. Il contient le lien pour rejoindre son organisation comme responsable.';
  }

  @override
  String get platLinkShownOnce => 'Ce lien ne sera plus affiché.';

  @override
  String get platReinviteFailedAction =>
      'L’invitation n’a pas pu être envoyée.';

  @override
  String get platReinviteRevokes =>
      'L’invitation précédente pour cette adresse est révoquée : son lien cesse de valoir dès que le nouveau part.';

  @override
  String get platAddressRequired => 'L’adresse est obligatoire.';

  @override
  String get platAddressInvalid => 'Cette adresse n’est pas valide.';

  @override
  String get platInvitationCreatedNotSent =>
      'Invitation créée, courriel non parti';

  @override
  String platReinviteEmailSent(String email, String organisation) {
    return 'Un courriel est parti vers $email. Il porte le lien qui lui fera rejoindre $organisation comme responsable.';
  }

  @override
  String get authNoSession => 'session absente de la réponse';

  @override
  String get billUnexpectedResponse =>
      'réponse inattendue du service de paiement';

  @override
  String get errorServerGeneric => 'Le serveur a refusé l’opération.';

  @override
  String get signInCreateAccount => 'Créer un compte';

  @override
  String get signupTitle => 'Créer votre compte';

  @override
  String get signupTrialHint => '14 jours d’essai, sans carte bancaire.';

  @override
  String signupPasswordTooShort(int count) {
    return 'Au moins $count caractères.';
  }

  @override
  String get signupAcceptTerms =>
      'J’accepte les conditions générales et la politique de confidentialité.';

  @override
  String get signupAcceptRequired =>
      'Acceptez les conditions d’utilisation pour créer votre compte.';

  @override
  String get signupButton => 'Créer mon compte';

  @override
  String get signupHaveAccount => 'J’ai déjà un compte';

  @override
  String get signupSentTitle => 'Vérifiez votre boîte';

  @override
  String signupSentMessage(String email) {
    return 'Si $email n’a pas encore de compte confirmé, un lien de confirmation vient d’y partir. Ouvrez-le, puis connectez-vous avec votre mot de passe.';
  }

  @override
  String get signupTermsOutdated =>
      'Les conditions d’utilisation ont changé pendant que vous remplissiez le formulaire. Relisez-les, puis acceptez-les de nouveau.';

  @override
  String get signupPasswordRefused =>
      'Ce mot de passe est refusé. Choisissez-en un autre.';

  @override
  String get signupNotSentAction => 'L’inscription n’a pas pu être envoyée.';

  @override
  String get signupNotSentLater =>
      'L’inscription n’a pas pu aboutir. Réessayez dans un moment.';

  @override
  String get signupConfirming => 'Confirmation de votre adresse…';

  @override
  String get signupConfirmedTitle => 'Adresse confirmée';

  @override
  String get signupConfirmedMessage =>
      'Connectez-vous avec votre mot de passe pour créer votre ferme.';

  @override
  String get signupInvalidLink =>
      'Ce lien a expiré ou a déjà servi. Connectez-vous : si votre adresse est déjà confirmée, vous entrerez. Sinon, inscrivez-vous de nouveau avec la même adresse, un nouveau lien partira.';

  @override
  String get signupConfirmFailedAction => 'La confirmation a échoué.';

  @override
  String get signupConfirmLater =>
      'La confirmation n’a pas pu aboutir. Réessayez dans un moment.';

  @override
  String get legalTitle => 'Conditions d’utilisation';

  @override
  String get legalMessage =>
      'Pour continuer, lisez et acceptez les conditions générales et la politique de confidentialité en vigueur.';

  @override
  String get legalAccept => 'J’accepte';

  @override
  String get onboardingTitle => 'Votre ferme';

  @override
  String get onboardingHint =>
      'Trois noms, et vous saisissez. Vos 14 jours d’essai commencent maintenant.';

  @override
  String get onboardingFullName =>
      'Votre nom, tel qu’il figurera sur vos saisies';

  @override
  String get onboardingOrganizationName => 'Nom de votre exploitation';

  @override
  String get onboardingFarmName => 'Nom de la ferme';

  @override
  String get onboardingFieldRequired => 'Ce champ est obligatoire.';

  @override
  String get onboardingCreate => 'Commencer';

  @override
  String get onboardingCreateFailedAction => 'La ferme n’a pas pu être créée.';

  @override
  String get firstStepsTitle => 'Premiers pas';

  @override
  String get firstStepsSubtitle =>
      'Deux gestes, et vos indicateurs se remplissent.';

  @override
  String get firstStepsFlock => 'Enregistrer votre cheptel de départ';

  @override
  String get firstStepsCollection => 'Saisir votre première collecte';

  @override
  String get firstStepsTeam => 'Inviter votre équipe';

  @override
  String get firstStepsOptional => 'Facultatif, si quelqu’un saisit avec vous';

  @override
  String get subBannerTrialOverTitle => 'Votre essai est terminé';

  @override
  String get subBannerLapsedTitle => 'Votre abonnement est échu';

  @override
  String get subBannerLockedPay =>
      'Vos données restent consultables. La saisie reprend dès le règlement : écrivez-nous ou appelez-nous.';

  @override
  String get subBannerLockedTellManager =>
      'Vos données restent consultables. La saisie reprendra quand le responsable de votre organisation aura réglé l’abonnement.';

  @override
  String get subBannerPastDueTitle => 'Le dernier paiement a été refusé';

  @override
  String subBannerGracePay(String date) {
    return 'La saisie reste ouverte jusqu’au $date. Mettez à jour votre carte depuis l’abonnement.';
  }

  @override
  String subBannerGraceTellManager(String date) {
    return 'La saisie reste ouverte jusqu’au $date. Le responsable de votre organisation doit mettre à jour le paiement.';
  }

  @override
  String get subBannerSeeSubscription => 'Voir l’abonnement';

  @override
  String get subBannerWhatsapp => 'Écrire sur WhatsApp';

  @override
  String get subBannerWhatsappMessage =>
      'Bonjour, je souhaite régler mon abonnement Wousson.';

  @override
  String get subBannerCall => 'Appeler';

  @override
  String get subBannerTrialLastDay => 'Dernier jour d’essai.';

  @override
  String subBannerTrialDaysLeft(int days) {
    return 'Plus que $days jours d’essai.';
  }

  @override
  String get signupTooManyRequests =>
      'Trop de demandes pour cette adresse. Patientez quelques minutes, puis réessayez.';

  @override
  String get signInWelcome => 'Bienvenue sur Wousson';

  @override
  String get signInPrompt => 'Connectez-vous pour accéder à votre espace.';

  @override
  String get homeHello => 'Bonjour';

  @override
  String get homeIntro => 'Voici l’état de votre ferme aujourd’hui.';

  @override
  String homeEggsOn(String day) {
    return 'Œufs du $day';
  }

  @override
  String get homeVsDayBefore => 'par rapport à la veille';

  @override
  String get homeVsWeekBefore => 'par rapport à la semaine dernière';

  @override
  String get homeNoComparison => 'Pas de point de comparaison';

  @override
  String get homeHeadcount => 'Effectif';

  @override
  String get homeProduction => 'Production d’œufs';

  @override
  String get homeLast7Days => '7 derniers jours';

  @override
  String get homeNoCollectionInWindow => 'Aucune collecte sur la période.';

  @override
  String get homeChartLabel => 'Œufs produits et taux de ponte, jour par jour';

  @override
  String get homeFinance => 'Situation financière';

  @override
  String get homeSeeDetail => 'Voir le détail';

  @override
  String get homeActivities => 'Dernières activités';

  @override
  String get homeNoActivity => 'Aucun geste enregistré pour le moment.';

  @override
  String get homeActCollection => 'Collecte des œufs';

  @override
  String homeEggsCount(String eggs) {
    return '$eggs œufs';
  }

  @override
  String get homeYesterday => 'Hier';

  @override
  String get signInNewHere => 'Nouveau sur Wousson ?';

  @override
  String get homePeriod => 'Période';

  @override
  String get homeVsSamePeriodLastMonth =>
      'par rapport à la même période du mois dernier';

  @override
  String get homeVsSamePeriodLastYear =>
      'par rapport à la même période de l’année dernière';

  @override
  String homeDeathsIn(String count, String period) {
    return '$count morts $period';
  }

  @override
  String homeOneDeathIn(String period) {
    return '1 mort $period';
  }

  @override
  String homeNoDeathsIn(String period) {
    return 'Aucun mort $period';
  }

  @override
  String homeEggsIn(String period) {
    return 'Œufs produits, $period';
  }

  @override
  String homeMarginIn(String period) {
    return 'Marge, $period';
  }

  @override
  String homeTrayCostIn(String period) {
    return 'Coût d’une alvéole, $period';
  }

  @override
  String get stocksItemsCount => 'Articles';

  @override
  String get stocksAlertsCount => 'Alertes de stock';

  @override
  String get stocksRecentExitsCount => 'Sorties sur 7 jours';

  @override
  String get invReason => 'Motif';

  @override
  String get invAllReasons => 'Tous les motifs';

  @override
  String get invPeriod => 'Période';

  @override
  String get invPeriod7 => '7 derniers jours';

  @override
  String get invPeriod30 => '30 derniers jours';

  @override
  String get invPeriod90 => '90 derniers jours';

  @override
  String get invPeriodAll => 'Tout l’historique';

  @override
  String get invExitsNoMatch => 'Aucune sortie ne correspond à ces filtres.';

  @override
  String invExitsNoneShown(int total) {
    return 'Aucune sortie affichée sur $total';
  }

  @override
  String invExitsShowingOne(int from, int to, int total) {
    return 'Affichage de $from à $to sur $total sortie';
  }

  @override
  String invExitsShowingMany(int from, int to, int total) {
    return 'Affichage de $from à $to sur $total sorties';
  }

  @override
  String invExitsLimit(int count) {
    return 'Seules les $count sorties les plus récentes sont lues.';
  }

  @override
  String invExceedsStock(String requested, String available, String unit) {
    return 'La quantité demandée ($requested $unit) dépasse le stock disponible ($available $unit).';
  }

  @override
  String get homeCardEggs => 'Œufs produits';

  @override
  String get homeCardLaying => 'Taux de ponte';

  @override
  String get homeCardHeadcount => 'Effectif';

  @override
  String get homeCardMargin => 'Marge';

  @override
  String get homeCardProduction => 'Production d’œufs';

  @override
  String get homeCardFinance => 'Situation financière';

  @override
  String get homeCardWatch => 'À surveiller';

  @override
  String get homeCardTrayCost => 'Coût par alvéole';

  @override
  String get homeCardActivity => 'Dernières activités';

  @override
  String get homeCustomize => 'Personnaliser';

  @override
  String get homeCustomizeTitle => 'Personnaliser l’accueil';

  @override
  String get homeCustomizeHint =>
      'Cochez les cartes à afficher, et faites-les glisser pour les ordonner.';

  @override
  String get homeCustomizeReset => 'Rétablir l’ordre d’origine';

  @override
  String get homeCustomizeAtLeastOne => 'Gardez au moins une carte visible.';

  @override
  String get homeCustomizeSaveFailedAction =>
      'La disposition de l’accueil n’a pas pu être enregistrée.';

  @override
  String get homeCustomizeMove => 'Déplacer';

  @override
  String get invMvOpening => 'Stock initial';

  @override
  String get stkDetailTitle => 'Détail du mouvement';

  @override
  String get stkDirection => 'Sens';

  @override
  String get stkEntry => 'Entrée';

  @override
  String get stkExit => 'Sortie';

  @override
  String get stkDestination => 'Destination';

  @override
  String get stkOccurredOn => 'Date du mouvement';

  @override
  String get stkRecordedAt => 'Enregistré le';

  @override
  String get stkOrigin => 'Origine';

  @override
  String get stkOriginExpense => 'Dépense';

  @override
  String get stkOriginManual => 'Manuel';

  @override
  String get stkAuthor => 'Auteur';

  @override
  String get stkUnitCost => 'Coût unitaire';

  @override
  String stkPerUnit(String amount, String unit) {
    return '$amount par $unit';
  }

  @override
  String get stkNote => 'Note ou justification';

  @override
  String get stkVoucher => 'Bon';

  @override
  String get stkLinked => 'Mouvements liés';

  @override
  String get stkFromExpenseHint =>
      'Ce mouvement vient d’une dépense. Il se corrige ou s’annule depuis Dépenses, qui reste la référence comptable.';

  @override
  String get stkSeeExpense => 'Voir les dépenses';

  @override
  String get stkCorrect => 'Corriger';

  @override
  String get stkCancel => 'Annuler le mouvement';

  @override
  String stkCancellationOf(String reason) {
    return 'Annulation : $reason';
  }

  @override
  String stkCorrectionOf(String reason) {
    return 'Correction : $reason';
  }

  @override
  String get stkPurchaseFromExpense => 'Achat par dépense';

  @override
  String get stkStatusCorrected => 'Corrigé';

  @override
  String get stkStatusCancelled => 'Annulé';

  @override
  String stkPackagingContainer(
    String count,
    String containers,
    String size,
    String unit,
  ) {
    return '$count $containers de $size $unit';
  }

  @override
  String get stkBags => 'Sacs';

  @override
  String get stkCans => 'Bidons';

  @override
  String get stkLinkedPurchase => 'Achat lié';

  @override
  String get stkTotalAmount => 'Montant total';

  @override
  String get stkPackaging => 'Conditionnement';

  @override
  String get stkReceived => 'Quantité reçue';

  @override
  String get stkStatus => 'Statut';

  @override
  String get stkExpenseCancelled => 'Dépense annulée';

  @override
  String get stkOriginal => 'Saisie d’origine';

  @override
  String get stkCancelTitle => 'Annuler ce mouvement';

  @override
  String get stkCorrectTitle => 'Corriger ce mouvement';

  @override
  String get stkCancelExplanation =>
      'Le mouvement reste dans l’historique, marqué annulé. Un mouvement inverse compense son effet actuel, corrections comprises. Une annulation ne se fait qu’une fois.';

  @override
  String get stkCorrectExplanation =>
      'Saisissez la quantité réelle. La différence s’enregistre dans un mouvement lié ; la saisie d’origine reste telle quelle.';

  @override
  String stkRealQuantity(String unit) {
    return 'Quantité réelle ($unit)';
  }

  @override
  String get stkJustification => 'Justification';

  @override
  String get stkJustificationRequired =>
      'Obligatoire : elle reste dans l’historique.';

  @override
  String get stkCancelFailedAction =>
      'L’annulation n’a pas pu être enregistrée.';

  @override
  String get stkCorrectFailedAction =>
      'La correction n’a pas pu être enregistrée.';

  @override
  String get stkAll => 'Tous';

  @override
  String get stkEntries => 'Entrées';

  @override
  String get stkExits => 'Sorties';

  @override
  String get stkHistoryTitle => 'Historique des mouvements';

  @override
  String get stkHistorySubtitle =>
      'Entrées et sorties, les plus récentes d’abord';

  @override
  String get stkSearch => 'Rechercher un article ou une note';

  @override
  String get stkAllItems => 'Tous les articles';

  @override
  String get stkShowMore => 'Afficher plus';

  @override
  String stkRecordedOn(String date) {
    return 'saisi le $date';
  }

  @override
  String get stocksPageSubtitle => 'Gestion des stocks, entrées et sorties';

  @override
  String get stkSelectedItem => 'Article sélectionné';

  @override
  String get stkSeeDetail => 'Détail et historique';

  @override
  String get stkNoMovementYet => 'Aucun mouvement enregistré pour l’instant.';

  @override
  String get stkNoMatch => 'Aucun mouvement ne correspond à ces filtres.';

  @override
  String get finOptional => 'Facultatif.';

  @override
  String get finFeedPurchaseIncomplete =>
      'Choisissez l’article et décrivez ce qui a été livré.';

  @override
  String get finFeedCorrectionHelper =>
      'Obligatoire. Une quantité différente s’enregistre en stock par différence ; un montant seul n’y touche pas.';

  @override
  String get finFeedPurchaseSave => 'Enregistrer, l’aliment entre en stock';

  @override
  String get finFeedItem => 'Article d’aliment';

  @override
  String get finFeedPackaging => 'Livré en';

  @override
  String finFeedQuantity(String unit) {
    return 'Quantité ($unit)';
  }

  @override
  String get finFeedContainerCount => 'Nombre de contenants';

  @override
  String finFeedContainerSize(String unit) {
    return 'Contenance de chacun ($unit)';
  }

  @override
  String get finFeedContainerSizeHelper =>
      'Un format courant, ou une autre contenance.';

  @override
  String get finFeedReceivedUnknown => 'Quantité reçue : à compléter.';

  @override
  String finFeedReceived(String quantity) {
    return 'Entrera en stock : $quantity';
  }

  @override
  String get finFeedUnitCostUnknown => 'Coût unitaire : saisissez le montant.';

  @override
  String finFeedUnitCost(String cost) {
    return 'Coût unitaire : $cost';
  }

  @override
  String get finFeedCancelExplanation =>
      'La dépense reste au journal, annulée. Le stock rend ce que l’achat a fait entrer, ce qui est refusé si l’aliment a déjà été consommé. Une annulation ne se fait qu’une fois et ne se rétablit pas.';

  @override
  String get delTitle => 'Supprimer l’organisation';

  @override
  String get delExplain =>
      'Toutes les fermes et toutes les saisies de l’organisation seront effacées, sans retour possible.';

  @override
  String delExplainDelay(int days) {
    return 'Après votre demande, vous gardez $days jours pour l’annuler.';
  }

  @override
  String get delAction => 'Demander la suppression';

  @override
  String get delPasswordPrompt =>
      'Saisissez votre mot de passe pour confirmer la demande.';

  @override
  String get delPassword => 'Mot de passe';

  @override
  String get delConfirm => 'Confirmer la demande';

  @override
  String get delPasswordWrong => 'Mot de passe incorrect.';

  @override
  String delPending(String date) {
    return 'La suppression est demandée. L’organisation sera effacée à partir du $date.';
  }

  @override
  String get delCancelAction => 'Annuler la demande';

  @override
  String get delCancelled => 'La demande de suppression est annulée.';

  @override
  String get delStatusFailedAction =>
      'L’état de la demande n’a pas pu être lu.';

  @override
  String get delRequestFailedAction => 'La demande n’a pas pu être envoyée.';

  @override
  String get delCancelFailedAction => 'L’annulation a échoué.';

  @override
  String get delBannerTitle => 'Suppression de l’organisation demandée';

  @override
  String delBannerManager(String date) {
    return 'Toutes les données seront effacées à partir du $date. Vous pouvez encore annuler.';
  }

  @override
  String delBannerMember(String date) {
    return 'Toutes les données seront effacées à partir du $date. Seul le responsable peut annuler.';
  }

  @override
  String get delBannerSee => 'Voir la demande';

  @override
  String get accDeleteTitle => 'Supprimer mon compte';

  @override
  String get accDeleteExplain =>
      'Vous quittez l’organisation, et votre adresse, votre mot de passe, votre téléphone et votre photo sont effacés tout de suite, sans retour possible. Votre nom reste sur les saisies que vous avez faites.';

  @override
  String get accDeleteAction => 'Supprimer mon compte';

  @override
  String get accDeletePasswordPrompt =>
      'Saisissez votre mot de passe pour supprimer votre compte.';

  @override
  String get accDeleteConfirm => 'Supprimer définitivement';

  @override
  String get accDeleteFailedAction => 'Le compte n’a pas pu être supprimé.';

  @override
  String get navSteering => 'Pilotage';

  @override
  String get navDashboard => 'Tableau de bord';

  @override
  String get notifDelete => 'Supprimer';

  @override
  String get notifDeleteFailed =>
      'L’alerte n’a pas pu être supprimée. Vérifiez votre connexion, puis réessayez.';

  @override
  String get dashLoading => 'Chargement du tableau de bord';

  @override
  String get dashUnavailableTitle => 'Tableau de bord indisponible';

  @override
  String get dashCustomers => 'Clients';

  @override
  String get dashCustomersTotal => 'Organisations';

  @override
  String get dashNew30d => 'Nouveaux sur 30 jours';

  @override
  String dashPrevious30d(int count) {
    return '$count sur les 30 jours précédents.';
  }

  @override
  String get dashActivated => 'Activés';

  @override
  String get dashActive7d => 'Actifs sur 7 jours';

  @override
  String get dashActive30d => 'Actifs sur 30 jours';

  @override
  String get dashPaying => 'Payants';

  @override
  String get dashFarms => 'Fermes ouvertes';

  @override
  String get dashMembers => 'Membres actifs';

  @override
  String get dashCustomersNote =>
      'Activé : une première collecte enregistrée. Actif : au moins une saisie sur la période.';

  @override
  String get dashSubscriptions => 'Abonnements';

  @override
  String get dashTrialing => 'En essai';

  @override
  String get dashSubActive => 'Actifs';

  @override
  String get dashPastDue => 'En relance';

  @override
  String get dashLocked => 'En lecture seule';

  @override
  String get dashTrialsEnding => 'Essais finissant sous 7 jours';

  @override
  String get dashCancelling => 'Résiliations programmées';

  @override
  String get dashNoSubscription => 'Sans abonnement';

  @override
  String get dashRevenueTitle => 'Ventes';

  @override
  String dashRevenueIn(String currency) {
    return 'Ventes en $currency';
  }

  @override
  String get dashMrr => 'Revenu mensuel récurrent';

  @override
  String get dashThisMonth => 'Encaissé ce mois-ci';

  @override
  String get dashLastMonth => 'Encaissé le mois dernier';

  @override
  String get dashTotalCollected => 'Total encaissé';

  @override
  String dashPaymentsCount(int count) {
    return '$count règlement(s) encaissé(s) depuis l’ouverture. Ci-dessous, les douze derniers mois.';
  }

  @override
  String get dashNoRevenue =>
      'Aucun règlement d’abonnement encaissé pour le moment.';

  @override
  String dashRefunds(int count) {
    return '$count règlement(s) remboursé(s), hors de ces totaux.';
  }

  @override
  String get dashSignups => 'Inscriptions sur douze mois';

  @override
  String get dashUsage => 'Usage sur 30 jours';

  @override
  String get dashUsageNote => 'Des nombres de saisies, jamais leur contenu.';

  @override
  String get dashCollections => 'Collectes';

  @override
  String get dashLivestockEvents => 'Événements de cheptel';

  @override
  String get dashInventoryMovements => 'Mouvements de stock';

  @override
  String get dashSales => 'Ventes saisies';

  @override
  String get dashExpenses => 'Dépenses saisies';

  @override
  String get dashRecentPayments => 'Derniers règlements';

  @override
  String get settingsTabCompany => 'Entreprise';

  @override
  String get companyTitle => 'Fiche de l’entreprise';

  @override
  String get companyHint =>
      'Ces mentions figurent en tête de vos factures, reçus et bons. Une mention vide s’imprime « Xxxxx ». Chaque changement est conservé dans le journal.';

  @override
  String get companyLoading => 'Chargement de la fiche…';

  @override
  String get companyUnavailable => 'Fiche indisponible';

  @override
  String get companyUnavailableDescription =>
      'La fiche de l’entreprise n’a pas pu être lue. Vérifiez votre connexion.';

  @override
  String companyMissing(String items) {
    return 'Il manque encore $items : vos pièces ne sont pas opposables tant qu’elles portent « Xxxxx ».';
  }

  @override
  String get companySectionIdentity => 'IDENTITÉ LÉGALE';

  @override
  String get companySectionContact => 'COORDONNÉES';

  @override
  String get companyLegalName => 'Raison sociale';

  @override
  String get companyLegalForm => 'Forme juridique';

  @override
  String get companyLegalFormHint =>
      'Par exemple : SARL, SA, entreprise individuelle';

  @override
  String get companyTaxId => 'NIF (numéro d’identification fiscale)';

  @override
  String get companyTradeRegister => 'RCCM';

  @override
  String get companyTaxRegime => 'Régime fiscal';

  @override
  String get companyAddress => 'Adresse';

  @override
  String get companyPhone => 'Téléphone';

  @override
  String get companyEmail => 'Adresse électronique';

  @override
  String get companySaved =>
      'Fiche enregistrée. Les prochaines pièces la porteront.';

  @override
  String get finCulledCount => 'Pondeuses qui quittent le cheptel';

  @override
  String get finCulledCountHelper =>
      'Elles sortent de l’effectif avec la vente. Annuler la vente les y remet.';

  @override
  String get finEnterCulledCount =>
      'Indiquez combien de pondeuses quittent le cheptel.';

  @override
  String get finFeedConsumed => 'Aliment consommé';

  @override
  String get finOtherCosts => 'Autres dépenses';

  @override
  String get finRearingLine => 'Élevage des poussins';

  @override
  String get finCharges => 'Charges';

  @override
  String get finExpensesPaid => 'Dépenses payées, achats d’aliment compris';

  @override
  String get finFeedPurchasesInStock => 'Dont achats d’aliment entrés en stock';

  @override
  String finUnvaluedFeed(String quantity) {
    return '$quantity d’aliment sortis sans prix d’achat connu : comptés à zéro. Saisissez un prix sur le stock initial pour les valoriser.';
  }

  @override
  String finCostBasis(String feed, String other) {
    return 'Aliment compté quand il est consommé, pas quand il est acheté : $feed d’aliment, $other d’autres dépenses.';
  }

  @override
  String feedRationSuggestion(String quantity, String unit, String birds) {
    return 'Ration du jour : $quantity $unit pour $birds';
  }

  @override
  String get invStateNoStockYet => 'Pas encore de stock';

  @override
  String stkVoucherInRow(String number) {
    return 'Bon $number : touchez la ligne pour l’imprimer';
  }

  @override
  String docDownloaded(String file) {
    return 'Pièce téléchargée : $file. Ouvrez-la pour l’imprimer ou l’envoyer.';
  }

  @override
  String finEggStock(String trays) {
    return 'Œufs disponibles à cette date : $trays alvéoles';
  }

  @override
  String get finEggStockExceeded =>
      'Cette vente dépasse les œufs ramassés : elle ne peut pas être enregistrée. Réduisez la quantité ou enregistrez d’abord la collecte.';

  @override
  String get stkOriginAuto => 'Ration automatique';

  @override
  String get finBadgeCancelled => 'Annulée';

  @override
  String get finProofTitle => 'Justificatifs';

  @override
  String get finProofOpen => 'Voir les justificatifs';

  @override
  String get finProofAdd => 'Ajouter une photo';

  @override
  String get finProofCamera => 'Prendre une photo';

  @override
  String get finProofGallery => 'Choisir dans la galerie';

  @override
  String get finProofNone => 'Aucun justificatif pour cette dépense.';

  @override
  String get finProofRemove => 'Retirer';

  @override
  String get finProofRemoveConfirm =>
      'Retirer ce justificatif ? Le retrait est inscrit au journal.';

  @override
  String get finProofTooLarge =>
      'Cette image pèse plus de 3 Mo. Choisissez une image plus légère.';

  @override
  String get finProofLimit => 'Cinq justificatifs au plus par dépense.';

  @override
  String get finProofClosedMonth =>
      'Mois clôturé : les justificatifs s’ajoutent encore, mais ne se retirent plus.';

  @override
  String get finProofNotRemovable => 'Ce justificatif ne peut pas être retiré.';

  @override
  String get finProofUploadFailed => 'Le justificatif n’a pas pu être envoyé.';

  @override
  String get finProofRemoveFailed => 'Le justificatif n’a pas pu être retiré.';

  @override
  String get finProofLoadFailed =>
      'Les justificatifs n’ont pas pu être lus. Vérifiez votre connexion, puis réessayez.';

  @override
  String finProofUnsent(int count) {
    return 'Dépense enregistrée. Photos non envoyées : $count. Ajoutez-les depuis la liste des dépenses.';
  }

  @override
  String get filterWithoutProof => 'Sans justificatif';

  @override
  String get finExpAllHaveProof =>
      'Toutes les dépenses de la période ont leur justificatif.';

  @override
  String get navContacts => 'Carnet';

  @override
  String get ctcNew => 'Nouvelle fiche';

  @override
  String get ctcEdit => 'Modifier la fiche';

  @override
  String get ctcSave => 'Enregistrer la fiche';

  @override
  String get ctcSaveFailed => 'La fiche n’a pas pu être enregistrée.';

  @override
  String get ctcEnterName => 'Indiquez le nom.';

  @override
  String get ctcChooseRole =>
      'Une fiche est cliente, fournisseuse, ou les deux.';

  @override
  String get ctcPhoneInvalid =>
      'Ce numéro n’est pas valide. Indiquez-le avec son indicatif, par exemple +224 622 12 34 56.';

  @override
  String ctcPhoneHelper(String code) {
    return 'Un numéro local reçoit $code.';
  }

  @override
  String get ctcPhoneHelperNoCode =>
      'Avec l’indicatif du pays, par exemple +224.';

  @override
  String ctcPhoneShared(String name) {
    return 'Ce numéro est déjà sur la fiche « $name ». Vous pouvez enregistrer quand même, ou les fusionner depuis le carnet.';
  }

  @override
  String get ctcLocality => 'Localité';

  @override
  String get ctcNotes => 'Notes';

  @override
  String get ctcRoleCustomer => 'Client';

  @override
  String get ctcRoleSupplier => 'Fournisseur';

  @override
  String get ctcArchived => 'Archivée';

  @override
  String ctcLinksSalesNamed(String name) {
    return 'Les ventes au nom de « $name » seront rattachées à cette fiche.';
  }

  @override
  String ctcCreateNamed(String name) {
    return 'Créer la fiche « $name »';
  }

  @override
  String get ctcUnlink => 'Retirer la fiche';

  @override
  String get ctcCustomerHelper =>
      'Tapez les premières lettres. Une vente à crédit demande une fiche.';

  @override
  String get ctcCreditNeedsContact =>
      'Il reste un montant à régler : choisissez ou créez la fiche du client.';

  @override
  String get ctcSearch => 'Rechercher un nom ou un numéro';

  @override
  String get ctcFilterAll => 'Tous';

  @override
  String get ctcFilterCustomers => 'Clients';

  @override
  String get ctcFilterSuppliers => 'Fournisseurs';

  @override
  String get ctcFilterArchived => 'Archivées';

  @override
  String get ctcUnavailableTitle => 'Carnet indisponible';

  @override
  String get ctcUnavailableDescription =>
      'Le carnet n’a pas pu être lu. Vérifiez votre connexion, puis réessayez.';

  @override
  String get ctcNone => 'Aucune fiche';

  @override
  String get ctcNoneDescription =>
      'Clients et fournisseurs : créez une fiche ici, ou directement depuis une vente ou une dépense.';

  @override
  String get ctcNoMatch => 'Aucune fiche ne correspond';

  @override
  String get ctcNoMatchDescription =>
      'Essayez un autre nom, ou retirez un filtre.';

  @override
  String get ctcFoundInSales => 'Clients trouvés dans vos ventes';

  @override
  String get ctcFoundInSalesHelp =>
      'Ces noms ont été tapés sur des ventes. Touchez-en un pour créer sa fiche : elle reprendra ses ventes.';

  @override
  String ctcSalesCount(int count) {
    return 'Ventes : $count';
  }

  @override
  String ctcSalesAndDue(int count, String amount) {
    return 'Ventes : $count. Reste dû : $amount';
  }

  @override
  String get ctcArchive => 'Archiver';

  @override
  String get ctcRestore => 'Rétablir';

  @override
  String get ctcMerge => 'Fusionner avec une autre fiche';

  @override
  String ctcMergePick(String name) {
    return 'Quelle fiche fondre dans « $name » ?';
  }

  @override
  String ctcMergeConfirm(String absorbed, String kept) {
    return 'Les ventes et dépenses de « $absorbed » passeront à « $kept », puis « $absorbed » disparaîtra. C’est définitif.';
  }

  @override
  String get ctcDelete => 'Effacer la fiche';

  @override
  String ctcDeleteConfirm(String name) {
    return 'Effacer la fiche « $name » ?';
  }

  @override
  String get ctcDeleteLinked =>
      'Cette fiche est rattachée à des ventes ou des dépenses : elle ne s’efface pas. Archivez-la.';

  @override
  String get ctcAsCustomer => 'Comme client';

  @override
  String get ctcAsSupplier => 'Comme fournisseur';

  @override
  String get ctcNoSales => 'Aucune vente rattachée à cette fiche.';

  @override
  String get ctcNoExpenses => 'Aucune dépense rattachée à cette fiche.';

  @override
  String get ctcSalesHistory => 'Ventes';

  @override
  String get ctcOutstanding => 'Reste dû';

  @override
  String get ctcTotalBought => 'Total acheté';

  @override
  String get ctcLastSale => 'Dernier achat';

  @override
  String get ctcAverageTrayPrice => 'Prix moyen de l’alvéole';

  @override
  String ctcAveragePricePer(String unit) {
    return 'Prix moyen par $unit';
  }

  @override
  String ctcLastPricePer(String unit) {
    return 'Dernier prix par $unit';
  }

  @override
  String get navContactCard => 'Fiche';

  @override
  String get remindAction => 'Relancer';

  @override
  String get remindPreparing => 'Préparation…';

  @override
  String get remindNoPhone =>
      'Ajoutez un numéro à la fiche pour relancer ce client.';

  @override
  String get remindNothingDue => 'Ce client ne doit rien dans vos fermes.';

  @override
  String get remindChooseChannel => 'Relancer par';

  @override
  String get remindWhatsapp => 'WhatsApp';

  @override
  String get remindSms => 'SMS';

  @override
  String remindRecentWarning(String name) {
    return '$name a déjà été relancé il y a moins de 24 heures. Relancer quand même ?';
  }

  @override
  String get remindAnyway => 'Relancer quand même';

  @override
  String get remindFailed =>
      'La relance n’a pas pu être notée. Rien n’a été ouvert.';

  @override
  String get remindOpenFailed =>
      'La relance est notée, mais l’application de messagerie ne s’est pas ouverte.';

  @override
  String remindGreeting(String name) {
    return 'Bonjour $name,';
  }

  @override
  String get remindIntro => 'Sauf erreur de notre part, il reste à régler :';

  @override
  String remindLine(String date, String farm, String amount) {
    return '$date, $farm : $amount';
  }

  @override
  String remindTotal(String amount) {
    return 'Total : $amount';
  }

  @override
  String get remindClosing => 'Merci de nous dire quand vous pourrez régler.';

  @override
  String get remindWhenToday => 'aujourd’hui';

  @override
  String get remindWhenYesterday => 'hier';

  @override
  String remindWhenDays(int count) {
    return 'il y a $count jours';
  }

  @override
  String remindLast(String when) {
    return 'Relancé $when';
  }

  @override
  String remindLastBy(String when, String author) {
    return 'Relancé $when par $author';
  }

  @override
  String get waSection => 'Saisir par WhatsApp';

  @override
  String get waNotOpen => 'La saisie par WhatsApp n’est pas encore ouverte.';

  @override
  String get waUnreadable =>
      'Impossible de savoir si un numéro est relié. Réessayez plus tard.';

  @override
  String get waExplain =>
      'Reliez votre numéro WhatsApp pour saisir la collecte, la mortalité ou la sortie d’aliment en écrivant à Wousson, sans ouvrir l’application.';

  @override
  String get waLink => 'Relier mon WhatsApp';

  @override
  String waCodeShown(String code) {
    return 'Votre code : $code';
  }

  @override
  String get waCodeHelp =>
      'Envoyez « WOUSSON » suivi du code depuis le WhatsApp à relier, dans les 15 minutes. Le bouton l’écrit pour vous.';

  @override
  String get waOpen => 'Ouvrir WhatsApp';

  @override
  String get waLinkedCheck => 'J’ai envoyé le code';

  @override
  String waLinkedTo(String phone) {
    return 'Relié au $phone';
  }

  @override
  String get waLinkedHelp =>
      'Écrivez à Wousson sur WhatsApp pour saisir la collecte, la mortalité ou la sortie d’aliment. Chaque saisie se confirme avant d’être enregistrée.';

  @override
  String get waUnlink => 'Délier ce numéro';

  @override
  String get waFailed => 'L’opération n’a pas abouti.';

  @override
  String get navWhatsapp => 'WhatsApp';

  @override
  String get waDeskLoading => 'Chargement des conversations';

  @override
  String get waDeskUnavailableTitle => 'Conversations indisponibles';

  @override
  String get waDeskUnavailable =>
      'Les conversations WhatsApp n’ont pas pu être lues. Vérifiez votre connexion, puis réessayez.';

  @override
  String get waDeskEmptyTitle => 'Aucune conversation';

  @override
  String get waDeskEmpty =>
      'Les messages reçus par l’assistant WhatsApp apparaîtront ici.';

  @override
  String get waDeskStatusToHandle => 'À traiter';

  @override
  String get waDeskStatusAuto => 'Assistant';

  @override
  String get waDeskStatusClosed => 'Close';

  @override
  String get waDeskLinked => 'Compte relié';

  @override
  String waDeskUnmatched(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count messages non compris',
      one: '$count message non compris',
    );
    return '$_temp0';
  }

  @override
  String get waDeskMessagesLoading => 'Chargement des échanges';

  @override
  String get waDeskMessagesUnavailableTitle => 'Échanges indisponibles';

  @override
  String get waDeskMessagesUnavailable =>
      'Les échanges n’ont pas pu être lus. Vérifiez votre connexion, puis réessayez.';

  @override
  String get waDeskMessagesEmpty => 'Aucun échange dans cette conversation.';

  @override
  String get waDeskNotFoundTitle => 'Conversation introuvable';

  @override
  String get waDeskNotFound =>
      'Elle a pu être effacée : rien ne se garde au-delà de 90 jours.';

  @override
  String get waDeskSourceUser => 'Interlocuteur';

  @override
  String get waDeskSourceBot => 'Assistant';

  @override
  String get waDeskSourceAdmin => 'Équipe Wousson';

  @override
  String get waDeskNotUnderstood => 'Non compris';

  @override
  String get waDeskClose => 'Clore';

  @override
  String get waDeskCloseFailed => 'La conversation n’a pas pu être close.';

  @override
  String get waDeskReplyLabel => 'Votre réponse';

  @override
  String get waDeskSend => 'Envoyer';

  @override
  String get waDeskWindowClosed =>
      'Fenêtre fermée : le dernier message date de plus de 24 heures. Répondez par e-mail.';

  @override
  String get waDeskReplyFailed => 'La réponse n’a pas pu être envoyée.';

  @override
  String get waDeskReplyForbidden => 'Réservé à l’équipe Wousson.';

  @override
  String get waDeskReplySendFailed =>
      'WhatsApp n’a pas accepté le message. Réessayez dans un instant.';

  @override
  String get expExport => 'Exporter';

  @override
  String get expMonthlyReportPdf => 'Bilan du mois (PDF)';

  @override
  String get expMonthCsv => 'Écritures du mois (CSV)';

  @override
  String expYearCsv(int year) {
    return 'Écritures de $year (CSV)';
  }

  @override
  String get expFailed => 'L’export n’a pas pu être préparé.';

  @override
  String get expStatement => 'Relevé de compte';

  @override
  String expStatementAsOf(String date) {
    return 'Au $date';
  }

  @override
  String get expStatementHeading => 'RELEVÉ DE COMPTE';

  @override
  String get expStatementSales => 'Ventes non soldées';

  @override
  String get expStatementFile => 'releve';

  @override
  String get expMonthlyReportHeading => 'BILAN MENSUEL';

  @override
  String get expMonthlyReportFile => 'bilan';

  @override
  String get expLedgerFile => 'ecritures';

  @override
  String get expProvisional => 'Mois non clôturé, chiffres provisoires.';

  @override
  String get expMonthFigures => 'Chiffres du mois';

  @override
  String get expNotAvailable => 'Non disponible';

  @override
  String get expTotal => 'Total';

  @override
  String get expKindSale => 'Vente';

  @override
  String get expKindPayment => 'Encaissement';

  @override
  String get expKindExpense => 'Dépense';

  @override
  String get expColType => 'Type';

  @override
  String get expColDate => 'Date';

  @override
  String get expColFarm => 'Ferme';

  @override
  String get expColCategory => 'Catégorie';

  @override
  String get expColDescription => 'Désignation';

  @override
  String get expColParty => 'Client ou fournisseur';

  @override
  String get expColQuantity => 'Quantité';

  @override
  String get expColUnit => 'Unité';

  @override
  String get expColUnitPrice => 'Prix unitaire';

  @override
  String get expColAmount => 'Montant';

  @override
  String get expColCurrency => 'Devise';

  @override
  String get expColStatus => 'Statut';

  @override
  String get expColDocument => 'N° de pièce';

  @override
  String get expColMethod => 'Mode de règlement';

  @override
  String billPayPrice(String price) {
    return 'Payer $price';
  }

  @override
  String get billOpenFailed =>
      'Le paiement n’a pas pu s’ouvrir. Réessayez dans un instant.';

  @override
  String billPaymentLine(String date, String formula) {
    return '$formula, le $date';
  }

  @override
  String get billFormulaMonthly => 'Mensuelle';

  @override
  String get billFormulaYearly => 'Annuelle';

  @override
  String get subBannerLockedPayOnline =>
      'Vos données restent consultables. Réglez votre abonnement pour reprendre la saisie.';

  @override
  String get finExpContactNotLinked =>
      'Dépense enregistrée. Elle n’a pas pu être rattachée à la fiche du fournisseur : reprenez-la depuis la liste des dépenses.';

  @override
  String get billTrial => 'Essai';

  @override
  String get dateInFutureRefused => 'Une date future n’est pas acceptée.';

  @override
  String get invNoEntryYet => 'Aucune entrée';

  @override
  String get lsNoteHintCulling => 'Acheteur, motif de la réforme.';

  @override
  String get lsNoteHintOther => 'Observations.';

  @override
  String get remindNothingDueYet => 'Rien à relancer : ce client ne doit rien.';
}
