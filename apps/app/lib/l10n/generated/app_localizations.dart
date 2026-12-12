import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_fr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('fr'),
  ];

  /// No description provided for @settingsTabLanguage.
  ///
  /// In fr, this message translates to:
  /// **'Langue'**
  String get settingsTabLanguage;

  /// No description provided for @languageTitle.
  ///
  /// In fr, this message translates to:
  /// **'Langue de l’application'**
  String get languageTitle;

  /// No description provided for @languageNotSaved.
  ///
  /// In fr, this message translates to:
  /// **'La langue a changé sur cet appareil, mais votre compte ne l’a pas enregistrée. Vérifiez votre connexion, puis choisissez-la de nouveau.'**
  String get languageNotSaved;

  /// No description provided for @languageMenuTooltip.
  ///
  /// In fr, this message translates to:
  /// **'Changer de langue'**
  String get languageMenuTooltip;

  /// No description provided for @settingsTabProfile.
  ///
  /// In fr, this message translates to:
  /// **'Mon profil'**
  String get settingsTabProfile;

  /// No description provided for @settingsTabSecurity.
  ///
  /// In fr, this message translates to:
  /// **'Sécurité'**
  String get settingsTabSecurity;

  /// No description provided for @settingsTabNotifications.
  ///
  /// In fr, this message translates to:
  /// **'Notifications'**
  String get settingsTabNotifications;

  /// No description provided for @settingsTabOperations.
  ///
  /// In fr, this message translates to:
  /// **'Exploitation'**
  String get settingsTabOperations;

  /// No description provided for @settingsTabBilling.
  ///
  /// In fr, this message translates to:
  /// **'Abonnement'**
  String get settingsTabBilling;

  /// No description provided for @emailLabel.
  ///
  /// In fr, this message translates to:
  /// **'Adresse e-mail'**
  String get emailLabel;

  /// No description provided for @emailRequired.
  ///
  /// In fr, this message translates to:
  /// **'Saisissez votre adresse.'**
  String get emailRequired;

  /// No description provided for @emailInvalid.
  ///
  /// In fr, this message translates to:
  /// **'Cette adresse ne semble pas valide.'**
  String get emailInvalid;

  /// No description provided for @passwordLabel.
  ///
  /// In fr, this message translates to:
  /// **'Mot de passe'**
  String get passwordLabel;

  /// No description provided for @passwordRequired.
  ///
  /// In fr, this message translates to:
  /// **'Saisissez votre mot de passe.'**
  String get passwordRequired;

  /// No description provided for @passwordShow.
  ///
  /// In fr, this message translates to:
  /// **'Afficher'**
  String get passwordShow;

  /// No description provided for @passwordHide.
  ///
  /// In fr, this message translates to:
  /// **'Masquer'**
  String get passwordHide;

  /// No description provided for @cancel.
  ///
  /// In fr, this message translates to:
  /// **'Annuler'**
  String get cancel;

  /// No description provided for @serverUnreachable.
  ///
  /// In fr, this message translates to:
  /// **'Serveur injoignable. Vérifiez votre connexion et réessayez.'**
  String get serverUnreachable;

  /// No description provided for @signInButton.
  ///
  /// In fr, this message translates to:
  /// **'Se connecter'**
  String get signInButton;

  /// No description provided for @signInRejected.
  ///
  /// In fr, this message translates to:
  /// **'Adresse ou mot de passe incorrect.'**
  String get signInRejected;

  /// No description provided for @signInFailed.
  ///
  /// In fr, this message translates to:
  /// **'Connexion impossible. {reason}'**
  String signInFailed(String reason);

  /// No description provided for @signInLinkUnusable.
  ///
  /// In fr, this message translates to:
  /// **'Lien inutilisable'**
  String get signInLinkUnusable;

  /// No description provided for @signInForgotPassword.
  ///
  /// In fr, this message translates to:
  /// **'Mot de passe oublié ?'**
  String get signInForgotPassword;

  /// No description provided for @resetTitle.
  ///
  /// In fr, this message translates to:
  /// **'Mot de passe oublié'**
  String get resetTitle;

  /// No description provided for @resetIntro.
  ///
  /// In fr, this message translates to:
  /// **'Saisissez l’adresse de votre compte. Vous recevrez un lien pour choisir un nouveau mot de passe.'**
  String get resetIntro;

  /// No description provided for @resetSend.
  ///
  /// In fr, this message translates to:
  /// **'Envoyer le lien'**
  String get resetSend;

  /// No description provided for @resetSentTitle.
  ///
  /// In fr, this message translates to:
  /// **'Vérifiez vos courriels'**
  String get resetSentTitle;

  /// No description provided for @resetSentMessage.
  ///
  /// In fr, this message translates to:
  /// **'Si un compte existe pour {email}, un lien vient d’y être envoyé. Il expire au bout d’une heure.'**
  String resetSentMessage(String email);

  /// No description provided for @resetSentDelay.
  ///
  /// In fr, this message translates to:
  /// **'Le courriel peut mettre quelques minutes à arriver, et finir dans les indésirables.'**
  String get resetSentDelay;

  /// No description provided for @resetDone.
  ///
  /// In fr, this message translates to:
  /// **'Terminer'**
  String get resetDone;

  /// No description provided for @navAccount.
  ///
  /// In fr, this message translates to:
  /// **'Compte'**
  String get navAccount;

  /// No description provided for @navCollection.
  ///
  /// In fr, this message translates to:
  /// **'Collecte'**
  String get navCollection;

  /// No description provided for @navStock.
  ///
  /// In fr, this message translates to:
  /// **'Stocks'**
  String get navStock;

  /// No description provided for @navSales.
  ///
  /// In fr, this message translates to:
  /// **'Ventes'**
  String get navSales;

  /// No description provided for @navExpenses.
  ///
  /// In fr, this message translates to:
  /// **'Dépenses'**
  String get navExpenses;

  /// No description provided for @navFlock.
  ///
  /// In fr, this message translates to:
  /// **'Effectif'**
  String get navFlock;

  /// No description provided for @navFinances.
  ///
  /// In fr, this message translates to:
  /// **'Finances'**
  String get navFinances;

  /// No description provided for @navFarm.
  ///
  /// In fr, this message translates to:
  /// **'Ferme'**
  String get navFarm;

  /// No description provided for @navOrganisation.
  ///
  /// In fr, this message translates to:
  /// **'Organisation'**
  String get navOrganisation;

  /// No description provided for @navHome.
  ///
  /// In fr, this message translates to:
  /// **'Accueil'**
  String get navHome;

  /// No description provided for @navFeedStock.
  ///
  /// In fr, this message translates to:
  /// **'Stock d’aliment'**
  String get navFeedStock;

  /// No description provided for @navMoney.
  ///
  /// In fr, this message translates to:
  /// **'Argent'**
  String get navMoney;

  /// No description provided for @homeLayingRateOn.
  ///
  /// In fr, this message translates to:
  /// **'Taux de ponte, {day}'**
  String homeLayingRateOn(String day);

  /// No description provided for @homeNoLayingYet.
  ///
  /// In fr, this message translates to:
  /// **'Aucune collecte sur les sept derniers jours.'**
  String get homeNoLayingYet;

  /// No description provided for @homeEggsToday.
  ///
  /// In fr, this message translates to:
  /// **'Œufs du jour'**
  String get homeEggsToday;

  /// No description provided for @homeTraysAndUnits.
  ///
  /// In fr, this message translates to:
  /// **'{trays} alvéoles et {units} œufs'**
  String homeTraysAndUnits(String trays, String units);

  /// No description provided for @homeLayersAndChicks.
  ///
  /// In fr, this message translates to:
  /// **'{layers} pondeuses, {chicks} poussins'**
  String homeLayersAndChicks(String layers, String chicks);

  /// No description provided for @homeToWatch.
  ///
  /// In fr, this message translates to:
  /// **'À surveiller'**
  String get homeToWatch;

  /// No description provided for @homeNothingToWatch.
  ///
  /// In fr, this message translates to:
  /// **'Rien à signaler pour le moment.'**
  String get homeNothingToWatch;

  /// No description provided for @homeSeeAlerts.
  ///
  /// In fr, this message translates to:
  /// **'Toutes les alertes'**
  String get homeSeeAlerts;

  /// No description provided for @homeUnreadable.
  ///
  /// In fr, this message translates to:
  /// **'Lecture impossible'**
  String get homeUnreadable;

  /// No description provided for @feedStockEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Aucun aliment n’est déclaré pour cette ferme.'**
  String get feedStockEmpty;

  /// No description provided for @feedStockNoRation.
  ///
  /// In fr, this message translates to:
  /// **'Ration non déclarée : autonomie non calculée'**
  String get feedStockNoRation;

  /// No description provided for @moneyCostPerTray.
  ///
  /// In fr, this message translates to:
  /// **'Coût d’une alvéole'**
  String get moneyCostPerTray;

  /// No description provided for @moneyCostPerTrayHint.
  ///
  /// In fr, this message translates to:
  /// **'Dépenses des pondeuses et dépenses communes de la période, rapportées aux alvéoles produites.'**
  String get moneyCostPerTrayHint;

  /// No description provided for @navProduction.
  ///
  /// In fr, this message translates to:
  /// **'Production'**
  String get navProduction;

  /// No description provided for @navCustomers.
  ///
  /// In fr, this message translates to:
  /// **'Clients'**
  String get navCustomers;

  /// No description provided for @navCustomer.
  ///
  /// In fr, this message translates to:
  /// **'Client'**
  String get navCustomer;

  /// No description provided for @navFarms.
  ///
  /// In fr, this message translates to:
  /// **'Fermes'**
  String get navFarms;

  /// No description provided for @navSupport.
  ///
  /// In fr, this message translates to:
  /// **'Support'**
  String get navSupport;

  /// No description provided for @navPayment.
  ///
  /// In fr, this message translates to:
  /// **'Paiement'**
  String get navPayment;

  /// No description provided for @navSettings.
  ///
  /// In fr, this message translates to:
  /// **'Paramètres'**
  String get navSettings;

  /// No description provided for @navHelpCentre.
  ///
  /// In fr, this message translates to:
  /// **'Centre d’aide'**
  String get navHelpCentre;

  /// No description provided for @navUserGuide.
  ///
  /// In fr, this message translates to:
  /// **'Guide d’utilisation'**
  String get navUserGuide;

  /// No description provided for @navAboutWousson.
  ///
  /// In fr, this message translates to:
  /// **'À propos de Wousson'**
  String get navAboutWousson;

  /// No description provided for @navContact.
  ///
  /// In fr, this message translates to:
  /// **'Contact'**
  String get navContact;

  /// No description provided for @navLegalNotice.
  ///
  /// In fr, this message translates to:
  /// **'Mentions légales'**
  String get navLegalNotice;

  /// No description provided for @navPrivacy.
  ///
  /// In fr, this message translates to:
  /// **'Confidentialité'**
  String get navPrivacy;

  /// No description provided for @navTermsShort.
  ///
  /// In fr, this message translates to:
  /// **'Conditions générales'**
  String get navTermsShort;

  /// No description provided for @navLivestock.
  ///
  /// In fr, this message translates to:
  /// **'Cheptel'**
  String get navLivestock;

  /// No description provided for @navArrivals.
  ///
  /// In fr, this message translates to:
  /// **'Arrivages'**
  String get navArrivals;

  /// No description provided for @navMovements.
  ///
  /// In fr, this message translates to:
  /// **'Mouvements'**
  String get navMovements;

  /// No description provided for @navLaying.
  ///
  /// In fr, this message translates to:
  /// **'Ponte'**
  String get navLaying;

  /// No description provided for @navCollections.
  ///
  /// In fr, this message translates to:
  /// **'Collectes'**
  String get navCollections;

  /// No description provided for @navHistory.
  ///
  /// In fr, this message translates to:
  /// **'Historique'**
  String get navHistory;

  /// No description provided for @navDeaths.
  ///
  /// In fr, this message translates to:
  /// **'Mortalités'**
  String get navDeaths;

  /// No description provided for @navMortality.
  ///
  /// In fr, this message translates to:
  /// **'Mortalité'**
  String get navMortality;

  /// No description provided for @navOverview.
  ///
  /// In fr, this message translates to:
  /// **'Vue d’ensemble'**
  String get navOverview;

  /// No description provided for @navReceivables.
  ///
  /// In fr, this message translates to:
  /// **'Créances'**
  String get navReceivables;

  /// No description provided for @navMargins.
  ///
  /// In fr, this message translates to:
  /// **'Marges'**
  String get navMargins;

  /// No description provided for @navMonthlyReport.
  ///
  /// In fr, this message translates to:
  /// **'Bilan mensuel'**
  String get navMonthlyReport;

  /// No description provided for @navUsers.
  ///
  /// In fr, this message translates to:
  /// **'Utilisateurs'**
  String get navUsers;

  /// No description provided for @navPlatform.
  ///
  /// In fr, this message translates to:
  /// **'Plateforme'**
  String get navPlatform;

  /// No description provided for @navSubscription.
  ///
  /// In fr, this message translates to:
  /// **'Abonnement'**
  String get navSubscription;

  /// No description provided for @navAlerts.
  ///
  /// In fr, this message translates to:
  /// **'Alertes'**
  String get navAlerts;

  /// No description provided for @navMyProfile.
  ///
  /// In fr, this message translates to:
  /// **'Mon profil'**
  String get navMyProfile;

  /// No description provided for @navHelpAndSupport.
  ///
  /// In fr, this message translates to:
  /// **'Aide et support'**
  String get navHelpAndSupport;

  /// No description provided for @navPrivacyPolicy.
  ///
  /// In fr, this message translates to:
  /// **'Politique de confidentialité'**
  String get navPrivacyPolicy;

  /// No description provided for @navTermsOfUse.
  ///
  /// In fr, this message translates to:
  /// **'Conditions d’utilisation'**
  String get navTermsOfUse;

  /// No description provided for @navSignOut.
  ///
  /// In fr, this message translates to:
  /// **'Déconnexion'**
  String get navSignOut;

  /// No description provided for @navSignOutFailed.
  ///
  /// In fr, this message translates to:
  /// **'La déconnexion a échoué.'**
  String get navSignOutFailed;

  /// No description provided for @navExpandMenu.
  ///
  /// In fr, this message translates to:
  /// **'Déployer le menu'**
  String get navExpandMenu;

  /// No description provided for @navCollapseMenu.
  ///
  /// In fr, this message translates to:
  /// **'Réduire le menu'**
  String get navCollapseMenu;

  /// No description provided for @navContactWousson.
  ///
  /// In fr, this message translates to:
  /// **'Contacter Wousson'**
  String get navContactWousson;

  /// No description provided for @commonRetry.
  ///
  /// In fr, this message translates to:
  /// **'Réessayer'**
  String get commonRetry;

  /// No description provided for @commonLoading.
  ///
  /// In fr, this message translates to:
  /// **'Chargement'**
  String get commonLoading;

  /// No description provided for @commonClose.
  ///
  /// In fr, this message translates to:
  /// **'Fermer'**
  String get commonClose;

  /// No description provided for @commonDecrease.
  ///
  /// In fr, this message translates to:
  /// **'Diminuer'**
  String get commonDecrease;

  /// No description provided for @commonIncrease.
  ///
  /// In fr, this message translates to:
  /// **'Augmenter'**
  String get commonIncrease;

  /// No description provided for @commonCounterAtMost.
  ///
  /// In fr, this message translates to:
  /// **'Ramené à {maximum}, le maximum possible ici.'**
  String commonCounterAtMost(int maximum);

  /// No description provided for @commonCounterAtLeast.
  ///
  /// In fr, this message translates to:
  /// **'Ramené à {minimum}, le minimum possible ici.'**
  String commonCounterAtLeast(int minimum);

  /// No description provided for @commonPercent.
  ///
  /// In fr, this message translates to:
  /// **'{value} %'**
  String commonPercent(int value);

  /// No description provided for @commonSignOut.
  ///
  /// In fr, this message translates to:
  /// **'Se déconnecter'**
  String get commonSignOut;

  /// No description provided for @routerUnknownTitle.
  ///
  /// In fr, this message translates to:
  /// **'Adresse inconnue'**
  String get routerUnknownTitle;

  /// No description provided for @routerUnknownDescription.
  ///
  /// In fr, this message translates to:
  /// **'Cette adresse ne correspond à aucune page de Wousson. Le lien est peut-être incomplet.'**
  String get routerUnknownDescription;

  /// No description provided for @routerUnknownAction.
  ///
  /// In fr, this message translates to:
  /// **'Aller à la connexion'**
  String get routerUnknownAction;

  /// No description provided for @routerNoAccessTitle.
  ///
  /// In fr, this message translates to:
  /// **'Aucun accès'**
  String get routerNoAccessTitle;

  /// No description provided for @routerNoAccessDescription.
  ///
  /// In fr, this message translates to:
  /// **'Votre compte existe mais n’est rattaché à aucune ferme active. Contactez le responsable de votre organisation.'**
  String get routerNoAccessDescription;

  /// No description provided for @errorOfflineTitle.
  ///
  /// In fr, this message translates to:
  /// **'Serveur injoignable'**
  String get errorOfflineTitle;

  /// No description provided for @errorOfflineDescription.
  ///
  /// In fr, this message translates to:
  /// **'L’application a besoin du réseau pour enregistrer. Vérifiez votre connexion, puis réessayez sans quitter cet écran.'**
  String get errorOfflineDescription;

  /// No description provided for @errorTechnicalDetail.
  ///
  /// In fr, this message translates to:
  /// **'Détail technique'**
  String get errorTechnicalDetail;

  /// No description provided for @errorServiceNoResponse.
  ///
  /// In fr, this message translates to:
  /// **'{action} Le service n’a pas répondu.'**
  String errorServiceNoResponse(String action);

  /// No description provided for @errorFileNotProcessed.
  ///
  /// In fr, this message translates to:
  /// **'{action} Le fichier n’a pas pu être traité.'**
  String errorFileNotProcessed(String action);

  /// No description provided for @errorNetwork.
  ///
  /// In fr, this message translates to:
  /// **'{action} Le serveur n’est pas joignable. Vérifiez votre connexion, puis réessayez.'**
  String errorNetwork(String action);

  /// No description provided for @errorUnexpected.
  ///
  /// In fr, this message translates to:
  /// **'{action} Réessayez ; si cela se reproduit, signalez-le à Wousson.'**
  String errorUnexpected(String action);

  /// No description provided for @errorForbidden.
  ///
  /// In fr, this message translates to:
  /// **'Vous n’avez pas le droit d’effectuer cette opération.'**
  String get errorForbidden;

  /// No description provided for @errorConflict.
  ///
  /// In fr, this message translates to:
  /// **'{action} Cet enregistrement existe déjà.'**
  String errorConflict(String action);

  /// No description provided for @errorMissing.
  ///
  /// In fr, this message translates to:
  /// **'{action} L’élément visé n’existe pas, ou il est encore rattaché à autre chose.'**
  String errorMissing(String action);

  /// No description provided for @errorValidation.
  ///
  /// In fr, this message translates to:
  /// **'{action} Une valeur saisie ne convient pas.'**
  String errorValidation(String action);

  /// No description provided for @errorBusinessRule.
  ///
  /// In fr, this message translates to:
  /// **'{action} Une règle de gestion s’y oppose.'**
  String errorBusinessRule(String action);

  /// No description provided for @siteLinkNotOpened.
  ///
  /// In fr, this message translates to:
  /// **'Page non ouverte'**
  String get siteLinkNotOpened;

  /// No description provided for @siteNotConfigured.
  ///
  /// In fr, this message translates to:
  /// **'L’adresse du site Wousson n’est pas configurée dans cette installation. Signalez-le au responsable de votre organisation.'**
  String get siteNotConfigured;

  /// No description provided for @siteBrowserNotOpenedAt.
  ///
  /// In fr, this message translates to:
  /// **'Le navigateur ne s’est pas ouvert. La page reste accessible à l’adresse {address}'**
  String siteBrowserNotOpenedAt(String address);

  /// No description provided for @siteBrowserNotOpened.
  ///
  /// In fr, this message translates to:
  /// **'Le navigateur ne s’est pas ouvert. Réessayez.'**
  String get siteBrowserNotOpened;

  /// No description provided for @unitTray.
  ///
  /// In fr, this message translates to:
  /// **'Alvéole'**
  String get unitTray;

  /// No description provided for @unitTrayPlural.
  ///
  /// In fr, this message translates to:
  /// **'Alvéoles'**
  String get unitTrayPlural;

  /// No description provided for @unitPiece.
  ///
  /// In fr, this message translates to:
  /// **'Unité'**
  String get unitPiece;

  /// No description provided for @unitPiecePlural.
  ///
  /// In fr, this message translates to:
  /// **'Unités'**
  String get unitPiecePlural;

  /// No description provided for @unitHen.
  ///
  /// In fr, this message translates to:
  /// **'Poule'**
  String get unitHen;

  /// No description provided for @unitHenPlural.
  ///
  /// In fr, this message translates to:
  /// **'Poules'**
  String get unitHenPlural;

  /// No description provided for @unitBag.
  ///
  /// In fr, this message translates to:
  /// **'Sac'**
  String get unitBag;

  /// No description provided for @unitBagPlural.
  ///
  /// In fr, this message translates to:
  /// **'Sacs'**
  String get unitBagPlural;

  /// No description provided for @unitKilogram.
  ///
  /// In fr, this message translates to:
  /// **'Kilogramme (kg)'**
  String get unitKilogram;

  /// No description provided for @unitKilogramPlural.
  ///
  /// In fr, this message translates to:
  /// **'kg'**
  String get unitKilogramPlural;

  /// No description provided for @unitTonne.
  ///
  /// In fr, this message translates to:
  /// **'Tonne'**
  String get unitTonne;

  /// No description provided for @unitTonnePlural.
  ///
  /// In fr, this message translates to:
  /// **'Tonnes'**
  String get unitTonnePlural;

  /// No description provided for @unitLitre.
  ///
  /// In fr, this message translates to:
  /// **'Litre'**
  String get unitLitre;

  /// No description provided for @unitLitrePlural.
  ///
  /// In fr, this message translates to:
  /// **'Litres'**
  String get unitLitrePlural;

  /// No description provided for @unitDose.
  ///
  /// In fr, this message translates to:
  /// **'Dose'**
  String get unitDose;

  /// No description provided for @unitDosePlural.
  ///
  /// In fr, this message translates to:
  /// **'Doses'**
  String get unitDosePlural;

  /// No description provided for @unitFieldLabel.
  ///
  /// In fr, this message translates to:
  /// **'Unité'**
  String get unitFieldLabel;

  /// No description provided for @authLinkExpired.
  ///
  /// In fr, this message translates to:
  /// **'Ce lien a expiré ou a déjà servi. Demandez-en un nouveau ci-dessous.'**
  String get authLinkExpired;

  /// No description provided for @authLinkInvalid.
  ///
  /// In fr, this message translates to:
  /// **'Ce lien n’est plus valable. Demandez-en un nouveau ci-dessous.'**
  String get authLinkInvalid;

  /// No description provided for @authLinkUnusable.
  ///
  /// In fr, this message translates to:
  /// **'Ce lien n’a pas pu être utilisé. Demandez-en un nouveau ci-dessous.'**
  String get authLinkUnusable;

  /// No description provided for @authSignInFailedAction.
  ///
  /// In fr, this message translates to:
  /// **'La connexion a échoué.'**
  String get authSignInFailedAction;

  /// No description provided for @authRequestNotSentAction.
  ///
  /// In fr, this message translates to:
  /// **'La demande n’a pas pu être transmise.'**
  String get authRequestNotSentAction;

  /// No description provided for @authTooManyRequests.
  ///
  /// In fr, this message translates to:
  /// **'Trop de demandes en peu de temps. Réessayez dans une heure.'**
  String get authTooManyRequests;

  /// No description provided for @authAddressInvalid.
  ///
  /// In fr, this message translates to:
  /// **'Cette adresse ne semble pas valide.'**
  String get authAddressInvalid;

  /// No description provided for @authRequestNotSentLater.
  ///
  /// In fr, this message translates to:
  /// **'La demande n’a pas pu être transmise. Réessayez dans un moment.'**
  String get authRequestNotSentLater;

  /// No description provided for @authPasswordRefused.
  ///
  /// In fr, this message translates to:
  /// **'Ce mot de passe est refusé. Choisissez-en un autre.'**
  String get authPasswordRefused;

  /// No description provided for @authPasswordNotChanged.
  ///
  /// In fr, this message translates to:
  /// **'Le mot de passe n’a pas pu être changé. Réessayez.'**
  String get authPasswordNotChanged;

  /// No description provided for @authPasswordNotChangedAction.
  ///
  /// In fr, this message translates to:
  /// **'Le mot de passe n’a pas pu être changé.'**
  String get authPasswordNotChangedAction;

  /// No description provided for @authEmailInvalid.
  ///
  /// In fr, this message translates to:
  /// **'Cette adresse n’est pas une adresse de courriel valide.'**
  String get authEmailInvalid;

  /// No description provided for @authEmailSame.
  ///
  /// In fr, this message translates to:
  /// **'C’est déjà votre adresse de connexion.'**
  String get authEmailSame;

  /// No description provided for @authEmailTaken.
  ///
  /// In fr, this message translates to:
  /// **'Cette adresse est déjà utilisée par un autre compte.'**
  String get authEmailTaken;

  /// No description provided for @authTooManyEmails.
  ///
  /// In fr, this message translates to:
  /// **'Trop d’envois en peu de temps. Réessayez dans une heure.'**
  String get authTooManyEmails;

  /// No description provided for @authTooManyAttempts.
  ///
  /// In fr, this message translates to:
  /// **'Trop de tentatives en peu de temps. Réessayez dans un moment.'**
  String get authTooManyAttempts;

  /// No description provided for @authSessionExpired.
  ///
  /// In fr, this message translates to:
  /// **'Votre session a expiré. Reconnectez-vous, puis recommencez.'**
  String get authSessionExpired;

  /// No description provided for @authRequestNotSent.
  ///
  /// In fr, this message translates to:
  /// **'La demande n’a pas pu être transmise. Réessayez.'**
  String get authRequestNotSent;

  /// No description provided for @authChangeNotConfirmedAction.
  ///
  /// In fr, this message translates to:
  /// **'Le changement n’a pas pu être confirmé.'**
  String get authChangeNotConfirmedAction;

  /// No description provided for @authChangeNotConfirmed.
  ///
  /// In fr, this message translates to:
  /// **'Le changement n’a pas pu être confirmé. Réessayez.'**
  String get authChangeNotConfirmed;

  /// No description provided for @commonContinue.
  ///
  /// In fr, this message translates to:
  /// **'Continuer'**
  String get commonContinue;

  /// No description provided for @commonSave.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrer'**
  String get commonSave;

  /// No description provided for @commonConfirm.
  ///
  /// In fr, this message translates to:
  /// **'Confirmer'**
  String get commonConfirm;

  /// No description provided for @authBackToSignIn.
  ///
  /// In fr, this message translates to:
  /// **'Retour à la connexion'**
  String get authBackToSignIn;

  /// No description provided for @authInvalidLinkTitle.
  ///
  /// In fr, this message translates to:
  /// **'Lien invalide'**
  String get authInvalidLinkTitle;

  /// No description provided for @emailChangeConfirming.
  ///
  /// In fr, this message translates to:
  /// **'Confirmation en cours'**
  String get emailChangeConfirming;

  /// No description provided for @emailChangeDoneTitle.
  ///
  /// In fr, this message translates to:
  /// **'Adresse de connexion changée'**
  String get emailChangeDoneTitle;

  /// No description provided for @emailChangeDoneNoEmail.
  ///
  /// In fr, this message translates to:
  /// **'Votre compte utilise désormais votre nouvelle adresse. Vos données, votre rôle et vos accès sont inchangés.'**
  String get emailChangeDoneNoEmail;

  /// No description provided for @emailChangeDoneWithEmail.
  ///
  /// In fr, this message translates to:
  /// **'Vous vous connectez désormais avec {email}. Vos données, votre rôle et vos accès sont inchangés.'**
  String emailChangeDoneWithEmail(String email);

  /// No description provided for @emailChangeHalfTitle.
  ///
  /// In fr, this message translates to:
  /// **'Encore un lien à ouvrir'**
  String get emailChangeHalfTitle;

  /// No description provided for @emailChangeHalfMessage.
  ///
  /// In fr, this message translates to:
  /// **'Cette moitié est confirmée. Votre organisation demande une confirmation depuis chacune des deux boîtes : ouvrez le second lien, envoyé à votre ancienne adresse, pour terminer. Jusque-là, la connexion se fait avec l’ancienne adresse.'**
  String get emailChangeHalfMessage;

  /// No description provided for @emailChangeInvalidMessage.
  ///
  /// In fr, this message translates to:
  /// **'Ce lien a expiré ou a déjà servi. Votre adresse de connexion n’a pas changé : refaites la demande depuis Paramètres, rubrique Sécurité.'**
  String get emailChangeInvalidMessage;

  /// No description provided for @emailChangeFailedTitle.
  ///
  /// In fr, this message translates to:
  /// **'Confirmation impossible'**
  String get emailChangeFailedTitle;

  /// No description provided for @emailChangeUnchanged.
  ///
  /// In fr, this message translates to:
  /// **'Votre adresse de connexion n’a pas changé.'**
  String get emailChangeUnchanged;

  /// No description provided for @newPasswordFailedAction.
  ///
  /// In fr, this message translates to:
  /// **'Le mot de passe n’a pas pu être changé. Le lien a peut-être expiré : demandez-en un nouveau.'**
  String get newPasswordFailedAction;

  /// No description provided for @newPasswordLinkUsed.
  ///
  /// In fr, this message translates to:
  /// **'Ce lien a expiré ou a déjà servi. Demandez-en un nouveau depuis l’écran de connexion.'**
  String get newPasswordLinkUsed;

  /// No description provided for @newPasswordDoneTitle.
  ///
  /// In fr, this message translates to:
  /// **'Mot de passe changé'**
  String get newPasswordDoneTitle;

  /// No description provided for @newPasswordDoneByToken.
  ///
  /// In fr, this message translates to:
  /// **'Toutes les sessions du compte ont été fermées. Connectez-vous avec votre nouveau mot de passe.'**
  String get newPasswordDoneByToken;

  /// No description provided for @newPasswordDoneInSession.
  ///
  /// In fr, this message translates to:
  /// **'Vous pouvez désormais vous connecter avec ce mot de passe.'**
  String get newPasswordDoneInSession;

  /// No description provided for @newPasswordTitle.
  ///
  /// In fr, this message translates to:
  /// **'Nouveau mot de passe'**
  String get newPasswordTitle;

  /// No description provided for @newPasswordHint.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez un mot de passe d’au moins {count} caractères.'**
  String newPasswordHint(int count);

  /// No description provided for @newPasswordTooShort.
  ///
  /// In fr, this message translates to:
  /// **'{count} caractères au minimum.'**
  String newPasswordTooShort(int count);

  /// No description provided for @newPasswordMismatch.
  ///
  /// In fr, this message translates to:
  /// **'Les deux saisies ne correspondent pas.'**
  String get newPasswordMismatch;

  /// No description provided for @commonSaveChanges.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrer les modifications'**
  String get commonSaveChanges;

  /// No description provided for @commonSaveFailedAction.
  ///
  /// In fr, this message translates to:
  /// **'L’enregistrement a échoué.'**
  String get commonSaveFailedAction;

  /// No description provided for @commonSaveFailedCheckNetwork.
  ///
  /// In fr, this message translates to:
  /// **'L’enregistrement a échoué. Vérifiez votre connexion, puis réessayez.'**
  String get commonSaveFailedCheckNetwork;

  /// No description provided for @commonOperationFailedAction.
  ///
  /// In fr, this message translates to:
  /// **'L’opération a échoué.'**
  String get commonOperationFailedAction;

  /// No description provided for @commonOperationFailedCheckNetwork.
  ///
  /// In fr, this message translates to:
  /// **'L’opération a échoué. Vérifiez votre connexion, puis réessayez.'**
  String get commonOperationFailedCheckNetwork;

  /// No description provided for @commonNotProvided.
  ///
  /// In fr, this message translates to:
  /// **'Non renseigné'**
  String get commonNotProvided;

  /// No description provided for @commonLastName.
  ///
  /// In fr, this message translates to:
  /// **'Nom'**
  String get commonLastName;

  /// No description provided for @commonFirstName.
  ///
  /// In fr, this message translates to:
  /// **'Prénom'**
  String get commonFirstName;

  /// No description provided for @commonPhone.
  ///
  /// In fr, this message translates to:
  /// **'Téléphone'**
  String get commonPhone;

  /// No description provided for @commonSignOutFailedAction.
  ///
  /// In fr, this message translates to:
  /// **'La déconnexion a échoué.'**
  String get commonSignOutFailedAction;

  /// No description provided for @roleFarmManager.
  ///
  /// In fr, this message translates to:
  /// **'Responsable ferme'**
  String get roleFarmManager;

  /// No description provided for @roleFarmOperator.
  ///
  /// In fr, this message translates to:
  /// **'Gestionnaire ferme'**
  String get roleFarmOperator;

  /// No description provided for @roleNone.
  ///
  /// In fr, this message translates to:
  /// **'Sans rôle'**
  String get roleNone;

  /// No description provided for @passwordCurrent.
  ///
  /// In fr, this message translates to:
  /// **'Mot de passe actuel'**
  String get passwordCurrent;

  /// No description provided for @passwordCurrentWrong.
  ///
  /// In fr, this message translates to:
  /// **'Mot de passe actuel incorrect.'**
  String get passwordCurrentWrong;

  /// No description provided for @passwordCurrentMismatch.
  ///
  /// In fr, this message translates to:
  /// **'Le mot de passe actuel ne correspond pas.'**
  String get passwordCurrentMismatch;

  /// No description provided for @passwordNew.
  ///
  /// In fr, this message translates to:
  /// **'Nouveau mot de passe'**
  String get passwordNew;

  /// No description provided for @passwordChanged.
  ///
  /// In fr, this message translates to:
  /// **'Mot de passe modifié.'**
  String get passwordChanged;

  /// No description provided for @passwordChange.
  ///
  /// In fr, this message translates to:
  /// **'Changer le mot de passe'**
  String get passwordChange;

  /// No description provided for @passwordMinEight.
  ///
  /// In fr, this message translates to:
  /// **'Huit caractères au minimum.'**
  String get passwordMinEight;

  /// No description provided for @passwordConfirmNew.
  ///
  /// In fr, this message translates to:
  /// **'Confirmer le nouveau mot de passe'**
  String get passwordConfirmNew;

  /// No description provided for @passwordEntriesDiffer.
  ///
  /// In fr, this message translates to:
  /// **'Les deux saisies diffèrent.'**
  String get passwordEntriesDiffer;

  /// No description provided for @passwordChangedOthersSignedOut.
  ///
  /// In fr, this message translates to:
  /// **'Votre mot de passe est changé et les autres appareils sont déconnectés. Vous restez connecté ici.'**
  String get passwordChangedOthersSignedOut;

  /// No description provided for @emailNewSignIn.
  ///
  /// In fr, this message translates to:
  /// **'Nouvelle adresse de connexion'**
  String get emailNewSignIn;

  /// No description provided for @emailNew.
  ///
  /// In fr, this message translates to:
  /// **'Nouvelle adresse'**
  String get emailNew;

  /// No description provided for @emailChange.
  ///
  /// In fr, this message translates to:
  /// **'Changer l’adresse'**
  String get emailChange;

  /// No description provided for @emailChangeSection.
  ///
  /// In fr, this message translates to:
  /// **'Changer l’adresse de connexion'**
  String get emailChangeSection;

  /// No description provided for @emailConfirmationHint.
  ///
  /// In fr, this message translates to:
  /// **'Un message de confirmation y sera envoyé. L’ancienne adresse reste valable jusque-là.'**
  String get emailConfirmationHint;

  /// No description provided for @emailConfirmationSentUntilOpened.
  ///
  /// In fr, this message translates to:
  /// **'Un message de confirmation a été envoyé à {email}. Votre adresse actuelle reste valable tant que vous ne l’avez pas ouvert.'**
  String emailConfirmationSentUntilOpened(String email);

  /// No description provided for @emailConfirmationSentOpenLink.
  ///
  /// In fr, this message translates to:
  /// **'Un message de confirmation est parti vers {email}. Ouvrez son lien pour terminer. Jusque-là, vous vous connectez avec votre adresse actuelle.'**
  String emailConfirmationSentOpenLink(String email);

  /// No description provided for @emailPendingTitle.
  ///
  /// In fr, this message translates to:
  /// **'Changement d’adresse en attente'**
  String get emailPendingTitle;

  /// No description provided for @emailPendingMessage.
  ///
  /// In fr, this message translates to:
  /// **'Ouvrez le lien de confirmation envoyé à {pending}. Tant qu’il n’est pas ouvert, connectez-vous avec {current}.'**
  String emailPendingMessage(String pending, String current);

  /// No description provided for @emailYourCurrentAddress.
  ///
  /// In fr, this message translates to:
  /// **'votre adresse actuelle'**
  String get emailYourCurrentAddress;

  /// No description provided for @accountSettingsTitle.
  ///
  /// In fr, this message translates to:
  /// **'Paramètres du compte'**
  String get accountSettingsTitle;

  /// No description provided for @accountSegmentPassword.
  ///
  /// In fr, this message translates to:
  /// **'Mot de passe'**
  String get accountSegmentPassword;

  /// No description provided for @accountSegmentAddress.
  ///
  /// In fr, this message translates to:
  /// **'Adresse'**
  String get accountSegmentAddress;

  /// No description provided for @profileTitle.
  ///
  /// In fr, this message translates to:
  /// **'Profil'**
  String get profileTitle;

  /// No description provided for @profileContactDetails.
  ///
  /// In fr, this message translates to:
  /// **'Coordonnées'**
  String get profileContactDetails;

  /// No description provided for @profileSignInAddress.
  ///
  /// In fr, this message translates to:
  /// **'Adresse de connexion'**
  String get profileSignInAddress;

  /// No description provided for @profileSaved.
  ///
  /// In fr, this message translates to:
  /// **'Vos informations sont enregistrées.'**
  String get profileSaved;

  /// No description provided for @profilePhotoTooHeavy.
  ///
  /// In fr, this message translates to:
  /// **'Image trop lourde. Deux mégaoctets au maximum.'**
  String get profilePhotoTooHeavy;

  /// No description provided for @profilePhotoFormat.
  ///
  /// In fr, this message translates to:
  /// **'Format refusé. JPEG, PNG ou WebP.'**
  String get profilePhotoFormat;

  /// No description provided for @profilePhotoFailedAction.
  ///
  /// In fr, this message translates to:
  /// **'La photo n’a pas pu être enregistrée.'**
  String get profilePhotoFailedAction;

  /// No description provided for @profilePhotoAdd.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter une photo'**
  String get profilePhotoAdd;

  /// No description provided for @profilePhotoChange.
  ///
  /// In fr, this message translates to:
  /// **'Changer'**
  String get profilePhotoChange;

  /// No description provided for @profilePhotoRemove.
  ///
  /// In fr, this message translates to:
  /// **'Retirer la photo'**
  String get profilePhotoRemove;

  /// No description provided for @profileLoading.
  ///
  /// In fr, this message translates to:
  /// **'Chargement de votre profil'**
  String get profileLoading;

  /// No description provided for @profileUnavailableTitle.
  ///
  /// In fr, this message translates to:
  /// **'Profil indisponible'**
  String get profileUnavailableTitle;

  /// No description provided for @profileUnavailableDescription.
  ///
  /// In fr, this message translates to:
  /// **'Vos informations n’ont pas pu être chargées.'**
  String get profileUnavailableDescription;

  /// No description provided for @profileSectionMore.
  ///
  /// In fr, this message translates to:
  /// **'Autres fonctionnalités'**
  String get profileSectionMore;

  /// No description provided for @profileSectionHelp.
  ///
  /// In fr, this message translates to:
  /// **'Aide'**
  String get profileSectionHelp;

  /// No description provided for @profileSectionLegal.
  ///
  /// In fr, this message translates to:
  /// **'Légal'**
  String get profileSectionLegal;

  /// No description provided for @profileNoName.
  ///
  /// In fr, this message translates to:
  /// **'Sans nom'**
  String get profileNoName;

  /// No description provided for @profileWoussonAdmin.
  ///
  /// In fr, this message translates to:
  /// **'Admin Wousson'**
  String get profileWoussonAdmin;

  /// No description provided for @settingsTitle.
  ///
  /// In fr, this message translates to:
  /// **'Paramètres'**
  String get settingsTitle;

  /// No description provided for @opsTitle.
  ///
  /// In fr, this message translates to:
  /// **'Exploitation'**
  String get opsTitle;

  /// No description provided for @currencyGnf.
  ///
  /// In fr, this message translates to:
  /// **'Franc guinéen (GNF)'**
  String get currencyGnf;

  /// No description provided for @currencyXof.
  ///
  /// In fr, this message translates to:
  /// **'Franc CFA d’Afrique de l’Ouest (XOF)'**
  String get currencyXof;

  /// No description provided for @currencyXaf.
  ///
  /// In fr, this message translates to:
  /// **'Franc CFA d’Afrique centrale (XAF)'**
  String get currencyXaf;

  /// No description provided for @currencyEur.
  ///
  /// In fr, this message translates to:
  /// **'Euro (EUR)'**
  String get currencyEur;

  /// No description provided for @currencyUsd.
  ///
  /// In fr, this message translates to:
  /// **'Dollar américain (USD)'**
  String get currencyUsd;

  /// No description provided for @opsCurrency.
  ///
  /// In fr, this message translates to:
  /// **'Devise'**
  String get opsCurrency;

  /// No description provided for @opsCurrencyLocked.
  ///
  /// In fr, this message translates to:
  /// **'Des montants sont déjà enregistrés en {currency} : la devise ne se change plus. Pour en changer, contactez le support.'**
  String opsCurrencyLocked(String currency);

  /// No description provided for @opsCurrencyUnknown.
  ///
  /// In fr, this message translates to:
  /// **'Impossible de vérifier si la devise peut encore changer. Vérifiez la connexion et rouvrez les réglages.'**
  String get opsCurrencyUnknown;

  /// No description provided for @opsLateDelay.
  ///
  /// In fr, this message translates to:
  /// **'Délai avant retard'**
  String get opsLateDelay;

  /// No description provided for @opsSaved.
  ///
  /// In fr, this message translates to:
  /// **'Les réglages sont enregistrés.'**
  String get opsSaved;

  /// No description provided for @opsDays.
  ///
  /// In fr, this message translates to:
  /// **'{days} jours'**
  String opsDays(int days);

  /// No description provided for @opsDaysAboutOneMonth.
  ///
  /// In fr, this message translates to:
  /// **'{days} jours, environ un mois'**
  String opsDaysAboutOneMonth(int days);

  /// No description provided for @opsDaysAboutMonths.
  ///
  /// In fr, this message translates to:
  /// **'{days} jours, environ {months} mois'**
  String opsDaysAboutMonths(int days, int months);

  /// No description provided for @opsDaysAboutOneYear.
  ///
  /// In fr, this message translates to:
  /// **'{days} jours, environ un an'**
  String opsDaysAboutOneYear(int days);

  /// No description provided for @opsDaysShort.
  ///
  /// In fr, this message translates to:
  /// **'{days} j'**
  String opsDaysShort(int days);

  /// No description provided for @notifPrefsReadFailedAction.
  ///
  /// In fr, this message translates to:
  /// **'Vos réglages n’ont pas pu être lus.'**
  String get notifPrefsReadFailedAction;

  /// No description provided for @notifPrefSaveFailedAction.
  ///
  /// In fr, this message translates to:
  /// **'Le réglage n’a pas pu être enregistré.'**
  String get notifPrefSaveFailedAction;

  /// No description provided for @notifPrefsNoneForRole.
  ///
  /// In fr, this message translates to:
  /// **'Aucune alerte ne concerne votre rôle pour le moment.'**
  String get notifPrefsNoneForRole;

  /// No description provided for @billingState.
  ///
  /// In fr, this message translates to:
  /// **'État'**
  String get billingState;

  /// No description provided for @billingPay.
  ///
  /// In fr, this message translates to:
  /// **'Régler l’abonnement'**
  String get billingPay;

  /// No description provided for @billingSeeAll.
  ///
  /// In fr, this message translates to:
  /// **'Voir les abonnements'**
  String get billingSeeAll;

  /// No description provided for @securityTitle.
  ///
  /// In fr, this message translates to:
  /// **'Sécurité'**
  String get securityTitle;

  /// No description provided for @farmScopeLoading.
  ///
  /// In fr, this message translates to:
  /// **'Résolution de votre périmètre'**
  String get farmScopeLoading;

  /// No description provided for @farmScopeUnavailableTitle.
  ///
  /// In fr, this message translates to:
  /// **'Périmètre indisponible'**
  String get farmScopeUnavailableTitle;

  /// No description provided for @farmScopeUnavailableDescription.
  ///
  /// In fr, this message translates to:
  /// **'Vos fermes n’ont pas pu être déterminées. Sans elles, aucun écran métier ne peut s’afficher.'**
  String get farmScopeUnavailableDescription;

  /// No description provided for @farmNoneTitle.
  ///
  /// In fr, this message translates to:
  /// **'Aucune ferme'**
  String get farmNoneTitle;

  /// No description provided for @farmNoneAttached.
  ///
  /// In fr, this message translates to:
  /// **'Votre compte n’est rattaché à aucune ferme. Contactez le responsable de votre organisation.'**
  String get farmNoneAttached;

  /// No description provided for @farmChange.
  ///
  /// In fr, this message translates to:
  /// **'Changer de ferme'**
  String get farmChange;

  /// No description provided for @farmsLoading.
  ///
  /// In fr, this message translates to:
  /// **'Chargement des fermes'**
  String get farmsLoading;

  /// No description provided for @farmsUnavailableTitle.
  ///
  /// In fr, this message translates to:
  /// **'Fermes indisponibles'**
  String get farmsUnavailableTitle;

  /// No description provided for @farmsUnavailableDescription.
  ///
  /// In fr, this message translates to:
  /// **'La liste des fermes n’a pas pu être lue. Vérifiez votre connexion, puis réessayez.'**
  String get farmsUnavailableDescription;

  /// No description provided for @farmsNoneDescription.
  ///
  /// In fr, this message translates to:
  /// **'Votre organisation n’a pas encore de ferme, ou aucune ne vous a été rattachée. Le responsable peut en ouvrir une.'**
  String get farmsNoneDescription;

  /// No description provided for @farmAdd.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter une ferme'**
  String get farmAdd;

  /// No description provided for @farmAddHint.
  ///
  /// In fr, this message translates to:
  /// **'La ferme s’ouvre vide. Vous enregistrerez ensuite son cheptel de départ.'**
  String get farmAddHint;

  /// No description provided for @farmAddName.
  ///
  /// In fr, this message translates to:
  /// **'Nom de la ferme'**
  String get farmAddName;

  /// No description provided for @farmAddLocation.
  ///
  /// In fr, this message translates to:
  /// **'Localité (facultatif)'**
  String get farmAddLocation;

  /// No description provided for @farmAddSubmit.
  ///
  /// In fr, this message translates to:
  /// **'Ouvrir la ferme'**
  String get farmAddSubmit;

  /// No description provided for @farmAddFailedAction.
  ///
  /// In fr, this message translates to:
  /// **'La ferme n’a pas pu être ouverte.'**
  String get farmAddFailedAction;

  /// No description provided for @farmAdded.
  ///
  /// In fr, this message translates to:
  /// **'{name} est ouverte. Enregistrez maintenant son cheptel de départ.'**
  String farmAdded(String name);

  /// No description provided for @farmClosed.
  ///
  /// In fr, this message translates to:
  /// **'Fermée'**
  String get farmClosed;

  /// No description provided for @farmCurrent.
  ///
  /// In fr, this message translates to:
  /// **'En cours'**
  String get farmCurrent;

  /// No description provided for @notifKindInventoryLow.
  ///
  /// In fr, this message translates to:
  /// **'Rupture de stock'**
  String get notifKindInventoryLow;

  /// No description provided for @notifKindReceivableOverdue.
  ///
  /// In fr, this message translates to:
  /// **'Créance en retard'**
  String get notifKindReceivableOverdue;

  /// No description provided for @notifKindCollectionMissing.
  ///
  /// In fr, this message translates to:
  /// **'Collecte non saisie'**
  String get notifKindCollectionMissing;

  /// No description provided for @notifChannelInApp.
  ///
  /// In fr, this message translates to:
  /// **'Application'**
  String get notifChannelInApp;

  /// No description provided for @notifChannelEmail.
  ///
  /// In fr, this message translates to:
  /// **'E-mail'**
  String get notifChannelEmail;

  /// No description provided for @notifChannelSms.
  ///
  /// In fr, this message translates to:
  /// **'SMS'**
  String get notifChannelSms;

  /// No description provided for @notifLoading.
  ///
  /// In fr, this message translates to:
  /// **'Chargement des alertes'**
  String get notifLoading;

  /// No description provided for @notifUnavailableTitle.
  ///
  /// In fr, this message translates to:
  /// **'Alertes indisponibles'**
  String get notifUnavailableTitle;

  /// No description provided for @notifUnavailableDescription.
  ///
  /// In fr, this message translates to:
  /// **'Vos alertes n’ont pas pu être chargées.'**
  String get notifUnavailableDescription;

  /// No description provided for @notifEmptyTitle.
  ///
  /// In fr, this message translates to:
  /// **'Rien à signaler'**
  String get notifEmptyTitle;

  /// No description provided for @notifEmptyDescription.
  ///
  /// In fr, this message translates to:
  /// **'Wousson vous préviendra d’un stock sous son seuil, d’une créance en retard ou d’une collecte non saisie.'**
  String get notifEmptyDescription;

  /// No description provided for @notifSettings.
  ///
  /// In fr, this message translates to:
  /// **'Régler mes alertes'**
  String get notifSettings;

  /// No description provided for @notifMarkOneRead.
  ///
  /// In fr, this message translates to:
  /// **'Marquer comme lue'**
  String get notifMarkOneRead;

  /// No description provided for @notifMarkAllRead.
  ///
  /// In fr, this message translates to:
  /// **'Tout marquer comme lu'**
  String get notifMarkAllRead;

  /// No description provided for @notifUnreadTooltip.
  ///
  /// In fr, this message translates to:
  /// **'{count} alerte(s) non lue(s)'**
  String notifUnreadTooltip(int count);

  /// No description provided for @periodDay.
  ///
  /// In fr, this message translates to:
  /// **'Jour'**
  String get periodDay;

  /// No description provided for @periodMonth.
  ///
  /// In fr, this message translates to:
  /// **'Mois'**
  String get periodMonth;

  /// No description provided for @periodYear.
  ///
  /// In fr, this message translates to:
  /// **'Année'**
  String get periodYear;

  /// No description provided for @periodToday.
  ///
  /// In fr, this message translates to:
  /// **'Aujourd’hui'**
  String get periodToday;

  /// No description provided for @periodThisMonth.
  ///
  /// In fr, this message translates to:
  /// **'Ce mois-ci'**
  String get periodThisMonth;

  /// No description provided for @periodThisYear.
  ///
  /// In fr, this message translates to:
  /// **'Cette année'**
  String get periodThisYear;

  /// No description provided for @periodPrevious.
  ///
  /// In fr, this message translates to:
  /// **'Période précédente'**
  String get periodPrevious;

  /// No description provided for @periodNext.
  ///
  /// In fr, this message translates to:
  /// **'Période suivante'**
  String get periodNext;

  /// No description provided for @liveOn.
  ///
  /// In fr, this message translates to:
  /// **'En direct'**
  String get liveOn;

  /// No description provided for @liveInterrupted.
  ///
  /// In fr, this message translates to:
  /// **'Direct interrompu'**
  String get liveInterrupted;

  /// No description provided for @liveInterruptedHint.
  ///
  /// In fr, this message translates to:
  /// **'Mise à jour en direct interrompue : les chiffres affichés peuvent dater. Ils se rattrapent dès le retour du réseau, ou en tirant vers le bas.'**
  String get liveInterruptedHint;

  /// No description provided for @periodFilterTitle.
  ///
  /// In fr, this message translates to:
  /// **'Période'**
  String get periodFilterTitle;

  /// No description provided for @periodCustom.
  ///
  /// In fr, this message translates to:
  /// **'Période personnalisée'**
  String get periodCustom;

  /// No description provided for @periodPick.
  ///
  /// In fr, this message translates to:
  /// **'Choisir une période précise'**
  String get periodPick;

  /// No description provided for @periodOptions.
  ///
  /// In fr, this message translates to:
  /// **'Raccourcis, jour, mois ou année'**
  String get periodOptions;

  /// No description provided for @periodLastMonth.
  ///
  /// In fr, this message translates to:
  /// **'Mois dernier'**
  String get periodLastMonth;

  /// No description provided for @periodLastYear.
  ///
  /// In fr, this message translates to:
  /// **'Année dernière'**
  String get periodLastYear;

  /// No description provided for @periodYearLabel.
  ///
  /// In fr, this message translates to:
  /// **'Année {year}'**
  String periodYearLabel(int year);

  /// No description provided for @filtersReset.
  ///
  /// In fr, this message translates to:
  /// **'Effacer les filtres'**
  String get filtersReset;

  /// No description provided for @filterCategoryTitle.
  ///
  /// In fr, this message translates to:
  /// **'Catégorie'**
  String get filterCategoryTitle;

  /// No description provided for @finTotalConfirmed.
  ///
  /// In fr, this message translates to:
  /// **'Total confirmé de la période'**
  String get finTotalConfirmed;

  /// No description provided for @finTotalNone.
  ///
  /// In fr, this message translates to:
  /// **'Rien de confirmé'**
  String get finTotalNone;

  /// No description provided for @finTotalLoading.
  ///
  /// In fr, this message translates to:
  /// **'Calcul du total…'**
  String get finTotalLoading;

  /// No description provided for @finTotalUnavailable.
  ///
  /// In fr, this message translates to:
  /// **'Total indisponible : tirez vers le bas pour réessayer.'**
  String get finTotalUnavailable;

  /// No description provided for @metricNotComputed.
  ///
  /// In fr, this message translates to:
  /// **'Non calculé'**
  String get metricNotComputed;

  /// No description provided for @prodTraysAndUnits.
  ///
  /// In fr, this message translates to:
  /// **'{trays} alvéoles et {units} œufs'**
  String prodTraysAndUnits(int trays, int units);

  /// No description provided for @prodBrokenSuffix.
  ///
  /// In fr, this message translates to:
  /// **', {count} cassés'**
  String prodBrokenSuffix(int count);

  /// No description provided for @prodEggs.
  ///
  /// In fr, this message translates to:
  /// **'{count} œufs'**
  String prodEggs(String count);

  /// No description provided for @prodLost.
  ///
  /// In fr, this message translates to:
  /// **'{count} perdus'**
  String prodLost(int count);

  /// No description provided for @prodRecorded.
  ///
  /// In fr, this message translates to:
  /// **'Collecte enregistrée'**
  String get prodRecorded;

  /// No description provided for @prodCollectionsSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'De la plus récente à la plus ancienne'**
  String get prodCollectionsSubtitle;

  /// No description provided for @prodHistoryUnreadable.
  ///
  /// In fr, this message translates to:
  /// **'L’historique n’a pas pu être lu. Vous pouvez tout de même enregistrer une collecte.'**
  String get prodHistoryUnreadable;

  /// No description provided for @prodNoCollectionYet.
  ///
  /// In fr, this message translates to:
  /// **'Aucune collecte enregistrée pour le moment.'**
  String get prodNoCollectionYet;

  /// No description provided for @prodOrgUnknown.
  ///
  /// In fr, this message translates to:
  /// **'Votre organisation n’a pas pu être déterminée.'**
  String get prodOrgUnknown;

  /// No description provided for @prodEggsSaved.
  ///
  /// In fr, this message translates to:
  /// **'{count} œufs enregistrés.'**
  String prodEggsSaved(int count);

  /// No description provided for @prodAlreadyTodayNoCount.
  ///
  /// In fr, this message translates to:
  /// **'Une collecte est déjà enregistrée pour cette ferme aujourd’hui.'**
  String get prodAlreadyTodayNoCount;

  /// No description provided for @prodAlreadyThatDayNoCount.
  ///
  /// In fr, this message translates to:
  /// **'Une collecte est déjà enregistrée pour cette ferme ce jour-là.'**
  String get prodAlreadyThatDayNoCount;

  /// No description provided for @prodAlreadyToday.
  ///
  /// In fr, this message translates to:
  /// **'Une collecte de {eggs} œufs est déjà enregistrée pour cette ferme aujourd’hui.'**
  String prodAlreadyToday(int eggs);

  /// No description provided for @prodAlreadyThatDay.
  ///
  /// In fr, this message translates to:
  /// **'Une collecte de {eggs} œufs est déjà enregistrée pour cette ferme ce jour-là.'**
  String prodAlreadyThatDay(int eggs);

  /// No description provided for @prodSaveFailedAction.
  ///
  /// In fr, this message translates to:
  /// **'La collecte n’a pas pu être enregistrée.'**
  String get prodSaveFailedAction;

  /// No description provided for @prodNewCollection.
  ///
  /// In fr, this message translates to:
  /// **'Nouvelle collecte'**
  String get prodNewCollection;

  /// No description provided for @prodTraysOf30.
  ///
  /// In fr, this message translates to:
  /// **'Alvéoles de 30 œufs'**
  String get prodTraysOf30;

  /// No description provided for @prodLooseEggs.
  ///
  /// In fr, this message translates to:
  /// **'Œufs à l’unité'**
  String get prodLooseEggs;

  /// No description provided for @prodTotal.
  ///
  /// In fr, this message translates to:
  /// **'Total'**
  String get prodTotal;

  /// No description provided for @prodBroken.
  ///
  /// In fr, this message translates to:
  /// **'Cassés'**
  String get prodBroken;

  /// No description provided for @prodNoLayers.
  ///
  /// In fr, this message translates to:
  /// **'Aucune pondeuse déclarée : pas de taux de ponte. La collecte s’enregistre quand même.'**
  String get prodNoLayers;

  /// No description provided for @prodLayingRateOf.
  ///
  /// In fr, this message translates to:
  /// **'Taux de ponte : {rate} % sur {layers} pondeuses'**
  String prodLayingRateOf(String rate, String layers);

  /// No description provided for @prodTodayCollection.
  ///
  /// In fr, this message translates to:
  /// **'Collecte d’aujourd’hui'**
  String get prodTodayCollection;

  /// No description provided for @prodCatchUp.
  ///
  /// In fr, this message translates to:
  /// **'Rattrapage du {date}'**
  String prodCatchUp(String date);

  /// No description provided for @prodChange.
  ///
  /// In fr, this message translates to:
  /// **'Changer'**
  String get prodChange;

  /// No description provided for @prodMonthClosedTitle.
  ///
  /// In fr, this message translates to:
  /// **'{month} est clôturé'**
  String prodMonthClosedTitle(String month);

  /// No description provided for @prodMonthClosedMessage.
  ///
  /// In fr, this message translates to:
  /// **'Ce mois a été arrêté par votre responsable : plus aucune collecte n’y entre. Choisissez une autre date, ou signalez-lui l’oubli.'**
  String get prodMonthClosedMessage;

  /// No description provided for @prodAlreadyTitle.
  ///
  /// In fr, this message translates to:
  /// **'Collecte déjà enregistrée'**
  String get prodAlreadyTitle;

  /// No description provided for @prodOnePerDay.
  ///
  /// In fr, this message translates to:
  /// **'Une seule collecte par jour. Choisissez une autre journée, ou corrigez celle-ci depuis Historique si le compte n’est pas bon.'**
  String get prodOnePerDay;

  /// No description provided for @prodCorrectionFailedAction.
  ///
  /// In fr, this message translates to:
  /// **'La correction n’a pas pu être enregistrée.'**
  String get prodCorrectionFailedAction;

  /// No description provided for @prodCorrectTitle.
  ///
  /// In fr, this message translates to:
  /// **'Corriger la collecte du {date}'**
  String prodCorrectTitle(String date);

  /// No description provided for @prodCorrectHint.
  ///
  /// In fr, this message translates to:
  /// **'Saisie à {eggs} œufs. Ajustez ce qui ne correspond pas ; la saisie n’est jamais supprimée.'**
  String prodCorrectHint(int eggs);

  /// No description provided for @prodNewTotal.
  ///
  /// In fr, this message translates to:
  /// **'Nouveau total : {count} œufs'**
  String prodNewTotal(int count);

  /// No description provided for @prodSaveCorrection.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrer la correction'**
  String get prodSaveCorrection;

  /// No description provided for @entryDelete.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer'**
  String get entryDelete;

  /// No description provided for @entryDeleteIrreversible.
  ///
  /// In fr, this message translates to:
  /// **'Elle disparaît de l’historique et de tous les calculs. Le journal garde qui l’a supprimée et ce qu’elle contenait. Cela ne se défait pas.'**
  String get entryDeleteIrreversible;

  /// No description provided for @prodDeleteQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer la collecte du {date} ?'**
  String prodDeleteQuestion(String date);

  /// No description provided for @prodDeleteFailedAction.
  ///
  /// In fr, this message translates to:
  /// **'La collecte n’a pas été supprimée.'**
  String get prodDeleteFailedAction;

  /// No description provided for @prodDeleted.
  ///
  /// In fr, this message translates to:
  /// **'Collecte supprimée.'**
  String get prodDeleted;

  /// No description provided for @lsMortalityDeleteQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer la mortalité du {date} ({count}) ?'**
  String lsMortalityDeleteQuestion(String date, String count);

  /// No description provided for @lsMortalityDeleteFailedAction.
  ///
  /// In fr, this message translates to:
  /// **'La mortalité n’a pas été supprimée.'**
  String get lsMortalityDeleteFailedAction;

  /// No description provided for @lsMortalityDeleted.
  ///
  /// In fr, this message translates to:
  /// **'Mortalité supprimée : l’effectif est recalculé.'**
  String get lsMortalityDeleted;

  /// No description provided for @lsArrivalActions.
  ///
  /// In fr, this message translates to:
  /// **'Actions sur l’arrivage'**
  String get lsArrivalActions;

  /// No description provided for @lsArrivalEdit.
  ///
  /// In fr, this message translates to:
  /// **'Modifier'**
  String get lsArrivalEdit;

  /// No description provided for @lsArrivalCancel.
  ///
  /// In fr, this message translates to:
  /// **'Annuler'**
  String get lsArrivalCancel;

  /// No description provided for @lsArrivalEditTitle.
  ///
  /// In fr, this message translates to:
  /// **'Modifier l’arrivage'**
  String get lsArrivalEditTitle;

  /// No description provided for @lsArrivalEditHint.
  ///
  /// In fr, this message translates to:
  /// **'L’effectif se recalcule. La modification est refusée si, à une date, l’effectif passait sous zéro.'**
  String get lsArrivalEditHint;

  /// No description provided for @lsArrivalCancelQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Annuler l’arrivage du {date} ({count}) ?'**
  String lsArrivalCancelQuestion(String date, String count);

  /// No description provided for @lsArrivalCancelExplanation.
  ///
  /// In fr, this message translates to:
  /// **'La ligne reste dans l’historique, barrée, et ne compte plus dans l’effectif. Une annulation ne se défait pas.'**
  String get lsArrivalCancelExplanation;

  /// No description provided for @lsArrivalCancelConfirm.
  ///
  /// In fr, this message translates to:
  /// **'Annuler l’arrivage'**
  String get lsArrivalCancelConfirm;

  /// No description provided for @lsArrivalDeleteQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer l’arrivage du {date} ({count}) ?'**
  String lsArrivalDeleteQuestion(String date, String count);

  /// No description provided for @lsArrivalDate.
  ///
  /// In fr, this message translates to:
  /// **'Date de l’arrivage'**
  String get lsArrivalDate;

  /// No description provided for @lsArrivalDeleteExplanation.
  ///
  /// In fr, this message translates to:
  /// **'Il disparaît de l’historique et de tous les calculs. Le journal garde qui l’a supprimé et ce qu’il contenait. Cela ne se défait pas.'**
  String get lsArrivalDeleteExplanation;

  /// No description provided for @lsArrivalCancelled.
  ///
  /// In fr, this message translates to:
  /// **'Annulé'**
  String get lsArrivalCancelled;

  /// No description provided for @lsArrivalUpdated.
  ///
  /// In fr, this message translates to:
  /// **'Arrivage modifié : l’effectif est recalculé.'**
  String get lsArrivalUpdated;

  /// No description provided for @lsArrivalCancelDone.
  ///
  /// In fr, this message translates to:
  /// **'Arrivage annulé : l’effectif est recalculé.'**
  String get lsArrivalCancelDone;

  /// No description provided for @lsArrivalDeleted.
  ///
  /// In fr, this message translates to:
  /// **'Arrivage supprimé : l’effectif est recalculé.'**
  String get lsArrivalDeleted;

  /// No description provided for @lsArrivalFailedAction.
  ///
  /// In fr, this message translates to:
  /// **'L’arrivage n’a pas été modifié.'**
  String get lsArrivalFailedAction;

  /// No description provided for @prodHistoryUnavailableTitle.
  ///
  /// In fr, this message translates to:
  /// **'Historique indisponible'**
  String get prodHistoryUnavailableTitle;

  /// No description provided for @prodHistoryUnavailableDescription.
  ///
  /// In fr, this message translates to:
  /// **'Vos saisies n’ont pas pu être lues. Vérifiez votre connexion, puis réessayez.'**
  String get prodHistoryUnavailableDescription;

  /// No description provided for @prodPreviousMonth.
  ///
  /// In fr, this message translates to:
  /// **'Mois précédent'**
  String get prodPreviousMonth;

  /// No description provided for @prodNextMonth.
  ///
  /// In fr, this message translates to:
  /// **'Mois suivant'**
  String get prodNextMonth;

  /// No description provided for @prodNothingThisMonthTitle.
  ///
  /// In fr, this message translates to:
  /// **'Aucune saisie ce mois-ci'**
  String get prodNothingThisMonthTitle;

  /// No description provided for @prodNothingThisMonthDescription.
  ///
  /// In fr, this message translates to:
  /// **'Aucune collecte n’a été enregistrée pour ce mois. Choisissez un autre mois, ou saisissez les journées manquantes depuis l’onglet Collecte.'**
  String get prodNothingThisMonthDescription;

  /// No description provided for @prodMonthTotal.
  ///
  /// In fr, this message translates to:
  /// **'Total du mois'**
  String get prodMonthTotal;

  /// No description provided for @prodDaysRecorded.
  ///
  /// In fr, this message translates to:
  /// **'{count} journées enregistrées'**
  String prodDaysRecorded(int count);

  /// No description provided for @prodOneDayRecorded.
  ///
  /// In fr, this message translates to:
  /// **'1 journée enregistrée'**
  String get prodOneDayRecorded;

  /// No description provided for @prodTraysAndEggsTail.
  ///
  /// In fr, this message translates to:
  /// **'alvéoles et {eggs} œufs'**
  String prodTraysAndEggsTail(int eggs);

  /// No description provided for @prodBrokenIncludedOne.
  ///
  /// In fr, this message translates to:
  /// **'Dont 1 œuf cassé, compté dans la ponte mais pas dans ce qui se vend.'**
  String get prodBrokenIncludedOne;

  /// No description provided for @prodBrokenIncludedMany.
  ///
  /// In fr, this message translates to:
  /// **'Dont {count} œufs cassés, comptés dans la ponte mais pas dans ce qui se vend.'**
  String prodBrokenIncludedMany(int count);

  /// No description provided for @prodMyCollections.
  ///
  /// In fr, this message translates to:
  /// **'Mes collectes'**
  String get prodMyCollections;

  /// No description provided for @prodMyMortality.
  ///
  /// In fr, this message translates to:
  /// **'Mes déclarations de mortalité'**
  String get prodMyMortality;

  /// No description provided for @prodMortalityWithNote.
  ///
  /// In fr, this message translates to:
  /// **'Mortalité : {note}'**
  String prodMortalityWithNote(String note);

  /// No description provided for @prodUnavailableTitle.
  ///
  /// In fr, this message translates to:
  /// **'Production indisponible'**
  String get prodUnavailableTitle;

  /// No description provided for @prodUnavailableDescription.
  ///
  /// In fr, this message translates to:
  /// **'Les chiffres n’ont pas pu être lus. Vérifiez votre connexion, puis réessayez.'**
  String get prodUnavailableDescription;

  /// No description provided for @prodTodayUnreadable.
  ///
  /// In fr, this message translates to:
  /// **'La collecte du jour n’a pas pu être lue. Sans elle, impossible de dire si elle a déjà été saisie.'**
  String get prodTodayUnreadable;

  /// No description provided for @prodAlreadyRecordedShort.
  ///
  /// In fr, this message translates to:
  /// **'Collecte déjà enregistrée'**
  String get prodAlreadyRecordedShort;

  /// No description provided for @prodEggsCollected.
  ///
  /// In fr, this message translates to:
  /// **'œufs ramassés'**
  String get prodEggsCollected;

  /// No description provided for @prodNoCollectionShort.
  ///
  /// In fr, this message translates to:
  /// **'Aucune collecte enregistrée'**
  String get prodNoCollectionShort;

  /// No description provided for @prodEggsProduced.
  ///
  /// In fr, this message translates to:
  /// **'Œufs produits'**
  String get prodEggsProduced;

  /// No description provided for @prodTrays.
  ///
  /// In fr, this message translates to:
  /// **'Alvéoles'**
  String get prodTrays;

  /// No description provided for @prodLayingRate.
  ///
  /// In fr, this message translates to:
  /// **'Taux de ponte'**
  String get prodLayingRate;

  /// No description provided for @prodBrokenEggs.
  ///
  /// In fr, this message translates to:
  /// **'Œufs cassés'**
  String get prodBrokenEggs;

  /// No description provided for @prodTrend.
  ///
  /// In fr, this message translates to:
  /// **'Évolution'**
  String get prodTrend;

  /// No description provided for @prodEggsPerDay.
  ///
  /// In fr, this message translates to:
  /// **'Œufs par jour'**
  String get prodEggsPerDay;

  /// No description provided for @prodEggsPerMonth.
  ///
  /// In fr, this message translates to:
  /// **'Œufs par mois'**
  String get prodEggsPerMonth;

  /// No description provided for @prodSeeDaily.
  ///
  /// In fr, this message translates to:
  /// **'Voir le détail jour par jour'**
  String get prodSeeDaily;

  /// No description provided for @prodNoDataTitle.
  ///
  /// In fr, this message translates to:
  /// **'Aucune donnée sur cette période'**
  String get prodNoDataTitle;

  /// No description provided for @prodNoDataDescription.
  ///
  /// In fr, this message translates to:
  /// **'Aucune collecte n’a été enregistrée. Une période sans donnée vaut zéro, elle ne disparaît pas du tableau.'**
  String get prodNoDataDescription;

  /// No description provided for @catChicks.
  ///
  /// In fr, this message translates to:
  /// **'Poussins'**
  String get catChicks;

  /// No description provided for @catLayers.
  ///
  /// In fr, this message translates to:
  /// **'Pondeuses'**
  String get catLayers;

  /// No description provided for @catChickOne.
  ///
  /// In fr, this message translates to:
  /// **'poussin'**
  String get catChickOne;

  /// No description provided for @catChickMany.
  ///
  /// In fr, this message translates to:
  /// **'poussins'**
  String get catChickMany;

  /// No description provided for @catLayerOne.
  ///
  /// In fr, this message translates to:
  /// **'pondeuse'**
  String get catLayerOne;

  /// No description provided for @catLayerMany.
  ///
  /// In fr, this message translates to:
  /// **'pondeuses'**
  String get catLayerMany;

  /// No description provided for @catLabel.
  ///
  /// In fr, this message translates to:
  /// **'Catégorie'**
  String get catLabel;

  /// No description provided for @lsEvInitial.
  ///
  /// In fr, this message translates to:
  /// **'Mise en place'**
  String get lsEvInitial;

  /// No description provided for @lsEvArrival.
  ///
  /// In fr, this message translates to:
  /// **'Arrivage'**
  String get lsEvArrival;

  /// No description provided for @lsEvMortality.
  ///
  /// In fr, this message translates to:
  /// **'Mortalité'**
  String get lsEvMortality;

  /// No description provided for @lsEvCulling.
  ///
  /// In fr, this message translates to:
  /// **'Réforme'**
  String get lsEvCulling;

  /// No description provided for @lsEvTransferIn.
  ///
  /// In fr, this message translates to:
  /// **'Transfert entrant'**
  String get lsEvTransferIn;

  /// No description provided for @lsEvTransferOut.
  ///
  /// In fr, this message translates to:
  /// **'Transfert sortant'**
  String get lsEvTransferOut;

  /// No description provided for @lsEvLayingStart.
  ///
  /// In fr, this message translates to:
  /// **'Mise en ponte'**
  String get lsEvLayingStart;

  /// No description provided for @lsNewArrival.
  ///
  /// In fr, this message translates to:
  /// **'Nouvel arrivage'**
  String get lsNewArrival;

  /// No description provided for @lsTransferOutTitle.
  ///
  /// In fr, this message translates to:
  /// **'Transfert vers une autre ferme'**
  String get lsTransferOutTitle;

  /// No description provided for @lsHintArrival.
  ///
  /// In fr, this message translates to:
  /// **'Renfort de poules ajouté au cheptel existant.'**
  String get lsHintArrival;

  /// No description provided for @lsHintTransferIn.
  ///
  /// In fr, this message translates to:
  /// **'Poules reçues d’une autre ferme.'**
  String get lsHintTransferIn;

  /// No description provided for @lsHintTransferOut.
  ///
  /// In fr, this message translates to:
  /// **'Les deux fermes sont mises à jour ensemble.'**
  String get lsHintTransferOut;

  /// No description provided for @lsHintCulling.
  ///
  /// In fr, this message translates to:
  /// **'Bêtes sorties en fin de cycle sans être vendues. Une réforme vendue s’enregistre dans Ventes : elle sort du cheptel avec la vente.'**
  String get lsHintCulling;

  /// No description provided for @lsHintMortality.
  ///
  /// In fr, this message translates to:
  /// **'Poules mortes.'**
  String get lsHintMortality;

  /// No description provided for @lsHintLayingStart.
  ///
  /// In fr, this message translates to:
  /// **'Des poussins passent en pondeuses.'**
  String get lsHintLayingStart;

  /// No description provided for @lsActionIn.
  ///
  /// In fr, this message translates to:
  /// **'Entrant'**
  String get lsActionIn;

  /// No description provided for @lsActionOut.
  ///
  /// In fr, this message translates to:
  /// **'Sortant'**
  String get lsActionOut;

  /// No description provided for @lsMovementSaved.
  ///
  /// In fr, this message translates to:
  /// **'{count} : {movement} enregistré.'**
  String lsMovementSaved(String count, String movement);

  /// No description provided for @lsMovementFailedAction.
  ///
  /// In fr, this message translates to:
  /// **'Le mouvement n’a pas pu être enregistré.'**
  String get lsMovementFailedAction;

  /// No description provided for @lsNumberOf.
  ///
  /// In fr, this message translates to:
  /// **'Nombre de {animals}'**
  String lsNumberOf(String animals);

  /// No description provided for @lsPresent.
  ///
  /// In fr, this message translates to:
  /// **'Effectif présent : {count}.'**
  String lsPresent(String count);

  /// No description provided for @lsPresentBoth.
  ///
  /// In fr, this message translates to:
  /// **'Effectif présent : {layers}, {chicks}.'**
  String lsPresentBoth(String layers, String chicks);

  /// No description provided for @lsRemaining.
  ///
  /// In fr, this message translates to:
  /// **'Effectif restant : {count}.'**
  String lsRemaining(String count);

  /// No description provided for @lsNote.
  ///
  /// In fr, this message translates to:
  /// **'Note'**
  String get lsNote;

  /// No description provided for @lsNoteHintOut.
  ///
  /// In fr, this message translates to:
  /// **'Transporteur, motif.'**
  String get lsNoteHintOut;

  /// No description provided for @lsNoteHintIn.
  ///
  /// In fr, this message translates to:
  /// **'Provenance, race, motif.'**
  String get lsNoteHintIn;

  /// No description provided for @lsNoOtherFarm.
  ///
  /// In fr, this message translates to:
  /// **'Aucune autre ferme dans votre organisation.'**
  String get lsNoOtherFarm;

  /// No description provided for @lsDestination.
  ///
  /// In fr, this message translates to:
  /// **'Ferme de destination'**
  String get lsDestination;

  /// No description provided for @lsChooseFarm.
  ///
  /// In fr, this message translates to:
  /// **'Choisir la ferme'**
  String get lsChooseFarm;

  /// No description provided for @lsSaved.
  ///
  /// In fr, this message translates to:
  /// **'Enregistré'**
  String get lsSaved;

  /// No description provided for @lsMovementsUnreadableCanRecord.
  ///
  /// In fr, this message translates to:
  /// **'Les mouvements n’ont pas pu être lus. Vous pouvez tout de même en enregistrer un.'**
  String get lsMovementsUnreadableCanRecord;

  /// No description provided for @lsMovementsUnreadable.
  ///
  /// In fr, this message translates to:
  /// **'Les mouvements n’ont pas pu être lus.'**
  String get lsMovementsUnreadable;

  /// No description provided for @lsNoArrival.
  ///
  /// In fr, this message translates to:
  /// **'Aucun arrivage enregistré. Le premier porte l’effectif de départ de la ferme.'**
  String get lsNoArrival;

  /// No description provided for @lsNoMovement.
  ///
  /// In fr, this message translates to:
  /// **'Aucun transfert, réforme ni mise en ponte enregistré.'**
  String get lsNoMovement;

  /// No description provided for @lsLoading.
  ///
  /// In fr, this message translates to:
  /// **'Chargement du cheptel'**
  String get lsLoading;

  /// No description provided for @lsUnavailableTitle.
  ///
  /// In fr, this message translates to:
  /// **'Cheptel indisponible'**
  String get lsUnavailableTitle;

  /// No description provided for @lsUnavailableDescription.
  ///
  /// In fr, this message translates to:
  /// **'L’effectif n’a pas pu être lu. Vérifiez votre connexion, puis réessayez.'**
  String get lsUnavailableDescription;

  /// No description provided for @lsNoHenTitle.
  ///
  /// In fr, this message translates to:
  /// **'Aucune poule'**
  String get lsNoHenTitle;

  /// No description provided for @lsNoHenDeclare.
  ///
  /// In fr, this message translates to:
  /// **'Déclarez la mise en place du cheptel. C’est elle qui porte l’effectif de départ, et tout se compte à partir d’elle.'**
  String get lsNoHenDeclare;

  /// No description provided for @lsDeclarePlacement.
  ///
  /// In fr, this message translates to:
  /// **'Déclarer la mise en place'**
  String get lsDeclarePlacement;

  /// No description provided for @lsReceiveChicks.
  ///
  /// In fr, this message translates to:
  /// **'Recevoir une bande de poussins'**
  String get lsReceiveChicks;

  /// No description provided for @lsTotalAnimals.
  ///
  /// In fr, this message translates to:
  /// **'Total : {count} bêtes. Le taux de ponte ne compte que les pondeuses.'**
  String lsTotalAnimals(String count);

  /// No description provided for @lsMovementsIn.
  ///
  /// In fr, this message translates to:
  /// **'Mouvements d’entrée'**
  String get lsMovementsIn;

  /// No description provided for @lsMovementsOut.
  ///
  /// In fr, this message translates to:
  /// **'Mouvements de sortie'**
  String get lsMovementsOut;

  /// No description provided for @lsAgeWeeks.
  ///
  /// In fr, this message translates to:
  /// **'{count} semaines'**
  String lsAgeWeeks(int count);

  /// No description provided for @lsChickPresentOne.
  ///
  /// In fr, this message translates to:
  /// **'poussin présent'**
  String get lsChickPresentOne;

  /// No description provided for @lsChickPresentMany.
  ///
  /// In fr, this message translates to:
  /// **'poussins présents'**
  String get lsChickPresentMany;

  /// No description provided for @lsLayerPresentOne.
  ///
  /// In fr, this message translates to:
  /// **'pondeuse présente'**
  String get lsLayerPresentOne;

  /// No description provided for @lsLayerPresentMany.
  ///
  /// In fr, this message translates to:
  /// **'pondeuses présentes'**
  String get lsLayerPresentMany;

  /// No description provided for @lsMortalityRateUnreadable.
  ///
  /// In fr, this message translates to:
  /// **'Le taux de mortalité n’a pas pu être lu.'**
  String get lsMortalityRateUnreadable;

  /// No description provided for @lsMortalityThisMonth.
  ///
  /// In fr, this message translates to:
  /// **'Mortalité ce mois-ci'**
  String get lsMortalityThisMonth;

  /// No description provided for @lsDeathsThisMonth.
  ///
  /// In fr, this message translates to:
  /// **'Morts ce mois-ci'**
  String get lsDeathsThisMonth;

  /// No description provided for @lsStartLaying.
  ///
  /// In fr, this message translates to:
  /// **'Mettre en ponte'**
  String get lsStartLaying;

  /// No description provided for @lsHowManyArrive.
  ///
  /// In fr, this message translates to:
  /// **'Indiquez combien de {animals} arrivent.'**
  String lsHowManyArrive(String animals);

  /// No description provided for @lsPlacementFailedAction.
  ///
  /// In fr, this message translates to:
  /// **'La mise en place n’a pas pu être enregistrée.'**
  String get lsPlacementFailedAction;

  /// No description provided for @lsPlacementLayers.
  ///
  /// In fr, this message translates to:
  /// **'Mise en place des pondeuses'**
  String get lsPlacementLayers;

  /// No description provided for @lsPlacementChicks.
  ///
  /// In fr, this message translates to:
  /// **'Arrivée d’une bande de poussins'**
  String get lsPlacementChicks;

  /// No description provided for @lsBreed.
  ///
  /// In fr, this message translates to:
  /// **'Race'**
  String get lsBreed;

  /// No description provided for @lsBreedHint.
  ///
  /// In fr, this message translates to:
  /// **'Facultatif. Par exemple : Isa Brown.'**
  String get lsBreedHint;

  /// No description provided for @lsPlacementDate.
  ///
  /// In fr, this message translates to:
  /// **'Date de mise en place'**
  String get lsPlacementDate;

  /// No description provided for @lsHatchDate.
  ///
  /// In fr, this message translates to:
  /// **'Date d’éclosion'**
  String get lsHatchDate;

  /// No description provided for @lsHatchHint.
  ///
  /// In fr, this message translates to:
  /// **'Donne l’âge du cheptel, qui interprète le taux de ponte.'**
  String get lsHatchHint;

  /// No description provided for @lsNotProvidedFem.
  ///
  /// In fr, this message translates to:
  /// **'Non renseignée'**
  String get lsNotProvidedFem;

  /// No description provided for @lsLayingStartSaved.
  ///
  /// In fr, this message translates to:
  /// **'{chicks} mis en ponte. Pondeuses : {layers}.'**
  String lsLayingStartSaved(String chicks, int layers);

  /// No description provided for @lsLayingStartFailedAction.
  ///
  /// In fr, this message translates to:
  /// **'La mise en ponte n’a pas pu être enregistrée.'**
  String get lsLayingStartFailedAction;

  /// No description provided for @lsChicksJoinLayers.
  ///
  /// In fr, this message translates to:
  /// **'Les poussins rejoignent les pondeuses.'**
  String get lsChicksJoinLayers;

  /// No description provided for @lsChicksPresentAndLayers.
  ///
  /// In fr, this message translates to:
  /// **'{chicks} présents, {layers}.'**
  String lsChicksPresentAndLayers(String chicks, String layers);

  /// No description provided for @lsLayingStartDay.
  ///
  /// In fr, this message translates to:
  /// **'Jour de la mise en ponte'**
  String get lsLayingStartDay;

  /// No description provided for @lsHowManyChicksMove.
  ///
  /// In fr, this message translates to:
  /// **'Combien de poussins passent en ponte'**
  String get lsHowManyChicksMove;

  /// No description provided for @lsLayingRateFromThatDay.
  ///
  /// In fr, this message translates to:
  /// **'Le taux de ponte les comptera à partir de ce jour.'**
  String get lsLayingRateFromThatDay;

  /// No description provided for @lsDeclarationSaved.
  ///
  /// In fr, this message translates to:
  /// **'Déclaration enregistrée'**
  String get lsDeclarationSaved;

  /// No description provided for @lsMortalitiesDeclared.
  ///
  /// In fr, this message translates to:
  /// **'Mortalités déclarées'**
  String get lsMortalitiesDeclared;

  /// No description provided for @lsMortalityHistoryUnreadable.
  ///
  /// In fr, this message translates to:
  /// **'L’historique n’a pas pu être lu. Vous pouvez tout de même déclarer une mortalité.'**
  String get lsMortalityHistoryUnreadable;

  /// No description provided for @lsNoMortality.
  ///
  /// In fr, this message translates to:
  /// **'Aucune mortalité déclarée. C’est la bonne nouvelle que cet écran peut donner.'**
  String get lsNoMortality;

  /// No description provided for @lsCauseUnspecified.
  ///
  /// In fr, this message translates to:
  /// **'Cause non précisée'**
  String get lsCauseUnspecified;

  /// No description provided for @lsNothingToDeclare.
  ///
  /// In fr, this message translates to:
  /// **'Il n’y a rien à déclarer tant que la mise en place du cheptel n’est pas enregistrée.'**
  String get lsNothingToDeclare;

  /// No description provided for @lsMortalityFailedAction.
  ///
  /// In fr, this message translates to:
  /// **'La déclaration n’a pas pu être enregistrée.'**
  String get lsMortalityFailedAction;

  /// No description provided for @lsDeclareMortality.
  ///
  /// In fr, this message translates to:
  /// **'Déclarer une mortalité'**
  String get lsDeclareMortality;

  /// No description provided for @lsMortalityDay.
  ///
  /// In fr, this message translates to:
  /// **'Jour de la mortalité'**
  String get lsMortalityDay;

  /// No description provided for @lsHowManyLayersDied.
  ///
  /// In fr, this message translates to:
  /// **'Combien de pondeuses mortes'**
  String get lsHowManyLayersDied;

  /// No description provided for @lsHowManyChicksDied.
  ///
  /// In fr, this message translates to:
  /// **'Combien de poussins morts'**
  String get lsHowManyChicksDied;

  /// No description provided for @lsSuspectedCause.
  ///
  /// In fr, this message translates to:
  /// **'Cause présumée'**
  String get lsSuspectedCause;

  /// No description provided for @lsDeclare.
  ///
  /// In fr, this message translates to:
  /// **'Déclarer'**
  String get lsDeclare;

  /// No description provided for @lsLabelWithNote.
  ///
  /// In fr, this message translates to:
  /// **'{label} : {note}'**
  String lsLabelWithNote(String label, String note);

  /// No description provided for @invCatFeed.
  ///
  /// In fr, this message translates to:
  /// **'Aliment'**
  String get invCatFeed;

  /// No description provided for @invCatHealth.
  ///
  /// In fr, this message translates to:
  /// **'Santé animale'**
  String get invCatHealth;

  /// No description provided for @invCatEnergy.
  ///
  /// In fr, this message translates to:
  /// **'Énergie'**
  String get invCatEnergy;

  /// No description provided for @invCatEquipment.
  ///
  /// In fr, this message translates to:
  /// **'Matériel'**
  String get invCatEquipment;

  /// No description provided for @invCatPackaging.
  ///
  /// In fr, this message translates to:
  /// **'Emballage'**
  String get invCatPackaging;

  /// No description provided for @invCatOther.
  ///
  /// In fr, this message translates to:
  /// **'Autre'**
  String get invCatOther;

  /// No description provided for @invMvPurchase.
  ///
  /// In fr, this message translates to:
  /// **'Achat'**
  String get invMvPurchase;

  /// No description provided for @invMvAdjustmentIn.
  ///
  /// In fr, this message translates to:
  /// **'Correction en hausse'**
  String get invMvAdjustmentIn;

  /// No description provided for @invMvTransferIn.
  ///
  /// In fr, this message translates to:
  /// **'Transfert entrant'**
  String get invMvTransferIn;

  /// No description provided for @invMvConsumption.
  ///
  /// In fr, this message translates to:
  /// **'Consommation'**
  String get invMvConsumption;

  /// No description provided for @invMvLoss.
  ///
  /// In fr, this message translates to:
  /// **'Perte'**
  String get invMvLoss;

  /// No description provided for @invMvAdjustmentOut.
  ///
  /// In fr, this message translates to:
  /// **'Correction en baisse'**
  String get invMvAdjustmentOut;

  /// No description provided for @invMvTransferOut.
  ///
  /// In fr, this message translates to:
  /// **'Transfert sortant'**
  String get invMvTransferOut;

  /// No description provided for @invStateAll.
  ///
  /// In fr, this message translates to:
  /// **'Tous'**
  String get invStateAll;

  /// No description provided for @invStateNormal.
  ///
  /// In fr, this message translates to:
  /// **'Normal'**
  String get invStateNormal;

  /// No description provided for @invStateLow.
  ///
  /// In fr, this message translates to:
  /// **'Sous le seuil'**
  String get invStateLow;

  /// No description provided for @invUnknown.
  ///
  /// In fr, this message translates to:
  /// **'Inconnu'**
  String get invUnknown;

  /// No description provided for @invEntry.
  ///
  /// In fr, this message translates to:
  /// **'Entrée'**
  String get invEntry;

  /// No description provided for @invExit.
  ///
  /// In fr, this message translates to:
  /// **'Sortie'**
  String get invExit;

  /// No description provided for @invCurrentStock.
  ///
  /// In fr, this message translates to:
  /// **'Stock actuel'**
  String get invCurrentStock;

  /// No description provided for @invCategory.
  ///
  /// In fr, this message translates to:
  /// **'Catégorie'**
  String get invCategory;

  /// No description provided for @invState.
  ///
  /// In fr, this message translates to:
  /// **'État'**
  String get invState;

  /// No description provided for @invAll.
  ///
  /// In fr, this message translates to:
  /// **'Toutes'**
  String get invAll;

  /// No description provided for @invArticle.
  ///
  /// In fr, this message translates to:
  /// **'Article'**
  String get invArticle;

  /// No description provided for @invThreshold.
  ///
  /// In fr, this message translates to:
  /// **'Seuil minimal'**
  String get invThreshold;

  /// No description provided for @invAlertThreshold.
  ///
  /// In fr, this message translates to:
  /// **'Seuil d’alerte'**
  String get invAlertThreshold;

  /// No description provided for @invNoThreshold.
  ///
  /// In fr, this message translates to:
  /// **'Aucun seuil'**
  String get invNoThreshold;

  /// No description provided for @invWithoutThreshold.
  ///
  /// In fr, this message translates to:
  /// **'Sans seuil'**
  String get invWithoutThreshold;

  /// No description provided for @invNone.
  ///
  /// In fr, this message translates to:
  /// **'Aucun'**
  String get invNone;

  /// No description provided for @invNoneFem.
  ///
  /// In fr, this message translates to:
  /// **'Aucune'**
  String get invNoneFem;

  /// No description provided for @feedExitSaved.
  ///
  /// In fr, this message translates to:
  /// **'Sortie de {quantity} {unit}{elision, select, vowel{ d’} other{ de }}{item} enregistrée.'**
  String feedExitSaved(
    String quantity,
    String unit,
    String item,
    String elision,
  );

  /// No description provided for @feedExitFailedAction.
  ///
  /// In fr, this message translates to:
  /// **'La sortie n’a pas pu être enregistrée.'**
  String get feedExitFailedAction;

  /// No description provided for @feedNewExit.
  ///
  /// In fr, this message translates to:
  /// **'Nouvelle sortie'**
  String get feedNewExit;

  /// No description provided for @feedType.
  ///
  /// In fr, this message translates to:
  /// **'Type d’aliment'**
  String get feedType;

  /// No description provided for @feedChoose.
  ///
  /// In fr, this message translates to:
  /// **'Choisir l’aliment'**
  String get feedChoose;

  /// No description provided for @feedExitDay.
  ///
  /// In fr, this message translates to:
  /// **'Jour de la sortie'**
  String get feedExitDay;

  /// No description provided for @feedQuantityOut.
  ///
  /// In fr, this message translates to:
  /// **'Quantité sortie'**
  String get feedQuantityOut;

  /// No description provided for @feedQuantityOutUnit.
  ///
  /// In fr, this message translates to:
  /// **'Quantité sortie ({unit})'**
  String feedQuantityOutUnit(String unit);

  /// No description provided for @feedChooseToSeeStock.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez l’aliment pour voir le stock disponible.'**
  String get feedChooseToSeeStock;

  /// No description provided for @feedAvailableStock.
  ///
  /// In fr, this message translates to:
  /// **'Stock disponible'**
  String get feedAvailableStock;

  /// No description provided for @feedBelowThreshold.
  ///
  /// In fr, this message translates to:
  /// **'Sous le seuil d’alerte.'**
  String get feedBelowThreshold;

  /// No description provided for @feedLoading.
  ///
  /// In fr, this message translates to:
  /// **'Chargement de l’aliment'**
  String get feedLoading;

  /// No description provided for @feedUnavailableTitle.
  ///
  /// In fr, this message translates to:
  /// **'Aliment indisponible'**
  String get feedUnavailableTitle;

  /// No description provided for @feedUnavailableDescription.
  ///
  /// In fr, this message translates to:
  /// **'La liste des aliments n’a pas pu être lue. Vérifiez votre connexion, puis réessayez.'**
  String get feedUnavailableDescription;

  /// No description provided for @feedNoneTitle.
  ///
  /// In fr, this message translates to:
  /// **'Aucun aliment en stock'**
  String get feedNoneTitle;

  /// No description provided for @feedNoneDescription.
  ///
  /// In fr, this message translates to:
  /// **'Le gestionnaire n’a pas encore déclaré d’article d’aliment. Il n’y a donc rien à sortir.'**
  String get feedNoneDescription;

  /// No description provided for @feedExitsTitle.
  ///
  /// In fr, this message translates to:
  /// **'Sorties d’aliment'**
  String get feedExitsTitle;

  /// No description provided for @feedHistoryUnreadable.
  ///
  /// In fr, this message translates to:
  /// **'L’historique n’a pas pu être lu. Vous pouvez tout de même enregistrer une sortie.'**
  String get feedHistoryUnreadable;

  /// No description provided for @feedNoExitYet.
  ///
  /// In fr, this message translates to:
  /// **'Aucune sortie enregistrée pour le moment.'**
  String get feedNoExitYet;

  /// No description provided for @invLoading.
  ///
  /// In fr, this message translates to:
  /// **'Chargement des stocks'**
  String get invLoading;

  /// No description provided for @invUnavailableTitle.
  ///
  /// In fr, this message translates to:
  /// **'Stocks indisponibles'**
  String get invUnavailableTitle;

  /// No description provided for @invUnavailableDescription.
  ///
  /// In fr, this message translates to:
  /// **'Le stock n’a pas pu être lu. Vérifiez votre connexion, puis réessayez.'**
  String get invUnavailableDescription;

  /// No description provided for @invNoItemTitle.
  ///
  /// In fr, this message translates to:
  /// **'Aucun article'**
  String get invNoItemTitle;

  /// No description provided for @invNoItemDescription.
  ///
  /// In fr, this message translates to:
  /// **'Déclarez ce que la ferme tient en stock : aliment, produits vétérinaires, emballages.'**
  String get invNoItemDescription;

  /// No description provided for @invCreateItem.
  ///
  /// In fr, this message translates to:
  /// **'Créer un article'**
  String get invCreateItem;

  /// No description provided for @invSearch.
  ///
  /// In fr, this message translates to:
  /// **'Rechercher un article'**
  String get invSearch;

  /// No description provided for @invClearSearch.
  ///
  /// In fr, this message translates to:
  /// **'Effacer la recherche'**
  String get invClearSearch;

  /// No description provided for @invFilter.
  ///
  /// In fr, this message translates to:
  /// **'Filtrer'**
  String get invFilter;

  /// No description provided for @invBelowOnly.
  ///
  /// In fr, this message translates to:
  /// **'Sous le seuil uniquement'**
  String get invBelowOnly;

  /// No description provided for @invFilterTitle.
  ///
  /// In fr, this message translates to:
  /// **'Filtrer les articles'**
  String get invFilterTitle;

  /// No description provided for @invClearAll.
  ///
  /// In fr, this message translates to:
  /// **'Tout effacer'**
  String get invClearAll;

  /// No description provided for @invSeeItems.
  ///
  /// In fr, this message translates to:
  /// **'Voir les articles'**
  String get invSeeItems;

  /// No description provided for @invActions.
  ///
  /// In fr, this message translates to:
  /// **'Actions'**
  String get invActions;

  /// No description provided for @invStockMovement.
  ///
  /// In fr, this message translates to:
  /// **'Mouvement de stock'**
  String get invStockMovement;

  /// No description provided for @invNoneShown.
  ///
  /// In fr, this message translates to:
  /// **'Aucun article affiché sur {total}'**
  String invNoneShown(int total);

  /// No description provided for @invShowingOne.
  ///
  /// In fr, this message translates to:
  /// **'Affichage de {from} à {to} sur {total} article'**
  String invShowingOne(int from, int to, int total);

  /// No description provided for @invShowingMany.
  ///
  /// In fr, this message translates to:
  /// **'Affichage de {from} à {to} sur {total} articles'**
  String invShowingMany(int from, int to, int total);

  /// No description provided for @invPreviousPage.
  ///
  /// In fr, this message translates to:
  /// **'Page précédente'**
  String get invPreviousPage;

  /// No description provided for @invNextPage.
  ///
  /// In fr, this message translates to:
  /// **'Page suivante'**
  String get invNextPage;

  /// No description provided for @invPerPage.
  ///
  /// In fr, this message translates to:
  /// **'{size} / page'**
  String invPerPage(int size);

  /// No description provided for @invNoMatch.
  ///
  /// In fr, this message translates to:
  /// **'Aucun article ne correspond'**
  String get invNoMatch;

  /// No description provided for @invClearFilters.
  ///
  /// In fr, this message translates to:
  /// **'Effacer les filtres'**
  String get invClearFilters;

  /// No description provided for @invCloseDetail.
  ///
  /// In fr, this message translates to:
  /// **'Fermer le détail'**
  String get invCloseDetail;

  /// No description provided for @invAutonomy.
  ///
  /// In fr, this message translates to:
  /// **'Environ {days} jours d’autonomie pour {animals}'**
  String invAutonomy(int days, String animals);

  /// No description provided for @invBirds.
  ///
  /// In fr, this message translates to:
  /// **'{count} bêtes'**
  String invBirds(String count);

  /// No description provided for @invInformation.
  ///
  /// In fr, this message translates to:
  /// **'Informations'**
  String get invInformation;

  /// No description provided for @invUnit.
  ///
  /// In fr, this message translates to:
  /// **'Unité'**
  String get invUnit;

  /// No description provided for @invLastUpdate.
  ///
  /// In fr, this message translates to:
  /// **'Dernière mise à jour'**
  String get invLastUpdate;

  /// No description provided for @invFullHistory.
  ///
  /// In fr, this message translates to:
  /// **'Historique complet'**
  String get invFullHistory;

  /// No description provided for @invRecentHistory.
  ///
  /// In fr, this message translates to:
  /// **'Historique récent'**
  String get invRecentHistory;

  /// No description provided for @invHistoryUnreadable.
  ///
  /// In fr, this message translates to:
  /// **'L’historique n’a pas pu être lu. Le niveau ci-dessus, lui, est à jour.'**
  String get invHistoryUnreadable;

  /// No description provided for @invNoMovement.
  ///
  /// In fr, this message translates to:
  /// **'Aucun mouvement sur cet article.'**
  String get invNoMovement;

  /// No description provided for @invSeeAllHistoryCount.
  ///
  /// In fr, this message translates to:
  /// **'Voir tout l’historique ({count})'**
  String invSeeAllHistoryCount(int count);

  /// No description provided for @invSeeAllHistory.
  ///
  /// In fr, this message translates to:
  /// **'Voir tout l’historique'**
  String get invSeeAllHistory;

  /// No description provided for @invColDate.
  ///
  /// In fr, this message translates to:
  /// **'Date'**
  String get invColDate;

  /// No description provided for @invColType.
  ///
  /// In fr, this message translates to:
  /// **'Type'**
  String get invColType;

  /// No description provided for @invColQuantity.
  ///
  /// In fr, this message translates to:
  /// **'Quantité'**
  String get invColQuantity;

  /// No description provided for @invColUser.
  ///
  /// In fr, this message translates to:
  /// **'Utilisateur'**
  String get invColUser;

  /// No description provided for @invReversalReason.
  ///
  /// In fr, this message translates to:
  /// **'Annulation par le gestionnaire'**
  String get invReversalReason;

  /// No description provided for @invReversalFailedAction.
  ///
  /// In fr, this message translates to:
  /// **'L’annulation a échoué.'**
  String get invReversalFailedAction;

  /// No description provided for @invReverseQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Annuler ce mouvement ?'**
  String get invReverseQuestion;

  /// No description provided for @invReverseExplanation.
  ///
  /// In fr, this message translates to:
  /// **'Le mouvement reste dans l’historique. Un mouvement inverse sera écrit à la date du jour pour le compenser : c’est ainsi qu’une correction reste traçable.'**
  String get invReverseExplanation;

  /// No description provided for @commonNo.
  ///
  /// In fr, this message translates to:
  /// **'Non'**
  String get commonNo;

  /// No description provided for @invReverseConfirm.
  ///
  /// In fr, this message translates to:
  /// **'Annuler le mouvement'**
  String get invReverseConfirm;

  /// No description provided for @invReversalSuffix.
  ///
  /// In fr, this message translates to:
  /// **'{type} (annulation)'**
  String invReversalSuffix(String type);

  /// No description provided for @invEnterQuantity.
  ///
  /// In fr, this message translates to:
  /// **'Indiquez la quantité.'**
  String get invEnterQuantity;

  /// No description provided for @invStockEntry.
  ///
  /// In fr, this message translates to:
  /// **'Entrée de stock'**
  String get invStockEntry;

  /// No description provided for @invStockExit.
  ///
  /// In fr, this message translates to:
  /// **'Sortie de stock'**
  String get invStockExit;

  /// No description provided for @invQuantityIn.
  ///
  /// In fr, this message translates to:
  /// **'Quantité en {unit}'**
  String invQuantityIn(String unit);

  /// No description provided for @invUnitCost.
  ///
  /// In fr, this message translates to:
  /// **'Coût unitaire ({currency})'**
  String invUnitCost(String currency);

  /// No description provided for @invUnitCostHelper.
  ///
  /// In fr, this message translates to:
  /// **'Facultatif. Laissé vide, le coût reste inconnu : il ne vaut jamais zéro.'**
  String get invUnitCostHelper;

  /// No description provided for @invNoteHelper.
  ///
  /// In fr, this message translates to:
  /// **'Facultatif. Fournisseur, motif de la perte.'**
  String get invNoteHelper;

  /// No description provided for @invMovementDate.
  ///
  /// In fr, this message translates to:
  /// **'Date du mouvement'**
  String get invMovementDate;

  /// No description provided for @invNameRequired.
  ///
  /// In fr, this message translates to:
  /// **'Donnez un nom à l’article.'**
  String get invNameRequired;

  /// No description provided for @invCreateFailedAction.
  ///
  /// In fr, this message translates to:
  /// **'L’article n’a pas pu être créé.'**
  String get invCreateFailedAction;

  /// No description provided for @invNewItem.
  ///
  /// In fr, this message translates to:
  /// **'Nouvel article'**
  String get invNewItem;

  /// No description provided for @invStockUnit.
  ///
  /// In fr, this message translates to:
  /// **'Unité de tenue du stock'**
  String get invStockUnit;

  /// No description provided for @invThresholdHelper.
  ///
  /// In fr, this message translates to:
  /// **'Facultatif. En dessous, l’écran prévient.'**
  String get invThresholdHelper;

  /// No description provided for @invFeeds.
  ///
  /// In fr, this message translates to:
  /// **'Nourrit'**
  String get invFeeds;

  /// No description provided for @invRationPerDay.
  ///
  /// In fr, this message translates to:
  /// **'Ration par {animal} et par jour'**
  String invRationPerDay(String animal);

  /// No description provided for @invRationHelper.
  ///
  /// In fr, this message translates to:
  /// **'En unité de stock. Par exemple 0,12 kg pour une pondeuse, 0,045 kg pour un poussin. C’est elle qui donne l’autonomie en jours.'**
  String get invRationHelper;

  /// No description provided for @invCreate.
  ///
  /// In fr, this message translates to:
  /// **'Créer l’article'**
  String get invCreate;

  /// No description provided for @invReverseTooltip.
  ///
  /// In fr, this message translates to:
  /// **'Annuler ce mouvement'**
  String get invReverseTooltip;

  /// No description provided for @finStatusDraft.
  ///
  /// In fr, this message translates to:
  /// **'Brouillon'**
  String get finStatusDraft;

  /// No description provided for @finStatusConfirmed.
  ///
  /// In fr, this message translates to:
  /// **'Confirmé'**
  String get finStatusConfirmed;

  /// No description provided for @finStatusCancelled.
  ///
  /// In fr, this message translates to:
  /// **'Annulé'**
  String get finStatusCancelled;

  /// No description provided for @finStatusReversed.
  ///
  /// In fr, this message translates to:
  /// **'Contre-passé'**
  String get finStatusReversed;

  /// No description provided for @finExpFeed.
  ///
  /// In fr, this message translates to:
  /// **'Aliment'**
  String get finExpFeed;

  /// No description provided for @finExpHealth.
  ///
  /// In fr, this message translates to:
  /// **'Santé animale'**
  String get finExpHealth;

  /// No description provided for @finExpEnergy.
  ///
  /// In fr, this message translates to:
  /// **'Énergie'**
  String get finExpEnergy;

  /// No description provided for @finExpStaff.
  ///
  /// In fr, this message translates to:
  /// **'Personnel'**
  String get finExpStaff;

  /// No description provided for @finExpTransport.
  ///
  /// In fr, this message translates to:
  /// **'Transport'**
  String get finExpTransport;

  /// No description provided for @finExpMaintenance.
  ///
  /// In fr, this message translates to:
  /// **'Entretien'**
  String get finExpMaintenance;

  /// No description provided for @finExpOther.
  ///
  /// In fr, this message translates to:
  /// **'Autre'**
  String get finExpOther;

  /// No description provided for @finSaleEggs.
  ///
  /// In fr, this message translates to:
  /// **'Œufs'**
  String get finSaleEggs;

  /// No description provided for @finSaleCullHens.
  ///
  /// In fr, this message translates to:
  /// **'Poules de réforme'**
  String get finSaleCullHens;

  /// No description provided for @finSaleManure.
  ///
  /// In fr, this message translates to:
  /// **'Fiente'**
  String get finSaleManure;

  /// No description provided for @finSaleOther.
  ///
  /// In fr, this message translates to:
  /// **'Autre'**
  String get finSaleOther;

  /// No description provided for @finPayCash.
  ///
  /// In fr, this message translates to:
  /// **'Espèces'**
  String get finPayCash;

  /// No description provided for @finPayOrangeMoney.
  ///
  /// In fr, this message translates to:
  /// **'Orange Money'**
  String get finPayOrangeMoney;

  /// No description provided for @finPayMtnMoney.
  ///
  /// In fr, this message translates to:
  /// **'MTN MoMo'**
  String get finPayMtnMoney;

  /// No description provided for @finPayWave.
  ///
  /// In fr, this message translates to:
  /// **'Wave'**
  String get finPayWave;

  /// No description provided for @finPayMobileMoney.
  ///
  /// In fr, this message translates to:
  /// **'Autre mobile money'**
  String get finPayMobileMoney;

  /// No description provided for @finPayBankTransfer.
  ///
  /// In fr, this message translates to:
  /// **'Virement'**
  String get finPayBankTransfer;

  /// No description provided for @finPayOther.
  ///
  /// In fr, this message translates to:
  /// **'Autre'**
  String get finPayOther;

  /// No description provided for @finScopeAll.
  ///
  /// In fr, this message translates to:
  /// **'Toutes'**
  String get finScopeAll;

  /// No description provided for @finScopeChicks.
  ///
  /// In fr, this message translates to:
  /// **'Poussins'**
  String get finScopeChicks;

  /// No description provided for @finScopeLayers.
  ///
  /// In fr, this message translates to:
  /// **'Pondeuses'**
  String get finScopeLayers;

  /// No description provided for @finScopeShared.
  ///
  /// In fr, this message translates to:
  /// **'Communes'**
  String get finScopeShared;

  /// No description provided for @finEntryLockedExpense.
  ///
  /// In fr, this message translates to:
  /// **'Cette dépense a été contre-passée. Elle ne se modifie plus : la contre-écriture qui la corrige en dépend.'**
  String get finEntryLockedExpense;

  /// No description provided for @finEntryLockedSale.
  ///
  /// In fr, this message translates to:
  /// **'Cette vente a été contre-passée. Elle ne se modifie plus : la contre-écriture qui la corrige en dépend.'**
  String get finEntryLockedSale;

  /// No description provided for @finSales.
  ///
  /// In fr, this message translates to:
  /// **'Ventes'**
  String get finSales;

  /// No description provided for @finExpenses.
  ///
  /// In fr, this message translates to:
  /// **'Dépenses'**
  String get finExpenses;

  /// No description provided for @finMargin.
  ///
  /// In fr, this message translates to:
  /// **'Marge'**
  String get finMargin;

  /// No description provided for @finCollected.
  ///
  /// In fr, this message translates to:
  /// **'Encaissé'**
  String get finCollected;

  /// No description provided for @finCostPerTray.
  ///
  /// In fr, this message translates to:
  /// **'Coût par alvéole'**
  String get finCostPerTray;

  /// No description provided for @finTraysProduced.
  ///
  /// In fr, this message translates to:
  /// **'Alvéoles produites'**
  String get finTraysProduced;

  /// No description provided for @finActions.
  ///
  /// In fr, this message translates to:
  /// **'Actions'**
  String get finActions;

  /// No description provided for @finCorrect.
  ///
  /// In fr, this message translates to:
  /// **'Corriger'**
  String get finCorrect;

  /// No description provided for @finRestore.
  ///
  /// In fr, this message translates to:
  /// **'Rétablir'**
  String get finRestore;

  /// No description provided for @finGoBack.
  ///
  /// In fr, this message translates to:
  /// **'Revenir'**
  String get finGoBack;

  /// No description provided for @finCancel.
  ///
  /// In fr, this message translates to:
  /// **'Annuler'**
  String get finCancel;

  /// No description provided for @finMonthClosed.
  ///
  /// In fr, this message translates to:
  /// **'{month} est clôturé'**
  String finMonthClosed(String month);

  /// No description provided for @finMonthClosedNoEntry.
  ///
  /// In fr, this message translates to:
  /// **'{month} est clôturé : aucune écriture n’y entre plus. Choisissez une autre date.'**
  String finMonthClosedNoEntry(String month);

  /// No description provided for @finCustomerUnknown.
  ///
  /// In fr, this message translates to:
  /// **'Client non renseigné'**
  String get finCustomerUnknown;

  /// No description provided for @finOutstanding.
  ///
  /// In fr, this message translates to:
  /// **'Reste dû : {amount}'**
  String finOutstanding(String amount);

  /// No description provided for @finToday.
  ///
  /// In fr, this message translates to:
  /// **'Aujourd’hui'**
  String get finToday;

  /// No description provided for @finDayOne.
  ///
  /// In fr, this message translates to:
  /// **'1 jour'**
  String get finDayOne;

  /// No description provided for @finDaysMany.
  ///
  /// In fr, this message translates to:
  /// **'{count} jours'**
  String finDaysMany(int count);

  /// No description provided for @finNoMovementTitle.
  ///
  /// In fr, this message translates to:
  /// **'Aucun mouvement'**
  String get finNoMovementTitle;

  /// No description provided for @finExpEnterAmount.
  ///
  /// In fr, this message translates to:
  /// **'Indiquez le montant de la dépense.'**
  String get finExpEnterAmount;

  /// No description provided for @finExpSaveFailedAction.
  ///
  /// In fr, this message translates to:
  /// **'La dépense n’a pas pu être enregistrée.'**
  String get finExpSaveFailedAction;

  /// No description provided for @finExpResume.
  ///
  /// In fr, this message translates to:
  /// **'Reprendre la dépense'**
  String get finExpResume;

  /// No description provided for @finExpNew.
  ///
  /// In fr, this message translates to:
  /// **'Nouvelle dépense'**
  String get finExpNew;

  /// No description provided for @finExpCategory.
  ///
  /// In fr, this message translates to:
  /// **'Catégorie'**
  String get finExpCategory;

  /// No description provided for @finExpAttachedTo.
  ///
  /// In fr, this message translates to:
  /// **'Rattachée à'**
  String get finExpAttachedTo;

  /// No description provided for @finExpShared.
  ///
  /// In fr, this message translates to:
  /// **'Commune'**
  String get finExpShared;

  /// No description provided for @finExpHintChicks.
  ///
  /// In fr, this message translates to:
  /// **'Coût d’élevage : hors du coût par alvéole.'**
  String get finExpHintChicks;

  /// No description provided for @finExpHintLayers.
  ///
  /// In fr, this message translates to:
  /// **'Entre dans le coût par alvéole.'**
  String get finExpHintLayers;

  /// No description provided for @finExpHintShared.
  ///
  /// In fr, this message translates to:
  /// **'Électricité, gardien, transport : ce qui sert à toute la ferme. Entre dans le coût par alvéole.'**
  String get finExpHintShared;

  /// No description provided for @finExpAmount.
  ///
  /// In fr, this message translates to:
  /// **'Montant ({currency})'**
  String finExpAmount(String currency);

  /// No description provided for @finExpSupplier.
  ///
  /// In fr, this message translates to:
  /// **'Fournisseur'**
  String get finExpSupplier;

  /// No description provided for @finExpDescription.
  ///
  /// In fr, this message translates to:
  /// **'Description'**
  String get finExpDescription;

  /// No description provided for @finExpDescriptionHelper.
  ///
  /// In fr, this message translates to:
  /// **'Ce que couvre la dépense.'**
  String get finExpDescriptionHelper;

  /// No description provided for @finExpDate.
  ///
  /// In fr, this message translates to:
  /// **'Date de la dépense'**
  String get finExpDate;

  /// No description provided for @finSaveExpense.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrer la dépense'**
  String get finSaveExpense;

  /// No description provided for @finExpUnavailableTitle.
  ///
  /// In fr, this message translates to:
  /// **'Dépenses indisponibles'**
  String get finExpUnavailableTitle;

  /// No description provided for @finExpUnavailableDescription.
  ///
  /// In fr, this message translates to:
  /// **'Les dépenses n’ont pas pu être lues. Vérifiez votre connexion, puis réessayez.'**
  String get finExpUnavailableDescription;

  /// No description provided for @finExpNoneChicks.
  ///
  /// In fr, this message translates to:
  /// **'Aucune dépense poussins'**
  String get finExpNoneChicks;

  /// No description provided for @finExpNoneLayers.
  ///
  /// In fr, this message translates to:
  /// **'Aucune dépense pondeuses'**
  String get finExpNoneLayers;

  /// No description provided for @finExpNoneShared.
  ///
  /// In fr, this message translates to:
  /// **'Aucune dépense commune'**
  String get finExpNoneShared;

  /// No description provided for @finExpNone.
  ///
  /// In fr, this message translates to:
  /// **'Aucune dépense'**
  String get finExpNone;

  /// No description provided for @finExpOthersInAll.
  ///
  /// In fr, this message translates to:
  /// **'Les autres dépenses de la ferme restent dans « Toutes ».'**
  String get finExpOthersInAll;

  /// No description provided for @finExpNoneDescription.
  ///
  /// In fr, this message translates to:
  /// **'Aliment, santé animale, personnel : ce que la ferme paie. C’est ce qui donne le coût de production par alvéole.'**
  String get finExpNoneDescription;

  /// No description provided for @finExpRecord.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrer une dépense'**
  String get finExpRecord;

  /// No description provided for @finExpShort.
  ///
  /// In fr, this message translates to:
  /// **'Dépense'**
  String get finExpShort;

  /// No description provided for @finExpCancel.
  ///
  /// In fr, this message translates to:
  /// **'Annuler la dépense'**
  String get finExpCancel;

  /// No description provided for @finExpCancelQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Annuler cette dépense ?'**
  String get finExpCancelQuestion;

  /// No description provided for @finExpCancelExplanation.
  ///
  /// In fr, this message translates to:
  /// **'Elle sortira de la marge et du coût par alvéole. Elle restera visible dans la liste, barrée : une dépense ne s’efface pas.'**
  String get finExpCancelExplanation;

  /// No description provided for @finExpUpdateFailedAction.
  ///
  /// In fr, this message translates to:
  /// **'La dépense n’a pas pu être modifiée.'**
  String get finExpUpdateFailedAction;

  /// No description provided for @finUnavailableTitle.
  ///
  /// In fr, this message translates to:
  /// **'Finances indisponibles'**
  String get finUnavailableTitle;

  /// No description provided for @finUnavailableDescription.
  ///
  /// In fr, this message translates to:
  /// **'Les chiffres n’ont pas pu être lus. Vérifiez votre connexion, puis réessayez.'**
  String get finUnavailableDescription;

  /// No description provided for @finReceivablesTotal.
  ///
  /// In fr, this message translates to:
  /// **'Total des créances'**
  String get finReceivablesTotal;

  /// No description provided for @finNoEntryYet.
  ///
  /// In fr, this message translates to:
  /// **'Ni vente ni dépense enregistrée sur cette ferme'**
  String get finNoEntryYet;

  /// No description provided for @finFiguresWillAppear.
  ///
  /// In fr, this message translates to:
  /// **'Les chiffres apparaîtront dès la première écriture du gestionnaire.'**
  String get finFiguresWillAppear;

  /// No description provided for @finMarginUnavailableTitle.
  ///
  /// In fr, this message translates to:
  /// **'Marge indisponible'**
  String get finMarginUnavailableTitle;

  /// No description provided for @finMarginUnavailableDescription.
  ///
  /// In fr, this message translates to:
  /// **'Le calcul n’a pas pu être lu. Vérifiez votre connexion, puis réessayez.'**
  String get finMarginUnavailableDescription;

  /// No description provided for @finMarginIn.
  ///
  /// In fr, this message translates to:
  /// **'Marge en {currency}'**
  String finMarginIn(String currency);

  /// No description provided for @finAlreadyCollected.
  ///
  /// In fr, this message translates to:
  /// **'Dont déjà encaissé'**
  String get finAlreadyCollected;

  /// No description provided for @finStillToCollect.
  ///
  /// In fr, this message translates to:
  /// **'Reste à encaisser sur la période'**
  String get finStillToCollect;

  /// No description provided for @finProductionCost.
  ///
  /// In fr, this message translates to:
  /// **'Coût de production'**
  String get finProductionCost;

  /// No description provided for @finPerTray.
  ///
  /// In fr, this message translates to:
  /// **'Par alvéole de 30 œufs'**
  String get finPerTray;

  /// No description provided for @finCostUnreadable.
  ///
  /// In fr, this message translates to:
  /// **'Le coût par alvéole n’a pas pu être lu.'**
  String get finCostUnreadable;

  /// No description provided for @finRearingCost.
  ///
  /// In fr, this message translates to:
  /// **'Élevage des poussins : {amount}, hors du coût par alvéole.'**
  String finRearingCost(String amount);

  /// No description provided for @finTrend.
  ///
  /// In fr, this message translates to:
  /// **'Évolution'**
  String get finTrend;

  /// No description provided for @finMarginPerPeriod.
  ///
  /// In fr, this message translates to:
  /// **'Marge par période, en {currency}'**
  String finMarginPerPeriod(String currency);

  /// No description provided for @finNoMarginTitle.
  ///
  /// In fr, this message translates to:
  /// **'Aucune marge à calculer'**
  String get finNoMarginTitle;

  /// No description provided for @finNoSaleOrExpense.
  ///
  /// In fr, this message translates to:
  /// **'Ni vente ni dépense sur cette ferme'**
  String get finNoSaleOrExpense;

  /// No description provided for @finMarginWillAppear.
  ///
  /// In fr, this message translates to:
  /// **'La marge apparaîtra dès la première écriture.'**
  String get finMarginWillAppear;

  /// No description provided for @finClosureUnreadable.
  ///
  /// In fr, this message translates to:
  /// **'L’état de clôture de ce mois n’a pas pu être lu. Rafraîchissez pour réessayer.'**
  String get finClosureUnreadable;

  /// No description provided for @finReportUnavailableTitle.
  ///
  /// In fr, this message translates to:
  /// **'Bilan indisponible'**
  String get finReportUnavailableTitle;

  /// No description provided for @finReportUnavailableDescription.
  ///
  /// In fr, this message translates to:
  /// **'Les chiffres du mois n’ont pas pu être lus. Vérifiez votre connexion, puis réessayez.'**
  String get finReportUnavailableDescription;

  /// No description provided for @finMonthClosedTitle.
  ///
  /// In fr, this message translates to:
  /// **'Mois clôturé'**
  String get finMonthClosedTitle;

  /// No description provided for @finClosedOn.
  ///
  /// In fr, this message translates to:
  /// **'Arrêté le {date}. Ces chiffres ne bougeront plus.'**
  String finClosedOn(String date);

  /// No description provided for @finClosedBadge.
  ///
  /// In fr, this message translates to:
  /// **'Clos'**
  String get finClosedBadge;

  /// No description provided for @finMonthNotOver.
  ///
  /// In fr, this message translates to:
  /// **'Ce mois n’est pas terminé. Il pourra être clôturé à partir du 1er {month}.'**
  String finMonthNotOver(String month);

  /// No description provided for @finCloseMonth.
  ///
  /// In fr, this message translates to:
  /// **'Clôturer {month}'**
  String finCloseMonth(String month);

  /// No description provided for @finCloseMonthQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Clôturer {month} ?'**
  String finCloseMonthQuestion(String month);

  /// No description provided for @finCloseExplanation.
  ///
  /// In fr, this message translates to:
  /// **'Plus aucune saisie ni correction n’entrera dans ce mois : ni collecte, ni mortalité, ni mouvement de stock, ni dépense, ni vente, ni encaissement.\n\nCette action est définitive. Une erreur découverte ensuite se répare par une écriture datée du mois en cours.'**
  String get finCloseExplanation;

  /// No description provided for @finCloseForGood.
  ///
  /// In fr, this message translates to:
  /// **'Clôturer définitivement'**
  String get finCloseForGood;

  /// No description provided for @finAlreadyClosed.
  ///
  /// In fr, this message translates to:
  /// **'{month} était déjà clôturé.'**
  String finAlreadyClosed(String month);

  /// No description provided for @finNowClosed.
  ///
  /// In fr, this message translates to:
  /// **'{month} est clôturé.'**
  String finNowClosed(String month);

  /// No description provided for @finCloseFailedAction.
  ///
  /// In fr, this message translates to:
  /// **'Le mois n’a pas pu être clôturé.'**
  String get finCloseFailedAction;

  /// No description provided for @finExpenseDetailUnreadable.
  ///
  /// In fr, this message translates to:
  /// **'Le détail des dépenses n’a pas pu être lu. Les totaux ci-dessus restent justes.'**
  String get finExpenseDetailUnreadable;

  /// No description provided for @finExpensesByItem.
  ///
  /// In fr, this message translates to:
  /// **'Dépenses payées, par poste'**
  String get finExpensesByItem;

  /// No description provided for @finExpensesByAttachment.
  ///
  /// In fr, this message translates to:
  /// **'Dépenses par rattachement'**
  String get finExpensesByAttachment;

  /// No description provided for @finChicksOutsideCost.
  ///
  /// In fr, this message translates to:
  /// **'Les poussins restent hors du coût par alvéole'**
  String get finChicksOutsideCost;

  /// No description provided for @finShared.
  ///
  /// In fr, this message translates to:
  /// **'Communes'**
  String get finShared;

  /// No description provided for @finOneDraft.
  ///
  /// In fr, this message translates to:
  /// **'Une écriture de ce mois est encore en brouillon : elle ne compte dans aucun chiffre ci-dessus, et la clôture l’y laissera pour toujours.'**
  String get finOneDraft;

  /// No description provided for @finManyDrafts.
  ///
  /// In fr, this message translates to:
  /// **'{count} écritures de ce mois sont encore en brouillon : elles ne comptent dans aucun chiffre ci-dessus, et la clôture les y laissera pour toujours.'**
  String finManyDrafts(int count);

  /// No description provided for @finNoEntryIn.
  ///
  /// In fr, this message translates to:
  /// **'Ni vente ni dépense en {month}'**
  String finNoEntryIn(String month);

  /// No description provided for @finEmptyMonthCanClose.
  ///
  /// In fr, this message translates to:
  /// **'Un mois sans écriture peut tout de même être clôturé : c’est ce qui permet d’arrêter les mois suivants.'**
  String get finEmptyMonthCanClose;

  /// No description provided for @finPayEnterAmount.
  ///
  /// In fr, this message translates to:
  /// **'Indiquez le montant réglé.'**
  String get finPayEnterAmount;

  /// No description provided for @finPaySaveFailedAction.
  ///
  /// In fr, this message translates to:
  /// **'Le règlement n’a pas pu être enregistré.'**
  String get finPaySaveFailedAction;

  /// No description provided for @finPaymentsOfSale.
  ///
  /// In fr, this message translates to:
  /// **'Règlements de cette vente'**
  String get finPaymentsOfSale;

  /// No description provided for @finRecordPayment.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrer un règlement'**
  String get finRecordPayment;

  /// No description provided for @finSaleOf.
  ///
  /// In fr, this message translates to:
  /// **'Vente du {date}, {amount}'**
  String finSaleOf(String date, String amount);

  /// No description provided for @finSaleSettled.
  ///
  /// In fr, this message translates to:
  /// **'Vente soldée'**
  String get finSaleSettled;

  /// No description provided for @finAmountDue.
  ///
  /// In fr, this message translates to:
  /// **'Reste dû'**
  String get finAmountDue;

  /// No description provided for @finAmountPaid.
  ///
  /// In fr, this message translates to:
  /// **'Montant réglé ({currency})'**
  String finAmountPaid(String currency);

  /// No description provided for @finReference.
  ///
  /// In fr, this message translates to:
  /// **'Référence'**
  String get finReference;

  /// No description provided for @finReferenceHelper.
  ///
  /// In fr, this message translates to:
  /// **'Numéro de transaction mobile money, bordereau. C’est ce qui permet de retrouver un règlement contesté.'**
  String get finReferenceHelper;

  /// No description provided for @finPaymentDate.
  ///
  /// In fr, this message translates to:
  /// **'Date du règlement'**
  String get finPaymentDate;

  /// No description provided for @finWillBeSettled.
  ///
  /// In fr, this message translates to:
  /// **'La vente sera entièrement réglée.'**
  String get finWillBeSettled;

  /// No description provided for @finWillRemain.
  ///
  /// In fr, this message translates to:
  /// **'Il restera {amount}.'**
  String finWillRemain(String amount);

  /// No description provided for @finSavePayment.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrer le règlement'**
  String get finSavePayment;

  /// No description provided for @finPayments.
  ///
  /// In fr, this message translates to:
  /// **'Règlements'**
  String get finPayments;

  /// No description provided for @finRecLoading.
  ///
  /// In fr, this message translates to:
  /// **'Chargement des créances'**
  String get finRecLoading;

  /// No description provided for @finRecUnavailableTitle.
  ///
  /// In fr, this message translates to:
  /// **'Créances indisponibles'**
  String get finRecUnavailableTitle;

  /// No description provided for @finRecUnavailableDescription.
  ///
  /// In fr, this message translates to:
  /// **'Les créances n’ont pas pu être lues. Vérifiez votre connexion, puis réessayez.'**
  String get finRecUnavailableDescription;

  /// No description provided for @finRecNoneTitle.
  ///
  /// In fr, this message translates to:
  /// **'Aucune créance'**
  String get finRecNoneTitle;

  /// No description provided for @finRecNoneDescription.
  ///
  /// In fr, this message translates to:
  /// **'Toutes les ventes confirmées sont réglées. C’est la bonne nouvelle que cet écran peut donner.'**
  String get finRecNoneDescription;

  /// No description provided for @finTotalDue.
  ///
  /// In fr, this message translates to:
  /// **'Total dû'**
  String get finTotalDue;

  /// No description provided for @finUnpaidSaleOne.
  ///
  /// In fr, this message translates to:
  /// **'1 vente non soldée'**
  String get finUnpaidSaleOne;

  /// No description provided for @finUnpaidSalesMany.
  ///
  /// In fr, this message translates to:
  /// **'{count} ventes non soldées'**
  String finUnpaidSalesMany(int count);

  /// No description provided for @finRecIn.
  ///
  /// In fr, this message translates to:
  /// **'Créances en {currency}'**
  String finRecIn(String currency);

  /// No description provided for @finPaid.
  ///
  /// In fr, this message translates to:
  /// **'Réglé'**
  String get finPaid;

  /// No description provided for @finRemaining.
  ///
  /// In fr, this message translates to:
  /// **'Restant'**
  String get finRemaining;

  /// No description provided for @finAge.
  ///
  /// In fr, this message translates to:
  /// **'Durée'**
  String get finAge;

  /// No description provided for @finCustomer.
  ///
  /// In fr, this message translates to:
  /// **'Client'**
  String get finCustomer;

  /// No description provided for @finQuantity.
  ///
  /// In fr, this message translates to:
  /// **'Quantité'**
  String get finQuantity;

  /// No description provided for @finNumberOfTrays.
  ///
  /// In fr, this message translates to:
  /// **'Nombre d’alvéoles'**
  String get finNumberOfTrays;

  /// No description provided for @finNumberOfHens.
  ///
  /// In fr, this message translates to:
  /// **'Nombre de poules'**
  String get finNumberOfHens;

  /// No description provided for @finNumberOfBags.
  ///
  /// In fr, this message translates to:
  /// **'Nombre de sacs'**
  String get finNumberOfBags;

  /// No description provided for @finNumberOfUnits.
  ///
  /// In fr, this message translates to:
  /// **'Nombre d’unités'**
  String get finNumberOfUnits;

  /// No description provided for @finEnterQuantitySold.
  ///
  /// In fr, this message translates to:
  /// **'Indiquez la quantité vendue.'**
  String get finEnterQuantitySold;

  /// No description provided for @finSaleCorrectFailedAction.
  ///
  /// In fr, this message translates to:
  /// **'La vente n’a pas pu être corrigée.'**
  String get finSaleCorrectFailedAction;

  /// No description provided for @finSaleSaveFailedAction.
  ///
  /// In fr, this message translates to:
  /// **'La vente n’a pas pu être enregistrée.'**
  String get finSaleSaveFailedAction;

  /// No description provided for @finCorrectSale.
  ///
  /// In fr, this message translates to:
  /// **'Corriger la vente'**
  String get finCorrectSale;

  /// No description provided for @finNewSale.
  ///
  /// In fr, this message translates to:
  /// **'Nouvelle vente'**
  String get finNewSale;

  /// No description provided for @finProduct.
  ///
  /// In fr, this message translates to:
  /// **'Produit'**
  String get finProduct;

  /// No description provided for @finUnitPrice.
  ///
  /// In fr, this message translates to:
  /// **'Prix unitaire ({currency})'**
  String finUnitPrice(String currency);

  /// No description provided for @finTotalAmount.
  ///
  /// In fr, this message translates to:
  /// **'Montant total ({currency})'**
  String finTotalAmount(String currency);

  /// No description provided for @finStoredAs.
  ///
  /// In fr, this message translates to:
  /// **'Sera enregistré {amount} {currency} : le prix unitaire déduit est arrondi au centième.'**
  String finStoredAs(String amount, String currency);

  /// No description provided for @finCustomerNameHelper.
  ///
  /// In fr, this message translates to:
  /// **'Facultatif. Une vente au comptant peut rester anonyme.'**
  String get finCustomerNameHelper;

  /// No description provided for @finCustomerPhoneHelper.
  ///
  /// In fr, this message translates to:
  /// **'Utile pour relancer une créance.'**
  String get finCustomerPhoneHelper;

  /// No description provided for @finPaymentSection.
  ///
  /// In fr, this message translates to:
  /// **'Règlement'**
  String get finPaymentSection;

  /// No description provided for @finAlreadyPaid.
  ///
  /// In fr, this message translates to:
  /// **'Montant déjà réglé ({currency})'**
  String finAlreadyPaid(String currency);

  /// No description provided for @finAlreadyPaidHelper.
  ///
  /// In fr, this message translates to:
  /// **'Laissez à zéro pour une vente entièrement à crédit.'**
  String get finAlreadyPaidHelper;

  /// No description provided for @finFullyPaid.
  ///
  /// In fr, this message translates to:
  /// **'Vente entièrement réglée.'**
  String get finFullyPaid;

  /// No description provided for @finStillDue.
  ///
  /// In fr, this message translates to:
  /// **'Reste dû : {amount} {currency}'**
  String finStillDue(String amount, String currency);

  /// No description provided for @finSaleDate.
  ///
  /// In fr, this message translates to:
  /// **'Date de la vente'**
  String get finSaleDate;

  /// No description provided for @finSaveSale.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrer la vente'**
  String get finSaveSale;

  /// No description provided for @finSaleLoading.
  ///
  /// In fr, this message translates to:
  /// **'Chargement des ventes'**
  String get finSaleLoading;

  /// No description provided for @finSaleUnavailableTitle.
  ///
  /// In fr, this message translates to:
  /// **'Ventes indisponibles'**
  String get finSaleUnavailableTitle;

  /// No description provided for @finSaleUnavailableDescription.
  ///
  /// In fr, this message translates to:
  /// **'Les ventes n’ont pas pu être lues. Vérifiez votre connexion, puis réessayez.'**
  String get finSaleUnavailableDescription;

  /// No description provided for @finSaleNoneTitle.
  ///
  /// In fr, this message translates to:
  /// **'Aucune vente'**
  String get finSaleNoneTitle;

  /// No description provided for @finSaleNoneDescription.
  ///
  /// In fr, this message translates to:
  /// **'Œufs, poules de réforme, fiente. Le client se saisit au moment de la vente.'**
  String get finSaleNoneDescription;

  /// No description provided for @finRecordSale.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrer une vente'**
  String get finRecordSale;

  /// No description provided for @finSaleShort.
  ///
  /// In fr, this message translates to:
  /// **'Vente'**
  String get finSaleShort;

  /// No description provided for @finSoldTo.
  ///
  /// In fr, this message translates to:
  /// **', vendu à {customer}'**
  String finSoldTo(String customer);

  /// No description provided for @finCancelSale.
  ///
  /// In fr, this message translates to:
  /// **'Annuler la vente'**
  String get finCancelSale;

  /// No description provided for @finCancelSaleQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Annuler cette vente ?'**
  String get finCancelSaleQuestion;

  /// No description provided for @finCancelSaleExplanation.
  ///
  /// In fr, this message translates to:
  /// **'Elle sortira du chiffre d’affaires et des créances, et ses encaissements seront annulés avec elle. Elle restera visible dans la liste : une vente ne s’efface pas, et son numéro de facture reste émis.'**
  String get finCancelSaleExplanation;

  /// No description provided for @finSaleUpdateFailedAction.
  ///
  /// In fr, this message translates to:
  /// **'La vente n’a pas pu être modifiée.'**
  String get finSaleUpdateFailedAction;

  /// No description provided for @finBadgeDraft.
  ///
  /// In fr, this message translates to:
  /// **'Brouillon'**
  String get finBadgeDraft;

  /// No description provided for @finBadgePaid.
  ///
  /// In fr, this message translates to:
  /// **'Payée'**
  String get finBadgePaid;

  /// No description provided for @finBadgePartial.
  ///
  /// In fr, this message translates to:
  /// **'Partielle'**
  String get finBadgePartial;

  /// No description provided for @finBadgeCredit.
  ///
  /// In fr, this message translates to:
  /// **'À crédit'**
  String get finBadgeCredit;

  /// No description provided for @finQuantityOf.
  ///
  /// In fr, this message translates to:
  /// **'{quantity} de {product}'**
  String finQuantityOf(String quantity, String product);

  /// No description provided for @finQuantityOfVowel.
  ///
  /// In fr, this message translates to:
  /// **'{quantity} d’{product}'**
  String finQuantityOfVowel(String quantity, String product);

  /// No description provided for @usrRoleSupervisor.
  ///
  /// In fr, this message translates to:
  /// **'Responsable'**
  String get usrRoleSupervisor;

  /// No description provided for @usrRoleFarmManager.
  ///
  /// In fr, this message translates to:
  /// **'Gestionnaire'**
  String get usrRoleFarmManager;

  /// No description provided for @usrRoleUnknown.
  ///
  /// In fr, this message translates to:
  /// **'Rôle inconnu'**
  String get usrRoleUnknown;

  /// No description provided for @usrStatusActive.
  ///
  /// In fr, this message translates to:
  /// **'Actif'**
  String get usrStatusActive;

  /// No description provided for @usrStatusInvited.
  ///
  /// In fr, this message translates to:
  /// **'Invité'**
  String get usrStatusInvited;

  /// No description provided for @usrStatusSuspended.
  ///
  /// In fr, this message translates to:
  /// **'Suspendu'**
  String get usrStatusSuspended;

  /// No description provided for @usrStatusDisabled.
  ///
  /// In fr, this message translates to:
  /// **'Désactivé'**
  String get usrStatusDisabled;

  /// No description provided for @usrStatusUnknown.
  ///
  /// In fr, this message translates to:
  /// **'Statut inconnu'**
  String get usrStatusUnknown;

  /// No description provided for @invStatusPending.
  ///
  /// In fr, this message translates to:
  /// **'En attente'**
  String get invStatusPending;

  /// No description provided for @invStatusAccepted.
  ///
  /// In fr, this message translates to:
  /// **'Acceptée'**
  String get invStatusAccepted;

  /// No description provided for @invStatusRevoked.
  ///
  /// In fr, this message translates to:
  /// **'Révoquée'**
  String get invStatusRevoked;

  /// No description provided for @invStatusExpired.
  ///
  /// In fr, this message translates to:
  /// **'Expirée'**
  String get invStatusExpired;

  /// No description provided for @usrNoName.
  ///
  /// In fr, this message translates to:
  /// **'Membre sans nom'**
  String get usrNoName;

  /// No description provided for @usrRepoSessionExpired.
  ///
  /// In fr, this message translates to:
  /// **'Votre session a expiré. Reconnectez-vous pour inviter.'**
  String get usrRepoSessionExpired;

  /// No description provided for @usrRepoInviteFailed.
  ///
  /// In fr, this message translates to:
  /// **'L’invitation n’a pas pu être créée. Réessayez.'**
  String get usrRepoInviteFailed;

  /// No description provided for @usrRepoUnreadable.
  ///
  /// In fr, this message translates to:
  /// **'L’invitation a peut-être été créée, mais la réponse du serveur est illisible. Vérifiez la liste avant de recommencer.'**
  String get usrRepoUnreadable;

  /// No description provided for @usrRepoDutiesNotRecorded.
  ///
  /// In fr, this message translates to:
  /// **'L’invitation a été annulée : le serveur n’a pas enregistré les gestes choisis. La fonction d’invitation doit être mise à jour avant de recommencer.'**
  String get usrRepoDutiesNotRecorded;

  /// No description provided for @dutiesTitle.
  ///
  /// In fr, this message translates to:
  /// **'Gestes de saisie'**
  String get dutiesTitle;

  /// No description provided for @dutiesHint.
  ///
  /// In fr, this message translates to:
  /// **'Chaque bloc ouvre ses gestes de saisie. Tout membre lit les données de ses fermes.'**
  String get dutiesHint;

  /// No description provided for @dutiesNone.
  ///
  /// In fr, this message translates to:
  /// **'Aucun geste de saisie : ce membre lit sans rien enregistrer.'**
  String get dutiesNone;

  /// No description provided for @dutyCollection.
  ///
  /// In fr, this message translates to:
  /// **'Collecte et cheptel'**
  String get dutyCollection;

  /// No description provided for @dutyInventory.
  ///
  /// In fr, this message translates to:
  /// **'Aliment et stocks'**
  String get dutyInventory;

  /// No description provided for @dutySales.
  ///
  /// In fr, this message translates to:
  /// **'Ventes et encaissements'**
  String get dutySales;

  /// No description provided for @dutyExpenses.
  ///
  /// In fr, this message translates to:
  /// **'Dépenses'**
  String get dutyExpenses;

  /// No description provided for @accPasswordNotSaved.
  ///
  /// In fr, this message translates to:
  /// **'Votre mot de passe n’a pas pu être enregistré. Réessayez : c’est lui qui vous permettra de revenir.'**
  String get accPasswordNotSaved;

  /// No description provided for @accNameNotSaved.
  ///
  /// In fr, this message translates to:
  /// **'Votre nom n’a pas pu être enregistré. Réessayez : c’est lui qui signera vos saisies auprès de votre équipe.'**
  String get accNameNotSaved;

  /// No description provided for @accWrongAccount.
  ///
  /// In fr, this message translates to:
  /// **'Cette invitation ne concerne pas ce compte, ou elle n’existe plus. Vérifiez que vous êtes connecté avec l’adresse invitée.'**
  String get accWrongAccount;

  /// No description provided for @accExpired.
  ///
  /// In fr, this message translates to:
  /// **'Cette invitation a expiré. Demandez-en une nouvelle au responsable de votre organisation.'**
  String get accExpired;

  /// No description provided for @accAlreadyUsed.
  ///
  /// In fr, this message translates to:
  /// **'Cette invitation a déjà été utilisée. Vous êtes sans doute déjà membre : connectez-vous simplement.'**
  String get accAlreadyUsed;

  /// No description provided for @accOtherOrganisation.
  ///
  /// In fr, this message translates to:
  /// **'Ce compte appartient déjà à une autre organisation. Faites-vous retirer de celle-ci, ou utilisez une autre adresse.'**
  String get accOtherOrganisation;

  /// No description provided for @accTitle.
  ///
  /// In fr, this message translates to:
  /// **'Votre invitation'**
  String get accTitle;

  /// No description provided for @accAddress.
  ///
  /// In fr, this message translates to:
  /// **'Adresse'**
  String get accAddress;

  /// No description provided for @accChecking.
  ///
  /// In fr, this message translates to:
  /// **'Vérification de votre invitation'**
  String get accChecking;

  /// No description provided for @accSignInRequiredTitle.
  ///
  /// In fr, this message translates to:
  /// **'Connexion requise'**
  String get accSignInRequiredTitle;

  /// No description provided for @accSignInRequired.
  ///
  /// In fr, this message translates to:
  /// **'Ce lien n’a pas ouvert de session. Connectez-vous avec l’adresse invitée : votre invitation vous attend.'**
  String get accSignInRequired;

  /// No description provided for @accCreateAccount.
  ///
  /// In fr, this message translates to:
  /// **'Créer votre compte'**
  String get accCreateAccount;

  /// No description provided for @accPassword.
  ///
  /// In fr, this message translates to:
  /// **'Mot de passe'**
  String get accPassword;

  /// No description provided for @accPasswordHelper.
  ///
  /// In fr, this message translates to:
  /// **'{count} caractères au minimum. C’est lui qui vous permettra de revenir.'**
  String accPasswordHelper(int count);

  /// No description provided for @accConfirmPassword.
  ///
  /// In fr, this message translates to:
  /// **'Confirmer le mot de passe'**
  String get accConfirmPassword;

  /// No description provided for @accCreateMyAccount.
  ///
  /// In fr, this message translates to:
  /// **'Créer mon compte'**
  String get accCreateMyAccount;

  /// No description provided for @accJoin.
  ///
  /// In fr, this message translates to:
  /// **'Rejoindre'**
  String get accJoin;

  /// No description provided for @accWelcome.
  ///
  /// In fr, this message translates to:
  /// **'Bienvenue'**
  String get accWelcome;

  /// No description provided for @accJoinedYours.
  ///
  /// In fr, this message translates to:
  /// **'Vous avez rejoint votre organisation.'**
  String get accJoinedYours;

  /// No description provided for @accJoinedNamed.
  ///
  /// In fr, this message translates to:
  /// **'Vous avez rejoint {organisation}.'**
  String accJoinedNamed(String organisation);

  /// No description provided for @accOpenSpace.
  ///
  /// In fr, this message translates to:
  /// **'Ouvrir mon espace'**
  String get accOpenSpace;

  /// No description provided for @accNotAccepted.
  ///
  /// In fr, this message translates to:
  /// **'Invitation non acceptée'**
  String get accNotAccepted;

  /// No description provided for @invRoleFarmManagerDescription.
  ///
  /// In fr, this message translates to:
  /// **'Compte les œufs, tient les stocks, les ventes et les dépenses d’une ferme.'**
  String get invRoleFarmManagerDescription;

  /// No description provided for @invRoleSupervisorDescription.
  ///
  /// In fr, this message translates to:
  /// **'Lit les indicateurs de toutes les fermes, gère le cheptel et invite les membres.'**
  String get invRoleSupervisorDescription;

  /// No description provided for @invChooseFarm.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez la ferme de rattachement.'**
  String get invChooseFarm;

  /// No description provided for @invFailedAction.
  ///
  /// In fr, this message translates to:
  /// **'L’invitation n’a pas pu être créée.'**
  String get invFailedAction;

  /// No description provided for @invErrSession.
  ///
  /// In fr, this message translates to:
  /// **'Votre session a expiré. Reconnectez-vous, puis réessayez.'**
  String get invErrSession;

  /// No description provided for @invErrForbidden.
  ///
  /// In fr, this message translates to:
  /// **'Vous n’avez pas le droit d’inviter dans cette organisation.'**
  String get invErrForbidden;

  /// No description provided for @invErrAlreadyMember.
  ///
  /// In fr, this message translates to:
  /// **'Cette adresse appartient déjà à un membre. Utilisez-en une autre, ou réactivez le compte existant depuis la liste.'**
  String get invErrAlreadyMember;

  /// No description provided for @invErrInvalidEmail.
  ///
  /// In fr, this message translates to:
  /// **'Cette adresse n’est pas valide. Vérifiez la saisie.'**
  String get invErrInvalidEmail;

  /// No description provided for @invErrQuota.
  ///
  /// In fr, this message translates to:
  /// **'Le quota de courriels est atteint pour le moment. Réessayez plus tard, ou transmettez le lien à la main.'**
  String get invErrQuota;

  /// No description provided for @invErrNotSent.
  ///
  /// In fr, this message translates to:
  /// **'Le courriel n’a pas pu partir. Transmettez le lien à la main.'**
  String get invErrNotSent;

  /// No description provided for @invErrProvider.
  ///
  /// In fr, this message translates to:
  /// **'Le service d’envoi a refusé le message. Transmettez le lien à la main, et prévenez Wousson : le SMTP du projet est en cause.'**
  String get invErrProvider;

  /// No description provided for @invErrKey.
  ///
  /// In fr, this message translates to:
  /// **'Le service d’envoi a refusé notre clé. Transmettez le lien à la main, et prévenez Wousson.'**
  String get invErrKey;

  /// No description provided for @invErrLink.
  ///
  /// In fr, this message translates to:
  /// **'L’adresse d’arrivée du lien n’est pas autorisée. Transmettez le lien à la main, et prévenez Wousson.'**
  String get invErrLink;

  /// No description provided for @invErrMisconfigured.
  ///
  /// In fr, this message translates to:
  /// **'Le service d’invitation n’est pas configuré. Prévenez Wousson : ce n’est pas quelque chose que vous pouvez corriger.'**
  String get invErrMisconfigured;

  /// No description provided for @invErrServer.
  ///
  /// In fr, this message translates to:
  /// **'L’invitation n’a pas pu être créée. Réessayez dans un moment.'**
  String get invErrServer;

  /// No description provided for @invTitle.
  ///
  /// In fr, this message translates to:
  /// **'Inviter un membre'**
  String get invTitle;

  /// No description provided for @invEnterAddress.
  ///
  /// In fr, this message translates to:
  /// **'Saisissez une adresse.'**
  String get invEnterAddress;

  /// No description provided for @invRole.
  ///
  /// In fr, this message translates to:
  /// **'Rôle'**
  String get invRole;

  /// No description provided for @invSupervisorCoversAll.
  ///
  /// In fr, this message translates to:
  /// **'Un responsable couvre toutes les fermes de l’organisation.'**
  String get invSupervisorCoversAll;

  /// No description provided for @invSend.
  ///
  /// In fr, this message translates to:
  /// **'Envoyer l’invitation'**
  String get invSend;

  /// No description provided for @invSent.
  ///
  /// In fr, this message translates to:
  /// **'Invitation envoyée'**
  String get invSent;

  /// No description provided for @invCreated.
  ///
  /// In fr, this message translates to:
  /// **'Invitation créée'**
  String get invCreated;

  /// No description provided for @invEmailSent.
  ///
  /// In fr, this message translates to:
  /// **'Un courriel a été envoyé à {email}. Il contient le lien pour rejoindre votre organisation.'**
  String invEmailSent(String email);

  /// No description provided for @invDone.
  ///
  /// In fr, this message translates to:
  /// **'Terminer'**
  String get invDone;

  /// No description provided for @invDelQuota.
  ///
  /// In fr, this message translates to:
  /// **'Le quota de courriels est atteint : rien n’a été envoyé à {email}. L’invitation existe, transmettez le lien ci-dessous.'**
  String invDelQuota(String email);

  /// No description provided for @invDelProvider.
  ///
  /// In fr, this message translates to:
  /// **'Le service d’envoi a refusé le message : rien n’est parti vers {email}. Vérifiez le SMTP du projet et le modèle « Invite user ». L’invitation existe, transmettez le lien ci-dessous.'**
  String invDelProvider(String email);

  /// No description provided for @invDelKey.
  ///
  /// In fr, this message translates to:
  /// **'La clé serveur a été refusée : rien n’a été envoyé à {email}. L’invitation existe, transmettez le lien ci-dessous.'**
  String invDelKey(String email);

  /// No description provided for @invDelLink.
  ///
  /// In fr, this message translates to:
  /// **'L’adresse d’arrivée du lien n’est pas autorisée par le projet : rien n’a été envoyé à {email}. L’invitation existe, transmettez le lien ci-dessous.'**
  String invDelLink(String email);

  /// No description provided for @invDelMisconfigured.
  ///
  /// In fr, this message translates to:
  /// **'L’envoi de courriels n’est pas configuré : rien n’a été envoyé à {email}. L’invitation existe, transmettez le lien ci-dessous.'**
  String invDelMisconfigured(String email);

  /// No description provided for @invDelOther.
  ///
  /// In fr, this message translates to:
  /// **'Le courriel n’a pas pu partir vers {email}. L’invitation existe, transmettez le lien ci-dessous.'**
  String invDelOther(String email);

  /// No description provided for @invLinkOnce.
  ///
  /// In fr, this message translates to:
  /// **'Ce lien ne sera plus affiché. Il expire le {date} et ne fonctionne que pour {email}.'**
  String invLinkOnce(String date, String email);

  /// No description provided for @invCopyLink.
  ///
  /// In fr, this message translates to:
  /// **'Copier le lien'**
  String get invCopyLink;

  /// No description provided for @invLinkCopied.
  ///
  /// In fr, this message translates to:
  /// **'Lien copié'**
  String get invLinkCopied;

  /// No description provided for @invFarmsUnreadable.
  ///
  /// In fr, this message translates to:
  /// **'Les fermes n’ont pas pu être lues. Sans elles, impossible de rattacher ce membre.'**
  String get invFarmsUnreadable;

  /// No description provided for @invNoFarm.
  ///
  /// In fr, this message translates to:
  /// **'Aucune ferme à proposer. Ouvrez-en une avant d’inviter un gestionnaire.'**
  String get invNoFarm;

  /// No description provided for @invAttachFarm.
  ///
  /// In fr, this message translates to:
  /// **'Ferme de rattachement'**
  String get invAttachFarm;

  /// No description provided for @mbrRemoveQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Retirer ce membre ?'**
  String get mbrRemoveQuestion;

  /// No description provided for @mbrRemoveExplanation.
  ///
  /// In fr, this message translates to:
  /// **'{name} sortira de votre organisation et perdra tout accès. Ses saisies passées gardent son nom.\n\nPour lui rendre l’accès, il faudra une nouvelle invitation.'**
  String mbrRemoveExplanation(String name);

  /// No description provided for @mbrRemove.
  ///
  /// In fr, this message translates to:
  /// **'Retirer'**
  String get mbrRemove;

  /// No description provided for @mbrLastSupervisor.
  ///
  /// In fr, this message translates to:
  /// **'Cette organisation doit garder au moins un responsable actif. Nommez-en un autre avant de retirer celui-ci.'**
  String get mbrLastSupervisor;

  /// No description provided for @mbrOwnAccess.
  ///
  /// In fr, this message translates to:
  /// **'Vous ne pouvez pas réduire votre propre accès. Un autre responsable doit le faire.'**
  String get mbrOwnAccess;

  /// No description provided for @mbrChangeFailedAction.
  ///
  /// In fr, this message translates to:
  /// **'La modification a échoué.'**
  String get mbrChangeFailedAction;

  /// No description provided for @mbrOwnAccessShort.
  ///
  /// In fr, this message translates to:
  /// **'Vous ne pouvez pas réduire votre propre accès.'**
  String get mbrOwnAccessShort;

  /// No description provided for @mbrLastSupervisorRole.
  ///
  /// In fr, this message translates to:
  /// **'Dernier responsable actif : son rôle ne peut pas changer tant qu’un autre n’a pas été nommé.'**
  String get mbrLastSupervisorRole;

  /// No description provided for @mbrDeactivate.
  ///
  /// In fr, this message translates to:
  /// **'Désactiver ce membre'**
  String get mbrDeactivate;

  /// No description provided for @mbrReactivate.
  ///
  /// In fr, this message translates to:
  /// **'Réactiver ce membre'**
  String get mbrReactivate;

  /// No description provided for @mbrRemoveFromOrg.
  ///
  /// In fr, this message translates to:
  /// **'Retirer de l’organisation'**
  String get mbrRemoveFromOrg;

  /// No description provided for @mbrThisMember.
  ///
  /// In fr, this message translates to:
  /// **'Ce membre'**
  String get mbrThisMember;

  /// No description provided for @mbrFarms.
  ///
  /// In fr, this message translates to:
  /// **'Fermes'**
  String get mbrFarms;

  /// No description provided for @mbrSupervisorSeesAll.
  ///
  /// In fr, this message translates to:
  /// **'Un responsable voit toutes les fermes de son organisation, rattachement ou non.'**
  String get mbrSupervisorSeesAll;

  /// No description provided for @mbrSeesCheckedOnly.
  ///
  /// In fr, this message translates to:
  /// **'Ce membre ne voit que les fermes cochées ici.'**
  String get mbrSeesCheckedOnly;

  /// No description provided for @teamLoading.
  ///
  /// In fr, this message translates to:
  /// **'Chargement de votre équipe'**
  String get teamLoading;

  /// No description provided for @teamContextUnavailableTitle.
  ///
  /// In fr, this message translates to:
  /// **'Contexte indisponible'**
  String get teamContextUnavailableTitle;

  /// No description provided for @teamContextUnavailable.
  ///
  /// In fr, this message translates to:
  /// **'Impossible de déterminer votre organisation. Vérifiez votre connexion et réessayez.'**
  String get teamContextUnavailable;

  /// No description provided for @teamNoOrgTitle.
  ///
  /// In fr, this message translates to:
  /// **'Aucune organisation'**
  String get teamNoOrgTitle;

  /// No description provided for @teamNoOrgPlatform.
  ///
  /// In fr, this message translates to:
  /// **'Votre compte administre la plateforme Wousson. Il n’est rattaché à aucune organisation cliente, et n’a donc aucune équipe à afficher.'**
  String get teamNoOrgPlatform;

  /// No description provided for @teamNoOrg.
  ///
  /// In fr, this message translates to:
  /// **'Votre compte n’est rattaché à aucune organisation active. Contactez le responsable de votre ferme.'**
  String get teamNoOrg;

  /// No description provided for @teamMembersLoading.
  ///
  /// In fr, this message translates to:
  /// **'Chargement des membres'**
  String get teamMembersLoading;

  /// No description provided for @teamMembersUnavailableTitle.
  ///
  /// In fr, this message translates to:
  /// **'Membres indisponibles'**
  String get teamMembersUnavailableTitle;

  /// No description provided for @teamMembersUnavailable.
  ///
  /// In fr, this message translates to:
  /// **'La liste n’a pas pu être chargée.'**
  String get teamMembersUnavailable;

  /// No description provided for @teamNoMemberTitle.
  ///
  /// In fr, this message translates to:
  /// **'Aucun membre'**
  String get teamNoMemberTitle;

  /// No description provided for @teamInviteColleagues.
  ///
  /// In fr, this message translates to:
  /// **'Invitez vos collègues pour qu’ils rejoignent {organisation}.'**
  String teamInviteColleagues(String organisation);

  /// No description provided for @teamYourOrganisation.
  ///
  /// In fr, this message translates to:
  /// **'votre organisation'**
  String get teamYourOrganisation;

  /// No description provided for @teamNoActiveMember.
  ///
  /// In fr, this message translates to:
  /// **'Votre organisation ne compte aucun membre actif.'**
  String get teamNoActiveMember;

  /// No description provided for @teamInviteMember.
  ///
  /// In fr, this message translates to:
  /// **'Inviter un membre'**
  String get teamInviteMember;

  /// No description provided for @teamInvite.
  ///
  /// In fr, this message translates to:
  /// **'Inviter'**
  String get teamInvite;

  /// No description provided for @teamMemberOne.
  ///
  /// In fr, this message translates to:
  /// **'1 membre'**
  String get teamMemberOne;

  /// No description provided for @teamMembersMany.
  ///
  /// In fr, this message translates to:
  /// **'{count} membres'**
  String teamMembersMany(int count);

  /// No description provided for @teamMemberSince.
  ///
  /// In fr, this message translates to:
  /// **'Membre depuis le {date}'**
  String teamMemberSince(String date);

  /// No description provided for @teamInvitations.
  ///
  /// In fr, this message translates to:
  /// **'Invitations'**
  String get teamInvitations;

  /// No description provided for @teamNothingToPurge.
  ///
  /// In fr, this message translates to:
  /// **'Aucune invitation à effacer.'**
  String get teamNothingToPurge;

  /// No description provided for @teamPurgedOne.
  ///
  /// In fr, this message translates to:
  /// **'1 invitation effacée.'**
  String get teamPurgedOne;

  /// No description provided for @teamPurgedMany.
  ///
  /// In fr, this message translates to:
  /// **'{count} invitations effacées.'**
  String teamPurgedMany(int count);

  /// No description provided for @teamPurgeFailedAction.
  ///
  /// In fr, this message translates to:
  /// **'La purge a échoué.'**
  String get teamPurgeFailedAction;

  /// No description provided for @teamPurgeClosed.
  ///
  /// In fr, this message translates to:
  /// **'Effacer les {count} closes'**
  String teamPurgeClosed(int count);

  /// No description provided for @teamInvitationExpires.
  ///
  /// In fr, this message translates to:
  /// **'{role}, expire le {date}'**
  String teamInvitationExpires(String role, String date);

  /// No description provided for @teamRevoke.
  ///
  /// In fr, this message translates to:
  /// **'Révoquer'**
  String get teamRevoke;

  /// No description provided for @payStatusPending.
  ///
  /// In fr, this message translates to:
  /// **'En attente'**
  String get payStatusPending;

  /// No description provided for @payStatusProcessing.
  ///
  /// In fr, this message translates to:
  /// **'En cours'**
  String get payStatusProcessing;

  /// No description provided for @payStatusSucceeded.
  ///
  /// In fr, this message translates to:
  /// **'Réglé'**
  String get payStatusSucceeded;

  /// No description provided for @payStatusFailed.
  ///
  /// In fr, this message translates to:
  /// **'Échoué'**
  String get payStatusFailed;

  /// No description provided for @payStatusCancelled.
  ///
  /// In fr, this message translates to:
  /// **'Annulé'**
  String get payStatusCancelled;

  /// No description provided for @payStatusRefunded.
  ///
  /// In fr, this message translates to:
  /// **'Remboursé'**
  String get payStatusRefunded;

  /// No description provided for @payStatusExpired.
  ///
  /// In fr, this message translates to:
  /// **'Expiré'**
  String get payStatusExpired;

  /// No description provided for @billPrepareFailed.
  ///
  /// In fr, this message translates to:
  /// **'Le paiement n’a pas pu être préparé.'**
  String get billPrepareFailed;

  /// No description provided for @billPrepareFailedAction.
  ///
  /// In fr, this message translates to:
  /// **'Le règlement n’a pas pu être préparé.'**
  String get billPrepareFailedAction;

  /// No description provided for @billLoading.
  ///
  /// In fr, this message translates to:
  /// **'Chargement de l’abonnement'**
  String get billLoading;

  /// No description provided for @billUnavailableTitle.
  ///
  /// In fr, this message translates to:
  /// **'Abonnement indisponible'**
  String get billUnavailableTitle;

  /// No description provided for @billUnavailableDescription.
  ///
  /// In fr, this message translates to:
  /// **'L’état de votre abonnement n’a pas pu être lu. Vérifiez votre connexion, puis réessayez.'**
  String get billUnavailableDescription;

  /// No description provided for @billChooseMethod.
  ///
  /// In fr, this message translates to:
  /// **'Choisir un moyen de paiement'**
  String get billChooseMethod;

  /// No description provided for @billPayTitle.
  ///
  /// In fr, this message translates to:
  /// **'Régler votre abonnement'**
  String get billPayTitle;

  /// No description provided for @billOnlineClosed.
  ///
  /// In fr, this message translates to:
  /// **'Le paiement en ligne n’est pas encore ouvert. Pour régler ou prolonger votre abonnement, contactez l’équipe Wousson : la période est prolongée dès réception du règlement.'**
  String get billOnlineClosed;

  /// No description provided for @billMethodUnavailable.
  ///
  /// In fr, this message translates to:
  /// **'{method}, indisponible'**
  String billMethodUnavailable(String method);

  /// No description provided for @billMethodPrice.
  ///
  /// In fr, this message translates to:
  /// **'{method}, {price}'**
  String billMethodPrice(String method, String price);

  /// No description provided for @billPerMonthExclTax.
  ///
  /// In fr, this message translates to:
  /// **'{price} HT par mois'**
  String billPerMonthExclTax(String price);

  /// No description provided for @billMobileBrowserHint.
  ///
  /// In fr, this message translates to:
  /// **'Le paiement s’ouvre dans le navigateur de votre téléphone, sur une page sécurisée.'**
  String get billMobileBrowserHint;

  /// No description provided for @billConfirmingTitle.
  ///
  /// In fr, this message translates to:
  /// **'Paiement en cours de confirmation'**
  String get billConfirmingTitle;

  /// No description provided for @billConfirmingBody.
  ///
  /// In fr, this message translates to:
  /// **'Nous attendons la confirmation du service de paiement. Votre abonnement sera mis à jour dès qu’elle sera arrivée, en général en quelques secondes.'**
  String get billConfirmingBody;

  /// No description provided for @billConfirmingLong.
  ///
  /// In fr, this message translates to:
  /// **'La confirmation prend plus de temps que d’habitude. Vous pouvez quitter cet écran : l’abonnement se mettra à jour dès que le paiement sera confirmé.'**
  String get billConfirmingLong;

  /// No description provided for @billCheckAgain.
  ///
  /// In fr, this message translates to:
  /// **'Vérifier à nouveau'**
  String get billCheckAgain;

  /// No description provided for @billConfirmedTitle.
  ///
  /// In fr, this message translates to:
  /// **'Paiement confirmé'**
  String get billConfirmedTitle;

  /// No description provided for @billConfirmedBody.
  ///
  /// In fr, this message translates to:
  /// **'Votre abonnement est à jour. La saisie est ouverte.'**
  String get billConfirmedBody;

  /// No description provided for @billOfflineTitle.
  ///
  /// In fr, this message translates to:
  /// **'Connexion perdue'**
  String get billOfflineTitle;

  /// No description provided for @billOfflineBody.
  ///
  /// In fr, this message translates to:
  /// **'Nous ne pouvons pas vérifier votre paiement : le réseau est coupé. S’il a été effectué, il n’est pas perdu. Vérifiez à nouveau une fois reconnecté.'**
  String get billOfflineBody;

  /// No description provided for @billOverlayUnavailable.
  ///
  /// In fr, this message translates to:
  /// **'La page de paiement n’a pas pu s’ouvrir. Vérifiez votre connexion et désactivez un éventuel bloqueur de publicités, puis réessayez.'**
  String get billOverlayUnavailable;

  /// No description provided for @billDeclined.
  ///
  /// In fr, this message translates to:
  /// **'Le paiement n’a pas abouti. Vous pouvez réessayer.'**
  String get billDeclined;

  /// No description provided for @billDismiss.
  ///
  /// In fr, this message translates to:
  /// **'Fermer'**
  String get billDismiss;

  /// No description provided for @billExemptTitle.
  ///
  /// In fr, this message translates to:
  /// **'Accès offert'**
  String get billExemptTitle;

  /// No description provided for @billExemptBody.
  ///
  /// In fr, this message translates to:
  /// **'Votre organisation bénéficie d’un accès offert par l’équipe Wousson. Aucun paiement n’est demandé et la saisie reste ouverte.'**
  String get billExemptBody;

  /// No description provided for @billManage.
  ///
  /// In fr, this message translates to:
  /// **'Gérer mon abonnement'**
  String get billManage;

  /// No description provided for @billManageHint.
  ///
  /// In fr, this message translates to:
  /// **'Carte bancaire, factures, changement de formule et résiliation se gèrent sur une page de paiement sécurisée.'**
  String get billManageHint;

  /// No description provided for @billPortalFailedAction.
  ///
  /// In fr, this message translates to:
  /// **'La page de gestion n’a pas pu être ouverte.'**
  String get billPortalFailedAction;

  /// No description provided for @billPastDue.
  ///
  /// In fr, this message translates to:
  /// **'Paiement refusé'**
  String get billPastDue;

  /// No description provided for @billGraceUntil.
  ///
  /// In fr, this message translates to:
  /// **'La saisie reste ouverte jusqu’au {date}. Mettez à jour votre carte pour éviter la suspension.'**
  String billGraceUntil(String date);

  /// No description provided for @billInvoice.
  ///
  /// In fr, this message translates to:
  /// **'Facture'**
  String get billInvoice;

  /// No description provided for @billTrialUntil.
  ///
  /// In fr, this message translates to:
  /// **'Essai jusqu’au {date}'**
  String billTrialUntil(String date);

  /// No description provided for @billNoneTitle.
  ///
  /// In fr, this message translates to:
  /// **'Aucun abonnement'**
  String get billNoneTitle;

  /// No description provided for @billNoneDescription.
  ///
  /// In fr, this message translates to:
  /// **'Votre organisation n’a pas encore d’abonnement. La saisie reste ouverte.'**
  String get billNoneDescription;

  /// No description provided for @billSubscription.
  ///
  /// In fr, this message translates to:
  /// **'Abonnement'**
  String get billSubscription;

  /// No description provided for @billEntrySuspended.
  ///
  /// In fr, this message translates to:
  /// **'Saisie suspendue'**
  String get billEntrySuspended;

  /// No description provided for @billActive.
  ///
  /// In fr, this message translates to:
  /// **'Actif'**
  String get billActive;

  /// No description provided for @billPeriodEnded.
  ///
  /// In fr, this message translates to:
  /// **'Période terminée le {date}'**
  String billPeriodEnded(String date);

  /// No description provided for @billValidUntil.
  ///
  /// In fr, this message translates to:
  /// **'Valable jusqu’au {date}'**
  String billValidUntil(String date);

  /// No description provided for @billNoRenewal.
  ///
  /// In fr, this message translates to:
  /// **'Vous avez demandé à ne pas renouveler. La période en cours va à son terme.'**
  String get billNoRenewal;

  /// No description provided for @billDataReadable.
  ///
  /// In fr, this message translates to:
  /// **'Vos données restent consultables. Réglez pour rouvrir la saisie.'**
  String get billDataReadable;

  /// No description provided for @billHistory.
  ///
  /// In fr, this message translates to:
  /// **'Historique'**
  String get billHistory;

  /// No description provided for @billSeeHistory.
  ///
  /// In fr, this message translates to:
  /// **'Historique des paiements'**
  String get billSeeHistory;

  /// No description provided for @billHistoryEmptyTitle.
  ///
  /// In fr, this message translates to:
  /// **'Aucun paiement'**
  String get billHistoryEmptyTitle;

  /// No description provided for @billHistoryEmptyBody.
  ///
  /// In fr, this message translates to:
  /// **'Vos paiements d’abonnement apparaîtront ici.'**
  String get billHistoryEmptyBody;

  /// No description provided for @navSubscriptionHistory.
  ///
  /// In fr, this message translates to:
  /// **'Historique des paiements'**
  String get navSubscriptionHistory;

  /// No description provided for @docInvoice.
  ///
  /// In fr, this message translates to:
  /// **'Facture'**
  String get docInvoice;

  /// No description provided for @docReceipt.
  ///
  /// In fr, this message translates to:
  /// **'Reçu'**
  String get docReceipt;

  /// No description provided for @docEntryVoucher.
  ///
  /// In fr, this message translates to:
  /// **'Bon d’entrée'**
  String get docEntryVoucher;

  /// No description provided for @docExitVoucher.
  ///
  /// In fr, this message translates to:
  /// **'Bon de sortie'**
  String get docExitVoucher;

  /// No description provided for @docInvoiceHeading.
  ///
  /// In fr, this message translates to:
  /// **'FACTURE'**
  String get docInvoiceHeading;

  /// No description provided for @docReceiptHeading.
  ///
  /// In fr, this message translates to:
  /// **'REÇU DE PAIEMENT'**
  String get docReceiptHeading;

  /// No description provided for @docEntryHeading.
  ///
  /// In fr, this message translates to:
  /// **'BON D’ENTRÉE'**
  String get docEntryHeading;

  /// No description provided for @docExitHeading.
  ///
  /// In fr, this message translates to:
  /// **'BON DE SORTIE'**
  String get docExitHeading;

  /// No description provided for @docDraftSale.
  ///
  /// In fr, this message translates to:
  /// **'Cette vente est un brouillon : elle n’a pas encore de numéro de facture. Confirmez-la d’abord.'**
  String get docDraftSale;

  /// No description provided for @docCustomer.
  ///
  /// In fr, this message translates to:
  /// **'Client'**
  String get docCustomer;

  /// No description provided for @docCashCustomer.
  ///
  /// In fr, this message translates to:
  /// **'Client comptant'**
  String get docCashCustomer;

  /// No description provided for @docTotal.
  ///
  /// In fr, this message translates to:
  /// **'Total'**
  String get docTotal;

  /// No description provided for @docAmountPaid.
  ///
  /// In fr, this message translates to:
  /// **'Montant réglé'**
  String get docAmountPaid;

  /// No description provided for @docAmountDue.
  ///
  /// In fr, this message translates to:
  /// **'Reste dû'**
  String get docAmountDue;

  /// No description provided for @docSettled.
  ///
  /// In fr, this message translates to:
  /// **'Soldé, plus rien dû'**
  String get docSettled;

  /// No description provided for @docObservation.
  ///
  /// In fr, this message translates to:
  /// **'Observation'**
  String get docObservation;

  /// No description provided for @docNoReceiptNumber.
  ///
  /// In fr, this message translates to:
  /// **'Cet encaissement n’a pas de numéro de reçu.'**
  String get docNoReceiptNumber;

  /// No description provided for @docReceivedFrom.
  ///
  /// In fr, this message translates to:
  /// **'Reçu de'**
  String get docReceivedFrom;

  /// No description provided for @docPaymentForSaleOf.
  ///
  /// In fr, this message translates to:
  /// **'Règlement sur vente du {date}'**
  String docPaymentForSaleOf(String date);

  /// No description provided for @docPaymentForInvoice.
  ///
  /// In fr, this message translates to:
  /// **'Règlement de la facture {number}'**
  String docPaymentForInvoice(String number);

  /// No description provided for @docAmountReceived.
  ///
  /// In fr, this message translates to:
  /// **'Montant reçu'**
  String get docAmountReceived;

  /// No description provided for @docPaymentMethod.
  ///
  /// In fr, this message translates to:
  /// **'Mode de règlement'**
  String get docPaymentMethod;

  /// No description provided for @docReference.
  ///
  /// In fr, this message translates to:
  /// **'Référence'**
  String get docReference;

  /// No description provided for @docVoucherBeforeNumbering.
  ///
  /// In fr, this message translates to:
  /// **'Ce mouvement est antérieur à la numérotation des bons : il n’en a pas.'**
  String get docVoucherBeforeNumbering;

  /// No description provided for @docMovementValue.
  ///
  /// In fr, this message translates to:
  /// **'Valeur du mouvement'**
  String get docMovementValue;

  /// No description provided for @docNature.
  ///
  /// In fr, this message translates to:
  /// **'Nature'**
  String get docNature;

  /// No description provided for @docCorrection.
  ///
  /// In fr, this message translates to:
  /// **'Correction'**
  String get docCorrection;

  /// No description provided for @docCancelledEarlier.
  ///
  /// In fr, this message translates to:
  /// **'Annule un mouvement antérieur'**
  String get docCancelledEarlier;

  /// No description provided for @docEnteredBy.
  ///
  /// In fr, this message translates to:
  /// **'Saisi par'**
  String get docEnteredBy;

  /// No description provided for @docReason.
  ///
  /// In fr, this message translates to:
  /// **'Motif'**
  String get docReason;

  /// No description provided for @docDateOn.
  ///
  /// In fr, this message translates to:
  /// **'Le {date}'**
  String docDateOn(String date);

  /// No description provided for @docTaxId.
  ///
  /// In fr, this message translates to:
  /// **'NIF : {value}'**
  String docTaxId(String value);

  /// No description provided for @docTradeRegister.
  ///
  /// In fr, this message translates to:
  /// **'RCCM : {value}'**
  String docTradeRegister(String value);

  /// No description provided for @docTaxRegime.
  ///
  /// In fr, this message translates to:
  /// **'Régime fiscal : {value}'**
  String docTaxRegime(String value);

  /// No description provided for @docFarm.
  ///
  /// In fr, this message translates to:
  /// **'Ferme'**
  String get docFarm;

  /// No description provided for @docRecipient.
  ///
  /// In fr, this message translates to:
  /// **'Destinataire'**
  String get docRecipient;

  /// No description provided for @docDesignation.
  ///
  /// In fr, this message translates to:
  /// **'Désignation'**
  String get docDesignation;

  /// No description provided for @docQuantity.
  ///
  /// In fr, this message translates to:
  /// **'Quantité'**
  String get docQuantity;

  /// No description provided for @docUnitPrice.
  ///
  /// In fr, this message translates to:
  /// **'Prix unitaire'**
  String get docUnitPrice;

  /// No description provided for @docAmount.
  ///
  /// In fr, this message translates to:
  /// **'Montant'**
  String get docAmount;

  /// No description provided for @docSignCustomer.
  ///
  /// In fr, this message translates to:
  /// **'Le client'**
  String get docSignCustomer;

  /// No description provided for @docSignDeliverer.
  ///
  /// In fr, this message translates to:
  /// **'Le livreur'**
  String get docSignDeliverer;

  /// No description provided for @docSignReceiver.
  ///
  /// In fr, this message translates to:
  /// **'Le receveur'**
  String get docSignReceiver;

  /// No description provided for @docSignFarm.
  ///
  /// In fr, this message translates to:
  /// **'Pour l’exploitation'**
  String get docSignFarm;

  /// No description provided for @docPageOf.
  ///
  /// In fr, this message translates to:
  /// **'Page {page} sur {pages}'**
  String docPageOf(int page, int pages);

  /// No description provided for @docMissingLegalName.
  ///
  /// In fr, this message translates to:
  /// **'la raison sociale'**
  String get docMissingLegalName;

  /// No description provided for @docMissingTaxId.
  ///
  /// In fr, this message translates to:
  /// **'le NIF'**
  String get docMissingTaxId;

  /// No description provided for @docMissingTradeRegister.
  ///
  /// In fr, this message translates to:
  /// **'le RCCM'**
  String get docMissingTradeRegister;

  /// No description provided for @docMissingAddress.
  ///
  /// In fr, this message translates to:
  /// **'l’adresse'**
  String get docMissingAddress;

  /// No description provided for @docPreparing.
  ///
  /// In fr, this message translates to:
  /// **'Préparation…'**
  String get docPreparing;

  /// No description provided for @docNoIssuer.
  ///
  /// In fr, this message translates to:
  /// **'Aucune organisation rattachée à ce compte : il n’y a pas d’émetteur à inscrire sur la pièce.'**
  String get docNoIssuer;

  /// No description provided for @docIncompleteMentions.
  ///
  /// In fr, this message translates to:
  /// **'Mentions légales incomplètes'**
  String get docIncompleteMentions;

  /// No description provided for @docMissingMentions.
  ///
  /// In fr, this message translates to:
  /// **'Pièce émise sans {items} : « Xxxxx » figure à la place. Complétez la fiche dans Paramètres, rubrique Entreprise : sans ces mentions, le document n’est pas opposable.'**
  String docMissingMentions(String items);

  /// No description provided for @docIssueFailedAction.
  ///
  /// In fr, this message translates to:
  /// **'La pièce n’a pas pu être émise.'**
  String get docIssueFailedAction;

  /// No description provided for @docAnd.
  ///
  /// In fr, this message translates to:
  /// **'{first} et {last}'**
  String docAnd(String first, String last);

  /// No description provided for @platRepoOpenFailed.
  ///
  /// In fr, this message translates to:
  /// **'Le client n’a pas pu être ouvert. Réessayez.'**
  String get platRepoOpenFailed;

  /// No description provided for @platRepoUnreadable.
  ///
  /// In fr, this message translates to:
  /// **'Le client a peut-être été ouvert, mais la réponse du serveur est illisible. Vérifiez la liste des clients avant de recommencer.'**
  String get platRepoUnreadable;

  /// No description provided for @platNoNameAccount.
  ///
  /// In fr, this message translates to:
  /// **'Compte sans nom'**
  String get platNoNameAccount;

  /// No description provided for @platFarmOne.
  ///
  /// In fr, this message translates to:
  /// **'1 ferme'**
  String get platFarmOne;

  /// No description provided for @platFarmsMany.
  ///
  /// In fr, this message translates to:
  /// **'{count} fermes'**
  String platFarmsMany(int count);

  /// No description provided for @platFarmsAndMembers.
  ///
  /// In fr, this message translates to:
  /// **'{farms}, {members}'**
  String platFarmsAndMembers(String farms, String members);

  /// No description provided for @platFarmCreateFailedAction.
  ///
  /// In fr, this message translates to:
  /// **'La ferme n’a pas pu être créée.'**
  String get platFarmCreateFailedAction;

  /// No description provided for @platNewFarm.
  ///
  /// In fr, this message translates to:
  /// **'Nouvelle ferme'**
  String get platNewFarm;

  /// No description provided for @platFarmName.
  ///
  /// In fr, this message translates to:
  /// **'Nom de la ferme'**
  String get platFarmName;

  /// No description provided for @platFarmNameRequired.
  ///
  /// In fr, this message translates to:
  /// **'Le nom de la ferme est obligatoire.'**
  String get platFarmNameRequired;

  /// No description provided for @platCreateFarm.
  ///
  /// In fr, this message translates to:
  /// **'Créer la ferme'**
  String get platCreateFarm;

  /// No description provided for @platLegalSaveFailedAction.
  ///
  /// In fr, this message translates to:
  /// **'L’identité légale n’a pas pu être enregistrée.'**
  String get platLegalSaveFailedAction;

  /// No description provided for @platLegalIdentity.
  ///
  /// In fr, this message translates to:
  /// **'Identité légale'**
  String get platLegalIdentity;

  /// No description provided for @platLegalIntro.
  ///
  /// In fr, this message translates to:
  /// **'Ces mentions s’impriment en tête des factures, des reçus et des bons de {organisation}. Tant que la raison sociale, le NIF, le RCCM et l’adresse manquent, le client ne peut émettre aucune pièce.'**
  String platLegalIntro(String organisation);

  /// No description provided for @platLegalName.
  ///
  /// In fr, this message translates to:
  /// **'Raison sociale'**
  String get platLegalName;

  /// No description provided for @platLegalNameHelper.
  ///
  /// In fr, this message translates to:
  /// **'Telle qu’elle figure au RCCM.'**
  String get platLegalNameHelper;

  /// No description provided for @platLegalForm.
  ///
  /// In fr, this message translates to:
  /// **'Forme juridique'**
  String get platLegalForm;

  /// No description provided for @platLegalFormHelper.
  ///
  /// In fr, this message translates to:
  /// **'Entreprise individuelle, SARLU, SARL, GIE.'**
  String get platLegalFormHelper;

  /// No description provided for @platTaxIdHelper.
  ///
  /// In fr, this message translates to:
  /// **'Numéro d’identification fiscale.'**
  String get platTaxIdHelper;

  /// No description provided for @platTaxRegime.
  ///
  /// In fr, this message translates to:
  /// **'Régime fiscal'**
  String get platTaxRegime;

  /// No description provided for @platTaxRegimeHelper.
  ///
  /// In fr, this message translates to:
  /// **'Tel que le centre des impôts l’a notifié.'**
  String get platTaxRegimeHelper;

  /// No description provided for @platAddress.
  ///
  /// In fr, this message translates to:
  /// **'Adresse'**
  String get platAddress;

  /// No description provided for @platEmail.
  ///
  /// In fr, this message translates to:
  /// **'Courriel'**
  String get platEmail;

  /// No description provided for @platClientLoading.
  ///
  /// In fr, this message translates to:
  /// **'Chargement du client'**
  String get platClientLoading;

  /// No description provided for @platClientUnavailableTitle.
  ///
  /// In fr, this message translates to:
  /// **'Client indisponible'**
  String get platClientUnavailableTitle;

  /// No description provided for @platClientUnavailable.
  ///
  /// In fr, this message translates to:
  /// **'La fiche n’a pas pu être lue. Vérifiez votre connexion, puis réessayez.'**
  String get platClientUnavailable;

  /// No description provided for @platClientNotFoundTitle.
  ///
  /// In fr, this message translates to:
  /// **'Client introuvable'**
  String get platClientNotFoundTitle;

  /// No description provided for @platClientNotFound.
  ///
  /// In fr, this message translates to:
  /// **'Cette organisation n’existe plus, ou vous n’y avez pas accès.'**
  String get platClientNotFound;

  /// No description provided for @platNoFarmInOrg.
  ///
  /// In fr, this message translates to:
  /// **'Aucune ferme. Une organisation sans ferme ne peut rien enregistrer.'**
  String get platNoFarmInOrg;

  /// No description provided for @platDeleteOrganisation.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer cette organisation'**
  String get platDeleteOrganisation;

  /// No description provided for @platFarm.
  ///
  /// In fr, this message translates to:
  /// **'Ferme'**
  String get platFarm;

  /// No description provided for @platNameEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Le nom ne peut pas être vide.'**
  String get platNameEmpty;

  /// No description provided for @platNameSaveFailedAction.
  ///
  /// In fr, this message translates to:
  /// **'Le nom n’a pas pu être enregistré.'**
  String get platNameSaveFailedAction;

  /// No description provided for @platOrganisationName.
  ///
  /// In fr, this message translates to:
  /// **'Nom de l’organisation'**
  String get platOrganisationName;

  /// No description provided for @platOrganisationNameHelper.
  ///
  /// In fr, this message translates to:
  /// **'Il figure sur les documents et dans la facturation. Le changer ne renomme aucune ferme.'**
  String get platOrganisationNameHelper;

  /// No description provided for @platEdit.
  ///
  /// In fr, this message translates to:
  /// **'Modifier'**
  String get platEdit;

  /// No description provided for @platComplete.
  ///
  /// In fr, this message translates to:
  /// **'Compléter'**
  String get platComplete;

  /// No description provided for @platCanIssue.
  ///
  /// In fr, this message translates to:
  /// **'Ce client peut émettre des pièces opposables.'**
  String get platCanIssue;

  /// No description provided for @platCannotIssue.
  ///
  /// In fr, this message translates to:
  /// **'Aucune pièce ne peut être émise : il manque {items}.'**
  String platCannotIssue(String items);

  /// No description provided for @platSupervisor.
  ///
  /// In fr, this message translates to:
  /// **'Responsable'**
  String get platSupervisor;

  /// No description provided for @platSupervisorSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Il pilote l’organisation et invite son équipe'**
  String get platSupervisorSubtitle;

  /// No description provided for @platNoActiveSupervisor.
  ///
  /// In fr, this message translates to:
  /// **'Aucun responsable actif. Personne ne peut inviter ni piloter cette organisation.'**
  String get platNoActiveSupervisor;

  /// No description provided for @platReinviteSupervisor.
  ///
  /// In fr, this message translates to:
  /// **'Réinviter le responsable'**
  String get platReinviteSupervisor;

  /// No description provided for @platActive.
  ///
  /// In fr, this message translates to:
  /// **'Actif'**
  String get platActive;

  /// No description provided for @platDisabled.
  ///
  /// In fr, this message translates to:
  /// **'Désactivé'**
  String get platDisabled;

  /// No description provided for @platCopyAddress.
  ///
  /// In fr, this message translates to:
  /// **'Copier l’adresse'**
  String get platCopyAddress;

  /// No description provided for @platAddressCopied.
  ///
  /// In fr, this message translates to:
  /// **'Adresse copiée'**
  String get platAddressCopied;

  /// No description provided for @platDeactivate.
  ///
  /// In fr, this message translates to:
  /// **'Désactiver'**
  String get platDeactivate;

  /// No description provided for @platReactivate.
  ///
  /// In fr, this message translates to:
  /// **'Réactiver'**
  String get platReactivate;

  /// No description provided for @platFarmActive.
  ///
  /// In fr, this message translates to:
  /// **'Active'**
  String get platFarmActive;

  /// No description provided for @platFarmClosed.
  ///
  /// In fr, this message translates to:
  /// **'Fermée'**
  String get platFarmClosed;

  /// No description provided for @platRename.
  ///
  /// In fr, this message translates to:
  /// **'Renommer'**
  String get platRename;

  /// No description provided for @platClose.
  ///
  /// In fr, this message translates to:
  /// **'Fermer'**
  String get platClose;

  /// No description provided for @platReopen.
  ///
  /// In fr, this message translates to:
  /// **'Rouvrir'**
  String get platReopen;

  /// No description provided for @platDelete.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer'**
  String get platDelete;

  /// No description provided for @platOrganisation.
  ///
  /// In fr, this message translates to:
  /// **'Organisation'**
  String get platOrganisation;

  /// No description provided for @platClientsLoading.
  ///
  /// In fr, this message translates to:
  /// **'Chargement des clients'**
  String get platClientsLoading;

  /// No description provided for @platOrgsUnavailableTitle.
  ///
  /// In fr, this message translates to:
  /// **'Organisations indisponibles'**
  String get platOrgsUnavailableTitle;

  /// No description provided for @platOrgsUnavailable.
  ///
  /// In fr, this message translates to:
  /// **'La liste des clients n’a pas pu être chargée.'**
  String get platOrgsUnavailable;

  /// No description provided for @platNoClientTitle.
  ///
  /// In fr, this message translates to:
  /// **'Aucun client'**
  String get platNoClientTitle;

  /// No description provided for @platNoClient.
  ///
  /// In fr, this message translates to:
  /// **'Ouvrez une première organisation cliente : sa ferme et son responsable seront créés avec elle.'**
  String get platNoClient;

  /// No description provided for @platClientOrgOne.
  ///
  /// In fr, this message translates to:
  /// **'1 organisation cliente'**
  String get platClientOrgOne;

  /// No description provided for @platClientOrgsMany.
  ///
  /// In fr, this message translates to:
  /// **'{count} organisations clientes'**
  String platClientOrgsMany(int count);

  /// No description provided for @platSeeFarmsAndSupervisor.
  ///
  /// In fr, this message translates to:
  /// **'Voir les fermes et le responsable'**
  String get platSeeFarmsAndSupervisor;

  /// No description provided for @platNoActiveSupervisorShort.
  ///
  /// In fr, this message translates to:
  /// **'Aucun responsable actif. Personne ne peut inviter dans cette organisation.'**
  String get platNoActiveSupervisorShort;

  /// No description provided for @platDeleteFailedAction.
  ///
  /// In fr, this message translates to:
  /// **'La suppression a échoué.'**
  String get platDeleteFailedAction;

  /// No description provided for @platDeleteForever.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer définitivement'**
  String get platDeleteForever;

  /// No description provided for @platDeleteFarmWarning.
  ///
  /// In fr, this message translates to:
  /// **'Toutes les collectes, ventes, dépenses, mouvements de stock et mouvements de cheptel de cette ferme seront effacés. Rien ne peut être rétabli.'**
  String get platDeleteFarmWarning;

  /// No description provided for @platDeleteOrgWarning.
  ///
  /// In fr, this message translates to:
  /// **'Cette organisation, ses fermes et tous leurs enregistrements seront effacés. Les comptes des membres survivent, leur appartenance non. Rien ne peut être rétabli.'**
  String get platDeleteOrgWarning;

  /// No description provided for @platRetypeFarmName.
  ///
  /// In fr, this message translates to:
  /// **'Recopiez le nom de la ferme pour confirmer.'**
  String get platRetypeFarmName;

  /// No description provided for @platRetypeOrgName.
  ///
  /// In fr, this message translates to:
  /// **'Recopiez le nom de l’organisation pour confirmer.'**
  String get platRetypeOrgName;

  /// No description provided for @platExactName.
  ///
  /// In fr, this message translates to:
  /// **'Nom exact'**
  String get platExactName;

  /// No description provided for @platFarmsLoading.
  ///
  /// In fr, this message translates to:
  /// **'Chargement des fermes'**
  String get platFarmsLoading;

  /// No description provided for @platFarmsUnavailableTitle.
  ///
  /// In fr, this message translates to:
  /// **'Fermes indisponibles'**
  String get platFarmsUnavailableTitle;

  /// No description provided for @platListUnavailable.
  ///
  /// In fr, this message translates to:
  /// **'La liste n’a pas pu être lue. Vérifiez votre connexion, puis réessayez.'**
  String get platListUnavailable;

  /// No description provided for @platNoFarmTitle.
  ///
  /// In fr, this message translates to:
  /// **'Aucune ferme'**
  String get platNoFarmTitle;

  /// No description provided for @platNoFarmYet.
  ///
  /// In fr, this message translates to:
  /// **'Aucune organisation cliente n’a encore de ferme. Ouvrez-en une depuis la fiche d’une organisation.'**
  String get platNoFarmYet;

  /// No description provided for @platFarmsOnPlatformOne.
  ///
  /// In fr, this message translates to:
  /// **'1 ferme sur la plateforme'**
  String get platFarmsOnPlatformOne;

  /// No description provided for @platFarmsOnPlatformMany.
  ///
  /// In fr, this message translates to:
  /// **'{count} fermes sur la plateforme'**
  String platFarmsOnPlatformMany(int count);

  /// No description provided for @platPayment.
  ///
  /// In fr, this message translates to:
  /// **'Paiement'**
  String get platPayment;

  /// No description provided for @platNoSupervisor.
  ///
  /// In fr, this message translates to:
  /// **'Aucun responsable'**
  String get platNoSupervisor;

  /// No description provided for @platNoSubscription.
  ///
  /// In fr, this message translates to:
  /// **'Aucun abonnement'**
  String get platNoSubscription;

  /// No description provided for @platFarmActiveLong.
  ///
  /// In fr, this message translates to:
  /// **'Ferme active'**
  String get platFarmActiveLong;

  /// No description provided for @platFarmClosedLong.
  ///
  /// In fr, this message translates to:
  /// **'Ferme fermée'**
  String get platFarmClosedLong;

  /// No description provided for @platSubUpToDate.
  ///
  /// In fr, this message translates to:
  /// **'À jour'**
  String get platSubUpToDate;

  /// No description provided for @platSubTrial.
  ///
  /// In fr, this message translates to:
  /// **'Période d’essai'**
  String get platSubTrial;

  /// No description provided for @platSubLate.
  ///
  /// In fr, this message translates to:
  /// **'En retard'**
  String get platSubLate;

  /// No description provided for @platSubCancelled.
  ///
  /// In fr, this message translates to:
  /// **'Résilié'**
  String get platSubCancelled;

  /// No description provided for @platSubActive.
  ///
  /// In fr, this message translates to:
  /// **'Actif'**
  String get platSubActive;

  /// No description provided for @platSubUnpaid.
  ///
  /// In fr, this message translates to:
  /// **'Impayé'**
  String get platSubUnpaid;

  /// No description provided for @platSubsLoading.
  ///
  /// In fr, this message translates to:
  /// **'Chargement des abonnements'**
  String get platSubsLoading;

  /// No description provided for @platSubsUnavailableTitle.
  ///
  /// In fr, this message translates to:
  /// **'Abonnements indisponibles'**
  String get platSubsUnavailableTitle;

  /// No description provided for @platNoSubYet.
  ///
  /// In fr, this message translates to:
  /// **'Aucune organisation cliente n’a encore d’abonnement enregistré.'**
  String get platNoSubYet;

  /// No description provided for @platReadOnly.
  ///
  /// In fr, this message translates to:
  /// **'Lecture seule. Un abonnement change quand un paiement aboutit, jamais depuis cet écran.'**
  String get platReadOnly;

  /// No description provided for @platUnnamedOrg.
  ///
  /// In fr, this message translates to:
  /// **'Organisation sans nom'**
  String get platUnnamedOrg;

  /// No description provided for @platTrial.
  ///
  /// In fr, this message translates to:
  /// **'Essai'**
  String get platTrial;

  /// No description provided for @platPeriodUntil.
  ///
  /// In fr, this message translates to:
  /// **'Période en cours jusqu’au {date}'**
  String platPeriodUntil(String date);

  /// No description provided for @platAuditLoading.
  ///
  /// In fr, this message translates to:
  /// **'Chargement du journal'**
  String get platAuditLoading;

  /// No description provided for @platAuditUnavailableTitle.
  ///
  /// In fr, this message translates to:
  /// **'Journal indisponible'**
  String get platAuditUnavailableTitle;

  /// No description provided for @platAuditUnavailable.
  ///
  /// In fr, this message translates to:
  /// **'Le journal d’audit n’a pas pu être lu. Vérifiez votre connexion, puis réessayez.'**
  String get platAuditUnavailable;

  /// No description provided for @platAuditEmptyTitle.
  ///
  /// In fr, this message translates to:
  /// **'Journal vide'**
  String get platAuditEmptyTitle;

  /// No description provided for @platAuditEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Aucune écriture tracée pour le moment.'**
  String get platAuditEmpty;

  /// No description provided for @platAuditTitle.
  ///
  /// In fr, this message translates to:
  /// **'Journal d’audit'**
  String get platAuditTitle;

  /// No description provided for @platAuditLatest.
  ///
  /// In fr, this message translates to:
  /// **'{count} dernières écritures'**
  String platAuditLatest(int count);

  /// No description provided for @platProvisionFailedAction.
  ///
  /// In fr, this message translates to:
  /// **'L’organisation n’a pas pu être créée.'**
  String get platProvisionFailedAction;

  /// No description provided for @platOpenClient.
  ///
  /// In fr, this message translates to:
  /// **'Ouvrir un client'**
  String get platOpenClient;

  /// No description provided for @platProvisionIntro.
  ///
  /// In fr, this message translates to:
  /// **'L’organisation, sa première ferme et l’invitation de son responsable sont créées ensemble.'**
  String get platProvisionIntro;

  /// No description provided for @platOrgNameHint.
  ///
  /// In fr, this message translates to:
  /// **'Ferme avicole de Coyah'**
  String get platOrgNameHint;

  /// No description provided for @platNameRequired.
  ///
  /// In fr, this message translates to:
  /// **'Le nom est obligatoire.'**
  String get platNameRequired;

  /// No description provided for @platFirstFarm.
  ///
  /// In fr, this message translates to:
  /// **'Première ferme'**
  String get platFirstFarm;

  /// No description provided for @platFirstFarmHelper.
  ///
  /// In fr, this message translates to:
  /// **'Facultatif. Le responsable pourra en créer d’autres.'**
  String get platFirstFarmHelper;

  /// No description provided for @platSupervisorAddress.
  ///
  /// In fr, this message translates to:
  /// **'Adresse du responsable'**
  String get platSupervisorAddress;

  /// No description provided for @platSupervisorAddressHelper.
  ///
  /// In fr, this message translates to:
  /// **'Il recevra une invitation et gérera son équipe.'**
  String get platSupervisorAddressHelper;

  /// No description provided for @platOpenTheClient.
  ///
  /// In fr, this message translates to:
  /// **'Ouvrir le client'**
  String get platOpenTheClient;

  /// No description provided for @platOrgOpened.
  ///
  /// In fr, this message translates to:
  /// **'{organisation} est ouverte'**
  String platOrgOpened(String organisation);

  /// No description provided for @platProvisionEmailSent.
  ///
  /// In fr, this message translates to:
  /// **'Un courriel a été envoyé à {email}. Il contient le lien pour rejoindre son organisation comme responsable.'**
  String platProvisionEmailSent(String email);

  /// No description provided for @platLinkShownOnce.
  ///
  /// In fr, this message translates to:
  /// **'Ce lien ne sera plus affiché.'**
  String get platLinkShownOnce;

  /// No description provided for @platReinviteFailedAction.
  ///
  /// In fr, this message translates to:
  /// **'L’invitation n’a pas pu être envoyée.'**
  String get platReinviteFailedAction;

  /// No description provided for @platReinviteRevokes.
  ///
  /// In fr, this message translates to:
  /// **'L’invitation précédente pour cette adresse est révoquée : son lien cesse de valoir dès que le nouveau part.'**
  String get platReinviteRevokes;

  /// No description provided for @platAddressRequired.
  ///
  /// In fr, this message translates to:
  /// **'L’adresse est obligatoire.'**
  String get platAddressRequired;

  /// No description provided for @platAddressInvalid.
  ///
  /// In fr, this message translates to:
  /// **'Cette adresse n’est pas valide.'**
  String get platAddressInvalid;

  /// No description provided for @platInvitationCreatedNotSent.
  ///
  /// In fr, this message translates to:
  /// **'Invitation créée, courriel non parti'**
  String get platInvitationCreatedNotSent;

  /// No description provided for @platReinviteEmailSent.
  ///
  /// In fr, this message translates to:
  /// **'Un courriel est parti vers {email}. Il porte le lien qui lui fera rejoindre {organisation} comme responsable.'**
  String platReinviteEmailSent(String email, String organisation);

  /// No description provided for @authNoSession.
  ///
  /// In fr, this message translates to:
  /// **'session absente de la réponse'**
  String get authNoSession;

  /// No description provided for @billUnexpectedResponse.
  ///
  /// In fr, this message translates to:
  /// **'réponse inattendue du service de paiement'**
  String get billUnexpectedResponse;

  /// No description provided for @errorServerGeneric.
  ///
  /// In fr, this message translates to:
  /// **'Le serveur a refusé l’opération.'**
  String get errorServerGeneric;

  /// No description provided for @signInCreateAccount.
  ///
  /// In fr, this message translates to:
  /// **'Créer un compte'**
  String get signInCreateAccount;

  /// No description provided for @signupTitle.
  ///
  /// In fr, this message translates to:
  /// **'Créer votre compte'**
  String get signupTitle;

  /// No description provided for @signupTrialHint.
  ///
  /// In fr, this message translates to:
  /// **'14 jours d’essai, sans carte bancaire.'**
  String get signupTrialHint;

  /// No description provided for @signupPasswordTooShort.
  ///
  /// In fr, this message translates to:
  /// **'Au moins {count} caractères.'**
  String signupPasswordTooShort(int count);

  /// No description provided for @signupAcceptTerms.
  ///
  /// In fr, this message translates to:
  /// **'J’accepte les conditions générales et la politique de confidentialité.'**
  String get signupAcceptTerms;

  /// No description provided for @signupAcceptRequired.
  ///
  /// In fr, this message translates to:
  /// **'Acceptez les conditions d’utilisation pour créer votre compte.'**
  String get signupAcceptRequired;

  /// No description provided for @signupButton.
  ///
  /// In fr, this message translates to:
  /// **'Créer mon compte'**
  String get signupButton;

  /// No description provided for @signupHaveAccount.
  ///
  /// In fr, this message translates to:
  /// **'J’ai déjà un compte'**
  String get signupHaveAccount;

  /// No description provided for @signupSentTitle.
  ///
  /// In fr, this message translates to:
  /// **'Vérifiez votre boîte'**
  String get signupSentTitle;

  /// No description provided for @signupSentMessage.
  ///
  /// In fr, this message translates to:
  /// **'Si {email} n’a pas encore de compte confirmé, un lien de confirmation vient d’y partir. Ouvrez-le, puis connectez-vous avec votre mot de passe.'**
  String signupSentMessage(String email);

  /// No description provided for @signupTermsOutdated.
  ///
  /// In fr, this message translates to:
  /// **'Les conditions d’utilisation ont changé pendant que vous remplissiez le formulaire. Relisez-les, puis acceptez-les de nouveau.'**
  String get signupTermsOutdated;

  /// No description provided for @signupPasswordRefused.
  ///
  /// In fr, this message translates to:
  /// **'Ce mot de passe est refusé. Choisissez-en un autre.'**
  String get signupPasswordRefused;

  /// No description provided for @signupNotSentAction.
  ///
  /// In fr, this message translates to:
  /// **'L’inscription n’a pas pu être envoyée.'**
  String get signupNotSentAction;

  /// No description provided for @signupNotSentLater.
  ///
  /// In fr, this message translates to:
  /// **'L’inscription n’a pas pu aboutir. Réessayez dans un moment.'**
  String get signupNotSentLater;

  /// No description provided for @signupConfirming.
  ///
  /// In fr, this message translates to:
  /// **'Confirmation de votre adresse…'**
  String get signupConfirming;

  /// No description provided for @signupConfirmedTitle.
  ///
  /// In fr, this message translates to:
  /// **'Adresse confirmée'**
  String get signupConfirmedTitle;

  /// No description provided for @signupConfirmedMessage.
  ///
  /// In fr, this message translates to:
  /// **'Connectez-vous avec votre mot de passe pour créer votre ferme.'**
  String get signupConfirmedMessage;

  /// No description provided for @signupInvalidLink.
  ///
  /// In fr, this message translates to:
  /// **'Ce lien a expiré ou a déjà servi. Connectez-vous : si votre adresse est déjà confirmée, vous entrerez. Sinon, inscrivez-vous de nouveau avec la même adresse, un nouveau lien partira.'**
  String get signupInvalidLink;

  /// No description provided for @signupConfirmFailedAction.
  ///
  /// In fr, this message translates to:
  /// **'La confirmation a échoué.'**
  String get signupConfirmFailedAction;

  /// No description provided for @signupConfirmLater.
  ///
  /// In fr, this message translates to:
  /// **'La confirmation n’a pas pu aboutir. Réessayez dans un moment.'**
  String get signupConfirmLater;

  /// No description provided for @legalTitle.
  ///
  /// In fr, this message translates to:
  /// **'Conditions d’utilisation'**
  String get legalTitle;

  /// No description provided for @legalMessage.
  ///
  /// In fr, this message translates to:
  /// **'Pour continuer, lisez et acceptez les conditions générales et la politique de confidentialité en vigueur.'**
  String get legalMessage;

  /// No description provided for @legalAccept.
  ///
  /// In fr, this message translates to:
  /// **'J’accepte'**
  String get legalAccept;

  /// No description provided for @onboardingTitle.
  ///
  /// In fr, this message translates to:
  /// **'Votre ferme'**
  String get onboardingTitle;

  /// No description provided for @onboardingHint.
  ///
  /// In fr, this message translates to:
  /// **'Trois noms, et vous saisissez. Vos 14 jours d’essai commencent maintenant.'**
  String get onboardingHint;

  /// No description provided for @onboardingFullName.
  ///
  /// In fr, this message translates to:
  /// **'Votre nom, tel qu’il figurera sur vos saisies'**
  String get onboardingFullName;

  /// No description provided for @onboardingOrganizationName.
  ///
  /// In fr, this message translates to:
  /// **'Nom de votre exploitation'**
  String get onboardingOrganizationName;

  /// No description provided for @onboardingFarmName.
  ///
  /// In fr, this message translates to:
  /// **'Nom de la ferme'**
  String get onboardingFarmName;

  /// No description provided for @onboardingFieldRequired.
  ///
  /// In fr, this message translates to:
  /// **'Ce champ est obligatoire.'**
  String get onboardingFieldRequired;

  /// No description provided for @onboardingCreate.
  ///
  /// In fr, this message translates to:
  /// **'Commencer'**
  String get onboardingCreate;

  /// No description provided for @onboardingCreateFailedAction.
  ///
  /// In fr, this message translates to:
  /// **'La ferme n’a pas pu être créée.'**
  String get onboardingCreateFailedAction;

  /// No description provided for @firstStepsTitle.
  ///
  /// In fr, this message translates to:
  /// **'Premiers pas'**
  String get firstStepsTitle;

  /// No description provided for @firstStepsSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Deux gestes, et vos indicateurs se remplissent.'**
  String get firstStepsSubtitle;

  /// No description provided for @firstStepsFlock.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrer votre cheptel de départ'**
  String get firstStepsFlock;

  /// No description provided for @firstStepsCollection.
  ///
  /// In fr, this message translates to:
  /// **'Saisir votre première collecte'**
  String get firstStepsCollection;

  /// No description provided for @firstStepsTeam.
  ///
  /// In fr, this message translates to:
  /// **'Inviter votre équipe'**
  String get firstStepsTeam;

  /// No description provided for @firstStepsOptional.
  ///
  /// In fr, this message translates to:
  /// **'Facultatif, si quelqu’un saisit avec vous'**
  String get firstStepsOptional;

  /// No description provided for @subBannerTrialOverTitle.
  ///
  /// In fr, this message translates to:
  /// **'Votre essai est terminé'**
  String get subBannerTrialOverTitle;

  /// No description provided for @subBannerLapsedTitle.
  ///
  /// In fr, this message translates to:
  /// **'Votre abonnement est échu'**
  String get subBannerLapsedTitle;

  /// No description provided for @subBannerLockedPay.
  ///
  /// In fr, this message translates to:
  /// **'Vos données restent consultables. La saisie reprend dès le règlement : écrivez-nous ou appelez-nous.'**
  String get subBannerLockedPay;

  /// No description provided for @subBannerLockedTellManager.
  ///
  /// In fr, this message translates to:
  /// **'Vos données restent consultables. La saisie reprendra quand le responsable de votre organisation aura réglé l’abonnement.'**
  String get subBannerLockedTellManager;

  /// No description provided for @subBannerPastDueTitle.
  ///
  /// In fr, this message translates to:
  /// **'Le dernier paiement a été refusé'**
  String get subBannerPastDueTitle;

  /// No description provided for @subBannerGracePay.
  ///
  /// In fr, this message translates to:
  /// **'La saisie reste ouverte jusqu’au {date}. Mettez à jour votre carte depuis l’abonnement.'**
  String subBannerGracePay(String date);

  /// No description provided for @subBannerGraceTellManager.
  ///
  /// In fr, this message translates to:
  /// **'La saisie reste ouverte jusqu’au {date}. Le responsable de votre organisation doit mettre à jour le paiement.'**
  String subBannerGraceTellManager(String date);

  /// No description provided for @subBannerSeeSubscription.
  ///
  /// In fr, this message translates to:
  /// **'Voir l’abonnement'**
  String get subBannerSeeSubscription;

  /// No description provided for @subBannerWhatsapp.
  ///
  /// In fr, this message translates to:
  /// **'Écrire sur WhatsApp'**
  String get subBannerWhatsapp;

  /// No description provided for @subBannerWhatsappMessage.
  ///
  /// In fr, this message translates to:
  /// **'Bonjour, je souhaite régler mon abonnement Wousson.'**
  String get subBannerWhatsappMessage;

  /// No description provided for @subBannerCall.
  ///
  /// In fr, this message translates to:
  /// **'Appeler'**
  String get subBannerCall;

  /// No description provided for @subBannerTrialLastDay.
  ///
  /// In fr, this message translates to:
  /// **'Dernier jour d’essai.'**
  String get subBannerTrialLastDay;

  /// No description provided for @subBannerTrialDaysLeft.
  ///
  /// In fr, this message translates to:
  /// **'Plus que {days} jours d’essai.'**
  String subBannerTrialDaysLeft(int days);

  /// No description provided for @signupTooManyRequests.
  ///
  /// In fr, this message translates to:
  /// **'Trop de demandes pour cette adresse. Patientez quelques minutes, puis réessayez.'**
  String get signupTooManyRequests;

  /// No description provided for @signInWelcome.
  ///
  /// In fr, this message translates to:
  /// **'Bienvenue sur Wousson'**
  String get signInWelcome;

  /// No description provided for @signInPrompt.
  ///
  /// In fr, this message translates to:
  /// **'Connectez-vous pour accéder à votre espace.'**
  String get signInPrompt;

  /// No description provided for @homeHello.
  ///
  /// In fr, this message translates to:
  /// **'Bonjour'**
  String get homeHello;

  /// No description provided for @homeIntro.
  ///
  /// In fr, this message translates to:
  /// **'Voici l’état de votre ferme aujourd’hui.'**
  String get homeIntro;

  /// No description provided for @homeEggsOn.
  ///
  /// In fr, this message translates to:
  /// **'Œufs du {day}'**
  String homeEggsOn(String day);

  /// No description provided for @homeVsDayBefore.
  ///
  /// In fr, this message translates to:
  /// **'par rapport à la veille'**
  String get homeVsDayBefore;

  /// No description provided for @homeVsWeekBefore.
  ///
  /// In fr, this message translates to:
  /// **'par rapport à la semaine dernière'**
  String get homeVsWeekBefore;

  /// No description provided for @homeNoComparison.
  ///
  /// In fr, this message translates to:
  /// **'Pas de point de comparaison'**
  String get homeNoComparison;

  /// No description provided for @homeHeadcount.
  ///
  /// In fr, this message translates to:
  /// **'Effectif'**
  String get homeHeadcount;

  /// No description provided for @homeProduction.
  ///
  /// In fr, this message translates to:
  /// **'Production d’œufs'**
  String get homeProduction;

  /// No description provided for @homeLast7Days.
  ///
  /// In fr, this message translates to:
  /// **'7 derniers jours'**
  String get homeLast7Days;

  /// No description provided for @homeNoCollectionInWindow.
  ///
  /// In fr, this message translates to:
  /// **'Aucune collecte sur la période.'**
  String get homeNoCollectionInWindow;

  /// No description provided for @homeChartLabel.
  ///
  /// In fr, this message translates to:
  /// **'Œufs produits et taux de ponte, jour par jour'**
  String get homeChartLabel;

  /// No description provided for @homeFinance.
  ///
  /// In fr, this message translates to:
  /// **'Situation financière'**
  String get homeFinance;

  /// No description provided for @homeSeeDetail.
  ///
  /// In fr, this message translates to:
  /// **'Voir le détail'**
  String get homeSeeDetail;

  /// No description provided for @homeActivities.
  ///
  /// In fr, this message translates to:
  /// **'Dernières activités'**
  String get homeActivities;

  /// No description provided for @homeNoActivity.
  ///
  /// In fr, this message translates to:
  /// **'Aucun geste enregistré pour le moment.'**
  String get homeNoActivity;

  /// No description provided for @homeActCollection.
  ///
  /// In fr, this message translates to:
  /// **'Collecte des œufs'**
  String get homeActCollection;

  /// No description provided for @homeEggsCount.
  ///
  /// In fr, this message translates to:
  /// **'{eggs} œufs'**
  String homeEggsCount(String eggs);

  /// No description provided for @homeYesterday.
  ///
  /// In fr, this message translates to:
  /// **'Hier'**
  String get homeYesterday;

  /// No description provided for @signInNewHere.
  ///
  /// In fr, this message translates to:
  /// **'Nouveau sur Wousson ?'**
  String get signInNewHere;

  /// No description provided for @homePeriod.
  ///
  /// In fr, this message translates to:
  /// **'Période'**
  String get homePeriod;

  /// No description provided for @homeVsSamePeriodLastMonth.
  ///
  /// In fr, this message translates to:
  /// **'par rapport à la même période du mois dernier'**
  String get homeVsSamePeriodLastMonth;

  /// No description provided for @homeVsSamePeriodLastYear.
  ///
  /// In fr, this message translates to:
  /// **'par rapport à la même période de l’année dernière'**
  String get homeVsSamePeriodLastYear;

  /// No description provided for @homeDeathsIn.
  ///
  /// In fr, this message translates to:
  /// **'{count} morts {period}'**
  String homeDeathsIn(String count, String period);

  /// No description provided for @homeOneDeathIn.
  ///
  /// In fr, this message translates to:
  /// **'1 mort {period}'**
  String homeOneDeathIn(String period);

  /// No description provided for @homeNoDeathsIn.
  ///
  /// In fr, this message translates to:
  /// **'Aucun mort {period}'**
  String homeNoDeathsIn(String period);

  /// No description provided for @homeEggsIn.
  ///
  /// In fr, this message translates to:
  /// **'Œufs produits, {period}'**
  String homeEggsIn(String period);

  /// No description provided for @homeMarginIn.
  ///
  /// In fr, this message translates to:
  /// **'Marge, {period}'**
  String homeMarginIn(String period);

  /// No description provided for @homeTrayCostIn.
  ///
  /// In fr, this message translates to:
  /// **'Coût d’une alvéole, {period}'**
  String homeTrayCostIn(String period);

  /// No description provided for @stocksItemsCount.
  ///
  /// In fr, this message translates to:
  /// **'Articles'**
  String get stocksItemsCount;

  /// No description provided for @stocksAlertsCount.
  ///
  /// In fr, this message translates to:
  /// **'Alertes de stock'**
  String get stocksAlertsCount;

  /// No description provided for @stocksRecentExitsCount.
  ///
  /// In fr, this message translates to:
  /// **'Sorties sur 7 jours'**
  String get stocksRecentExitsCount;

  /// No description provided for @invReason.
  ///
  /// In fr, this message translates to:
  /// **'Motif'**
  String get invReason;

  /// No description provided for @invAllReasons.
  ///
  /// In fr, this message translates to:
  /// **'Tous les motifs'**
  String get invAllReasons;

  /// No description provided for @invPeriod.
  ///
  /// In fr, this message translates to:
  /// **'Période'**
  String get invPeriod;

  /// No description provided for @invPeriod7.
  ///
  /// In fr, this message translates to:
  /// **'7 derniers jours'**
  String get invPeriod7;

  /// No description provided for @invPeriod30.
  ///
  /// In fr, this message translates to:
  /// **'30 derniers jours'**
  String get invPeriod30;

  /// No description provided for @invPeriod90.
  ///
  /// In fr, this message translates to:
  /// **'90 derniers jours'**
  String get invPeriod90;

  /// No description provided for @invPeriodAll.
  ///
  /// In fr, this message translates to:
  /// **'Tout l’historique'**
  String get invPeriodAll;

  /// No description provided for @invExitsNoMatch.
  ///
  /// In fr, this message translates to:
  /// **'Aucune sortie ne correspond à ces filtres.'**
  String get invExitsNoMatch;

  /// No description provided for @invExitsNoneShown.
  ///
  /// In fr, this message translates to:
  /// **'Aucune sortie affichée sur {total}'**
  String invExitsNoneShown(int total);

  /// No description provided for @invExitsShowingOne.
  ///
  /// In fr, this message translates to:
  /// **'Affichage de {from} à {to} sur {total} sortie'**
  String invExitsShowingOne(int from, int to, int total);

  /// No description provided for @invExitsShowingMany.
  ///
  /// In fr, this message translates to:
  /// **'Affichage de {from} à {to} sur {total} sorties'**
  String invExitsShowingMany(int from, int to, int total);

  /// No description provided for @invExitsLimit.
  ///
  /// In fr, this message translates to:
  /// **'Seules les {count} sorties les plus récentes sont lues.'**
  String invExitsLimit(int count);

  /// No description provided for @invExceedsStock.
  ///
  /// In fr, this message translates to:
  /// **'La quantité demandée ({requested} {unit}) dépasse le stock disponible ({available} {unit}).'**
  String invExceedsStock(String requested, String available, String unit);

  /// No description provided for @homeCardEggs.
  ///
  /// In fr, this message translates to:
  /// **'Œufs produits'**
  String get homeCardEggs;

  /// No description provided for @homeCardLaying.
  ///
  /// In fr, this message translates to:
  /// **'Taux de ponte'**
  String get homeCardLaying;

  /// No description provided for @homeCardHeadcount.
  ///
  /// In fr, this message translates to:
  /// **'Effectif'**
  String get homeCardHeadcount;

  /// No description provided for @homeCardMargin.
  ///
  /// In fr, this message translates to:
  /// **'Marge'**
  String get homeCardMargin;

  /// No description provided for @homeCardProduction.
  ///
  /// In fr, this message translates to:
  /// **'Production d’œufs'**
  String get homeCardProduction;

  /// No description provided for @homeCardFinance.
  ///
  /// In fr, this message translates to:
  /// **'Situation financière'**
  String get homeCardFinance;

  /// No description provided for @homeCardWatch.
  ///
  /// In fr, this message translates to:
  /// **'À surveiller'**
  String get homeCardWatch;

  /// No description provided for @homeCardTrayCost.
  ///
  /// In fr, this message translates to:
  /// **'Coût par alvéole'**
  String get homeCardTrayCost;

  /// No description provided for @homeCardActivity.
  ///
  /// In fr, this message translates to:
  /// **'Dernières activités'**
  String get homeCardActivity;

  /// No description provided for @homeCustomize.
  ///
  /// In fr, this message translates to:
  /// **'Personnaliser'**
  String get homeCustomize;

  /// No description provided for @homeCustomizeTitle.
  ///
  /// In fr, this message translates to:
  /// **'Personnaliser l’accueil'**
  String get homeCustomizeTitle;

  /// No description provided for @homeCustomizeHint.
  ///
  /// In fr, this message translates to:
  /// **'Cochez les cartes à afficher, et faites-les glisser pour les ordonner.'**
  String get homeCustomizeHint;

  /// No description provided for @homeCustomizeReset.
  ///
  /// In fr, this message translates to:
  /// **'Rétablir l’ordre d’origine'**
  String get homeCustomizeReset;

  /// No description provided for @homeCustomizeAtLeastOne.
  ///
  /// In fr, this message translates to:
  /// **'Gardez au moins une carte visible.'**
  String get homeCustomizeAtLeastOne;

  /// No description provided for @homeCustomizeSaveFailedAction.
  ///
  /// In fr, this message translates to:
  /// **'La disposition de l’accueil n’a pas pu être enregistrée.'**
  String get homeCustomizeSaveFailedAction;

  /// No description provided for @homeCustomizeMove.
  ///
  /// In fr, this message translates to:
  /// **'Déplacer'**
  String get homeCustomizeMove;

  /// No description provided for @invMvOpening.
  ///
  /// In fr, this message translates to:
  /// **'Stock initial'**
  String get invMvOpening;

  /// No description provided for @stkDetailTitle.
  ///
  /// In fr, this message translates to:
  /// **'Détail du mouvement'**
  String get stkDetailTitle;

  /// No description provided for @stkDirection.
  ///
  /// In fr, this message translates to:
  /// **'Sens'**
  String get stkDirection;

  /// No description provided for @stkEntry.
  ///
  /// In fr, this message translates to:
  /// **'Entrée'**
  String get stkEntry;

  /// No description provided for @stkExit.
  ///
  /// In fr, this message translates to:
  /// **'Sortie'**
  String get stkExit;

  /// No description provided for @stkDestination.
  ///
  /// In fr, this message translates to:
  /// **'Destination'**
  String get stkDestination;

  /// No description provided for @stkOccurredOn.
  ///
  /// In fr, this message translates to:
  /// **'Date du mouvement'**
  String get stkOccurredOn;

  /// No description provided for @stkRecordedAt.
  ///
  /// In fr, this message translates to:
  /// **'Enregistré le'**
  String get stkRecordedAt;

  /// No description provided for @stkOrigin.
  ///
  /// In fr, this message translates to:
  /// **'Origine'**
  String get stkOrigin;

  /// No description provided for @stkOriginExpense.
  ///
  /// In fr, this message translates to:
  /// **'Dépense'**
  String get stkOriginExpense;

  /// No description provided for @stkOriginManual.
  ///
  /// In fr, this message translates to:
  /// **'Manuel'**
  String get stkOriginManual;

  /// No description provided for @stkAuthor.
  ///
  /// In fr, this message translates to:
  /// **'Auteur'**
  String get stkAuthor;

  /// No description provided for @stkUnitCost.
  ///
  /// In fr, this message translates to:
  /// **'Coût unitaire'**
  String get stkUnitCost;

  /// No description provided for @stkPerUnit.
  ///
  /// In fr, this message translates to:
  /// **'{amount} par {unit}'**
  String stkPerUnit(String amount, String unit);

  /// No description provided for @stkNote.
  ///
  /// In fr, this message translates to:
  /// **'Note ou justification'**
  String get stkNote;

  /// No description provided for @stkVoucher.
  ///
  /// In fr, this message translates to:
  /// **'Bon'**
  String get stkVoucher;

  /// No description provided for @stkLinked.
  ///
  /// In fr, this message translates to:
  /// **'Mouvements liés'**
  String get stkLinked;

  /// No description provided for @stkFromExpenseHint.
  ///
  /// In fr, this message translates to:
  /// **'Ce mouvement vient d’une dépense. Il se corrige ou s’annule depuis Dépenses, qui reste la référence comptable.'**
  String get stkFromExpenseHint;

  /// No description provided for @stkSeeExpense.
  ///
  /// In fr, this message translates to:
  /// **'Voir les dépenses'**
  String get stkSeeExpense;

  /// No description provided for @stkCorrect.
  ///
  /// In fr, this message translates to:
  /// **'Corriger'**
  String get stkCorrect;

  /// No description provided for @stkCancel.
  ///
  /// In fr, this message translates to:
  /// **'Annuler le mouvement'**
  String get stkCancel;

  /// No description provided for @stkCancellationOf.
  ///
  /// In fr, this message translates to:
  /// **'Annulation : {reason}'**
  String stkCancellationOf(String reason);

  /// No description provided for @stkCorrectionOf.
  ///
  /// In fr, this message translates to:
  /// **'Correction : {reason}'**
  String stkCorrectionOf(String reason);

  /// No description provided for @stkPurchaseFromExpense.
  ///
  /// In fr, this message translates to:
  /// **'Achat par dépense'**
  String get stkPurchaseFromExpense;

  /// No description provided for @stkStatusCorrected.
  ///
  /// In fr, this message translates to:
  /// **'Corrigé'**
  String get stkStatusCorrected;

  /// No description provided for @stkStatusCancelled.
  ///
  /// In fr, this message translates to:
  /// **'Annulé'**
  String get stkStatusCancelled;

  /// No description provided for @stkPackagingContainer.
  ///
  /// In fr, this message translates to:
  /// **'{count} {containers} de {size} {unit}'**
  String stkPackagingContainer(
    String count,
    String containers,
    String size,
    String unit,
  );

  /// No description provided for @stkBags.
  ///
  /// In fr, this message translates to:
  /// **'Sacs'**
  String get stkBags;

  /// No description provided for @stkCans.
  ///
  /// In fr, this message translates to:
  /// **'Bidons'**
  String get stkCans;

  /// No description provided for @stkLinkedPurchase.
  ///
  /// In fr, this message translates to:
  /// **'Achat lié'**
  String get stkLinkedPurchase;

  /// No description provided for @stkTotalAmount.
  ///
  /// In fr, this message translates to:
  /// **'Montant total'**
  String get stkTotalAmount;

  /// No description provided for @stkPackaging.
  ///
  /// In fr, this message translates to:
  /// **'Conditionnement'**
  String get stkPackaging;

  /// No description provided for @stkReceived.
  ///
  /// In fr, this message translates to:
  /// **'Quantité reçue'**
  String get stkReceived;

  /// No description provided for @stkStatus.
  ///
  /// In fr, this message translates to:
  /// **'Statut'**
  String get stkStatus;

  /// No description provided for @stkExpenseCancelled.
  ///
  /// In fr, this message translates to:
  /// **'Dépense annulée'**
  String get stkExpenseCancelled;

  /// No description provided for @stkOriginal.
  ///
  /// In fr, this message translates to:
  /// **'Saisie d’origine'**
  String get stkOriginal;

  /// No description provided for @stkCancelTitle.
  ///
  /// In fr, this message translates to:
  /// **'Annuler ce mouvement'**
  String get stkCancelTitle;

  /// No description provided for @stkCorrectTitle.
  ///
  /// In fr, this message translates to:
  /// **'Corriger ce mouvement'**
  String get stkCorrectTitle;

  /// No description provided for @stkCancelExplanation.
  ///
  /// In fr, this message translates to:
  /// **'Le mouvement reste dans l’historique, marqué annulé. Un mouvement inverse compense son effet actuel, corrections comprises. Une annulation ne se fait qu’une fois.'**
  String get stkCancelExplanation;

  /// No description provided for @stkCorrectExplanation.
  ///
  /// In fr, this message translates to:
  /// **'Saisissez la quantité réelle. La différence s’enregistre dans un mouvement lié ; la saisie d’origine reste telle quelle.'**
  String get stkCorrectExplanation;

  /// No description provided for @stkRealQuantity.
  ///
  /// In fr, this message translates to:
  /// **'Quantité réelle ({unit})'**
  String stkRealQuantity(String unit);

  /// No description provided for @stkJustification.
  ///
  /// In fr, this message translates to:
  /// **'Justification'**
  String get stkJustification;

  /// No description provided for @stkJustificationRequired.
  ///
  /// In fr, this message translates to:
  /// **'Obligatoire : elle reste dans l’historique.'**
  String get stkJustificationRequired;

  /// No description provided for @stkCancelFailedAction.
  ///
  /// In fr, this message translates to:
  /// **'L’annulation n’a pas pu être enregistrée.'**
  String get stkCancelFailedAction;

  /// No description provided for @stkCorrectFailedAction.
  ///
  /// In fr, this message translates to:
  /// **'La correction n’a pas pu être enregistrée.'**
  String get stkCorrectFailedAction;

  /// No description provided for @stkAll.
  ///
  /// In fr, this message translates to:
  /// **'Tous'**
  String get stkAll;

  /// No description provided for @stkEntries.
  ///
  /// In fr, this message translates to:
  /// **'Entrées'**
  String get stkEntries;

  /// No description provided for @stkExits.
  ///
  /// In fr, this message translates to:
  /// **'Sorties'**
  String get stkExits;

  /// No description provided for @stkHistoryTitle.
  ///
  /// In fr, this message translates to:
  /// **'Historique des mouvements'**
  String get stkHistoryTitle;

  /// No description provided for @stkHistorySubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Entrées et sorties, les plus récentes d’abord'**
  String get stkHistorySubtitle;

  /// No description provided for @stkSearch.
  ///
  /// In fr, this message translates to:
  /// **'Rechercher un article ou une note'**
  String get stkSearch;

  /// No description provided for @stkAllItems.
  ///
  /// In fr, this message translates to:
  /// **'Tous les articles'**
  String get stkAllItems;

  /// No description provided for @stkShowMore.
  ///
  /// In fr, this message translates to:
  /// **'Afficher plus'**
  String get stkShowMore;

  /// No description provided for @stkRecordedOn.
  ///
  /// In fr, this message translates to:
  /// **'saisi le {date}'**
  String stkRecordedOn(String date);

  /// No description provided for @stocksPageSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Gestion des stocks, entrées et sorties'**
  String get stocksPageSubtitle;

  /// No description provided for @stkSelectedItem.
  ///
  /// In fr, this message translates to:
  /// **'Article sélectionné'**
  String get stkSelectedItem;

  /// No description provided for @stkSeeDetail.
  ///
  /// In fr, this message translates to:
  /// **'Détail et historique'**
  String get stkSeeDetail;

  /// No description provided for @stkNoMovementYet.
  ///
  /// In fr, this message translates to:
  /// **'Aucun mouvement enregistré pour l’instant.'**
  String get stkNoMovementYet;

  /// No description provided for @stkNoMatch.
  ///
  /// In fr, this message translates to:
  /// **'Aucun mouvement ne correspond à ces filtres.'**
  String get stkNoMatch;

  /// No description provided for @finOptional.
  ///
  /// In fr, this message translates to:
  /// **'Facultatif.'**
  String get finOptional;

  /// No description provided for @finFeedPurchaseIncomplete.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez l’article et décrivez ce qui a été livré.'**
  String get finFeedPurchaseIncomplete;

  /// No description provided for @finFeedCorrectionHelper.
  ///
  /// In fr, this message translates to:
  /// **'Obligatoire. Une quantité différente s’enregistre en stock par différence ; un montant seul n’y touche pas.'**
  String get finFeedCorrectionHelper;

  /// No description provided for @finFeedPurchaseSave.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrer, l’aliment entre en stock'**
  String get finFeedPurchaseSave;

  /// No description provided for @finFeedItem.
  ///
  /// In fr, this message translates to:
  /// **'Article d’aliment'**
  String get finFeedItem;

  /// No description provided for @finFeedPackaging.
  ///
  /// In fr, this message translates to:
  /// **'Livré en'**
  String get finFeedPackaging;

  /// No description provided for @finFeedQuantity.
  ///
  /// In fr, this message translates to:
  /// **'Quantité ({unit})'**
  String finFeedQuantity(String unit);

  /// No description provided for @finFeedContainerCount.
  ///
  /// In fr, this message translates to:
  /// **'Nombre de contenants'**
  String get finFeedContainerCount;

  /// No description provided for @finFeedContainerSize.
  ///
  /// In fr, this message translates to:
  /// **'Contenance de chacun ({unit})'**
  String finFeedContainerSize(String unit);

  /// No description provided for @finFeedContainerSizeHelper.
  ///
  /// In fr, this message translates to:
  /// **'Un format courant, ou une autre contenance.'**
  String get finFeedContainerSizeHelper;

  /// No description provided for @finFeedReceivedUnknown.
  ///
  /// In fr, this message translates to:
  /// **'Quantité reçue : à compléter.'**
  String get finFeedReceivedUnknown;

  /// No description provided for @finFeedReceived.
  ///
  /// In fr, this message translates to:
  /// **'Entrera en stock : {quantity}'**
  String finFeedReceived(String quantity);

  /// No description provided for @finFeedUnitCostUnknown.
  ///
  /// In fr, this message translates to:
  /// **'Coût unitaire : saisissez le montant.'**
  String get finFeedUnitCostUnknown;

  /// No description provided for @finFeedUnitCost.
  ///
  /// In fr, this message translates to:
  /// **'Coût unitaire : {cost}'**
  String finFeedUnitCost(String cost);

  /// No description provided for @finFeedCancelExplanation.
  ///
  /// In fr, this message translates to:
  /// **'La dépense reste au journal, annulée. Le stock rend ce que l’achat a fait entrer, ce qui est refusé si l’aliment a déjà été consommé. Une annulation ne se fait qu’une fois et ne se rétablit pas.'**
  String get finFeedCancelExplanation;

  /// No description provided for @delTitle.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer l’organisation'**
  String get delTitle;

  /// No description provided for @delExplain.
  ///
  /// In fr, this message translates to:
  /// **'Toutes les fermes et toutes les saisies de l’organisation seront effacées, sans retour possible.'**
  String get delExplain;

  /// No description provided for @delExplainDelay.
  ///
  /// In fr, this message translates to:
  /// **'Après votre demande, vous gardez {days} jours pour l’annuler.'**
  String delExplainDelay(int days);

  /// No description provided for @delAction.
  ///
  /// In fr, this message translates to:
  /// **'Demander la suppression'**
  String get delAction;

  /// No description provided for @delPasswordPrompt.
  ///
  /// In fr, this message translates to:
  /// **'Saisissez votre mot de passe pour confirmer la demande.'**
  String get delPasswordPrompt;

  /// No description provided for @delPassword.
  ///
  /// In fr, this message translates to:
  /// **'Mot de passe'**
  String get delPassword;

  /// No description provided for @delConfirm.
  ///
  /// In fr, this message translates to:
  /// **'Confirmer la demande'**
  String get delConfirm;

  /// No description provided for @delPasswordWrong.
  ///
  /// In fr, this message translates to:
  /// **'Mot de passe incorrect.'**
  String get delPasswordWrong;

  /// No description provided for @delPending.
  ///
  /// In fr, this message translates to:
  /// **'La suppression est demandée. L’organisation sera effacée à partir du {date}.'**
  String delPending(String date);

  /// No description provided for @delCancelAction.
  ///
  /// In fr, this message translates to:
  /// **'Annuler la demande'**
  String get delCancelAction;

  /// No description provided for @delCancelled.
  ///
  /// In fr, this message translates to:
  /// **'La demande de suppression est annulée.'**
  String get delCancelled;

  /// No description provided for @delStatusFailedAction.
  ///
  /// In fr, this message translates to:
  /// **'L’état de la demande n’a pas pu être lu.'**
  String get delStatusFailedAction;

  /// No description provided for @delRequestFailedAction.
  ///
  /// In fr, this message translates to:
  /// **'La demande n’a pas pu être envoyée.'**
  String get delRequestFailedAction;

  /// No description provided for @delCancelFailedAction.
  ///
  /// In fr, this message translates to:
  /// **'L’annulation a échoué.'**
  String get delCancelFailedAction;

  /// No description provided for @delBannerTitle.
  ///
  /// In fr, this message translates to:
  /// **'Suppression de l’organisation demandée'**
  String get delBannerTitle;

  /// No description provided for @delBannerManager.
  ///
  /// In fr, this message translates to:
  /// **'Toutes les données seront effacées à partir du {date}. Vous pouvez encore annuler.'**
  String delBannerManager(String date);

  /// No description provided for @delBannerMember.
  ///
  /// In fr, this message translates to:
  /// **'Toutes les données seront effacées à partir du {date}. Seul le responsable peut annuler.'**
  String delBannerMember(String date);

  /// No description provided for @delBannerSee.
  ///
  /// In fr, this message translates to:
  /// **'Voir la demande'**
  String get delBannerSee;

  /// No description provided for @accDeleteTitle.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer mon compte'**
  String get accDeleteTitle;

  /// No description provided for @accDeleteExplain.
  ///
  /// In fr, this message translates to:
  /// **'Vous quittez l’organisation, et votre adresse, votre mot de passe, votre téléphone et votre photo sont effacés tout de suite, sans retour possible. Votre nom reste sur les saisies que vous avez faites.'**
  String get accDeleteExplain;

  /// No description provided for @accDeleteAction.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer mon compte'**
  String get accDeleteAction;

  /// No description provided for @accDeletePasswordPrompt.
  ///
  /// In fr, this message translates to:
  /// **'Saisissez votre mot de passe pour supprimer votre compte.'**
  String get accDeletePasswordPrompt;

  /// No description provided for @accDeleteConfirm.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer définitivement'**
  String get accDeleteConfirm;

  /// No description provided for @accDeleteFailedAction.
  ///
  /// In fr, this message translates to:
  /// **'Le compte n’a pas pu être supprimé.'**
  String get accDeleteFailedAction;

  /// No description provided for @navSteering.
  ///
  /// In fr, this message translates to:
  /// **'Pilotage'**
  String get navSteering;

  /// No description provided for @navDashboard.
  ///
  /// In fr, this message translates to:
  /// **'Tableau de bord'**
  String get navDashboard;

  /// No description provided for @notifDelete.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer'**
  String get notifDelete;

  /// No description provided for @notifDeleteFailed.
  ///
  /// In fr, this message translates to:
  /// **'L’alerte n’a pas pu être supprimée. Vérifiez votre connexion, puis réessayez.'**
  String get notifDeleteFailed;

  /// No description provided for @dashLoading.
  ///
  /// In fr, this message translates to:
  /// **'Chargement du tableau de bord'**
  String get dashLoading;

  /// No description provided for @dashUnavailableTitle.
  ///
  /// In fr, this message translates to:
  /// **'Tableau de bord indisponible'**
  String get dashUnavailableTitle;

  /// No description provided for @dashCustomers.
  ///
  /// In fr, this message translates to:
  /// **'Clients'**
  String get dashCustomers;

  /// No description provided for @dashCustomersTotal.
  ///
  /// In fr, this message translates to:
  /// **'Organisations'**
  String get dashCustomersTotal;

  /// No description provided for @dashNew30d.
  ///
  /// In fr, this message translates to:
  /// **'Nouveaux sur 30 jours'**
  String get dashNew30d;

  /// No description provided for @dashPrevious30d.
  ///
  /// In fr, this message translates to:
  /// **'{count} sur les 30 jours précédents.'**
  String dashPrevious30d(int count);

  /// No description provided for @dashActivated.
  ///
  /// In fr, this message translates to:
  /// **'Activés'**
  String get dashActivated;

  /// No description provided for @dashActive7d.
  ///
  /// In fr, this message translates to:
  /// **'Actifs sur 7 jours'**
  String get dashActive7d;

  /// No description provided for @dashActive30d.
  ///
  /// In fr, this message translates to:
  /// **'Actifs sur 30 jours'**
  String get dashActive30d;

  /// No description provided for @dashPaying.
  ///
  /// In fr, this message translates to:
  /// **'Payants'**
  String get dashPaying;

  /// No description provided for @dashFarms.
  ///
  /// In fr, this message translates to:
  /// **'Fermes ouvertes'**
  String get dashFarms;

  /// No description provided for @dashMembers.
  ///
  /// In fr, this message translates to:
  /// **'Membres actifs'**
  String get dashMembers;

  /// No description provided for @dashCustomersNote.
  ///
  /// In fr, this message translates to:
  /// **'Activé : une première collecte enregistrée. Actif : au moins une saisie sur la période.'**
  String get dashCustomersNote;

  /// No description provided for @dashSubscriptions.
  ///
  /// In fr, this message translates to:
  /// **'Abonnements'**
  String get dashSubscriptions;

  /// No description provided for @dashTrialing.
  ///
  /// In fr, this message translates to:
  /// **'En essai'**
  String get dashTrialing;

  /// No description provided for @dashSubActive.
  ///
  /// In fr, this message translates to:
  /// **'Actifs'**
  String get dashSubActive;

  /// No description provided for @dashPastDue.
  ///
  /// In fr, this message translates to:
  /// **'En relance'**
  String get dashPastDue;

  /// No description provided for @dashLocked.
  ///
  /// In fr, this message translates to:
  /// **'En lecture seule'**
  String get dashLocked;

  /// No description provided for @dashTrialsEnding.
  ///
  /// In fr, this message translates to:
  /// **'Essais finissant sous 7 jours'**
  String get dashTrialsEnding;

  /// No description provided for @dashCancelling.
  ///
  /// In fr, this message translates to:
  /// **'Résiliations programmées'**
  String get dashCancelling;

  /// No description provided for @dashNoSubscription.
  ///
  /// In fr, this message translates to:
  /// **'Sans abonnement'**
  String get dashNoSubscription;

  /// No description provided for @dashRevenueTitle.
  ///
  /// In fr, this message translates to:
  /// **'Ventes'**
  String get dashRevenueTitle;

  /// No description provided for @dashRevenueIn.
  ///
  /// In fr, this message translates to:
  /// **'Ventes en {currency}'**
  String dashRevenueIn(String currency);

  /// No description provided for @dashMrr.
  ///
  /// In fr, this message translates to:
  /// **'Revenu mensuel récurrent'**
  String get dashMrr;

  /// No description provided for @dashThisMonth.
  ///
  /// In fr, this message translates to:
  /// **'Encaissé ce mois-ci'**
  String get dashThisMonth;

  /// No description provided for @dashLastMonth.
  ///
  /// In fr, this message translates to:
  /// **'Encaissé le mois dernier'**
  String get dashLastMonth;

  /// No description provided for @dashTotalCollected.
  ///
  /// In fr, this message translates to:
  /// **'Total encaissé'**
  String get dashTotalCollected;

  /// No description provided for @dashPaymentsCount.
  ///
  /// In fr, this message translates to:
  /// **'{count} règlement(s) encaissé(s) depuis l’ouverture. Ci-dessous, les douze derniers mois.'**
  String dashPaymentsCount(int count);

  /// No description provided for @dashNoRevenue.
  ///
  /// In fr, this message translates to:
  /// **'Aucun règlement d’abonnement encaissé pour le moment.'**
  String get dashNoRevenue;

  /// No description provided for @dashRefunds.
  ///
  /// In fr, this message translates to:
  /// **'{count} règlement(s) remboursé(s), hors de ces totaux.'**
  String dashRefunds(int count);

  /// No description provided for @dashSignups.
  ///
  /// In fr, this message translates to:
  /// **'Inscriptions sur douze mois'**
  String get dashSignups;

  /// No description provided for @dashUsage.
  ///
  /// In fr, this message translates to:
  /// **'Usage sur 30 jours'**
  String get dashUsage;

  /// No description provided for @dashUsageNote.
  ///
  /// In fr, this message translates to:
  /// **'Des nombres de saisies, jamais leur contenu.'**
  String get dashUsageNote;

  /// No description provided for @dashCollections.
  ///
  /// In fr, this message translates to:
  /// **'Collectes'**
  String get dashCollections;

  /// No description provided for @dashLivestockEvents.
  ///
  /// In fr, this message translates to:
  /// **'Événements de cheptel'**
  String get dashLivestockEvents;

  /// No description provided for @dashInventoryMovements.
  ///
  /// In fr, this message translates to:
  /// **'Mouvements de stock'**
  String get dashInventoryMovements;

  /// No description provided for @dashSales.
  ///
  /// In fr, this message translates to:
  /// **'Ventes saisies'**
  String get dashSales;

  /// No description provided for @dashExpenses.
  ///
  /// In fr, this message translates to:
  /// **'Dépenses saisies'**
  String get dashExpenses;

  /// No description provided for @dashRecentPayments.
  ///
  /// In fr, this message translates to:
  /// **'Derniers règlements'**
  String get dashRecentPayments;

  /// No description provided for @settingsTabCompany.
  ///
  /// In fr, this message translates to:
  /// **'Entreprise'**
  String get settingsTabCompany;

  /// No description provided for @companyTitle.
  ///
  /// In fr, this message translates to:
  /// **'Fiche de l’entreprise'**
  String get companyTitle;

  /// No description provided for @companyHint.
  ///
  /// In fr, this message translates to:
  /// **'Ces mentions figurent en tête de vos factures, reçus et bons. Une mention vide s’imprime « Xxxxx ». Chaque changement est conservé dans le journal.'**
  String get companyHint;

  /// No description provided for @companyLoading.
  ///
  /// In fr, this message translates to:
  /// **'Chargement de la fiche…'**
  String get companyLoading;

  /// No description provided for @companyUnavailable.
  ///
  /// In fr, this message translates to:
  /// **'Fiche indisponible'**
  String get companyUnavailable;

  /// No description provided for @companyUnavailableDescription.
  ///
  /// In fr, this message translates to:
  /// **'La fiche de l’entreprise n’a pas pu être lue. Vérifiez votre connexion.'**
  String get companyUnavailableDescription;

  /// No description provided for @companyMissing.
  ///
  /// In fr, this message translates to:
  /// **'Il manque encore {items} : vos pièces ne sont pas opposables tant qu’elles portent « Xxxxx ».'**
  String companyMissing(String items);

  /// No description provided for @companySectionIdentity.
  ///
  /// In fr, this message translates to:
  /// **'IDENTITÉ LÉGALE'**
  String get companySectionIdentity;

  /// No description provided for @companySectionContact.
  ///
  /// In fr, this message translates to:
  /// **'COORDONNÉES'**
  String get companySectionContact;

  /// No description provided for @companyLegalName.
  ///
  /// In fr, this message translates to:
  /// **'Raison sociale'**
  String get companyLegalName;

  /// No description provided for @companyLegalForm.
  ///
  /// In fr, this message translates to:
  /// **'Forme juridique'**
  String get companyLegalForm;

  /// No description provided for @companyLegalFormHint.
  ///
  /// In fr, this message translates to:
  /// **'Par exemple : SARL, SA, entreprise individuelle'**
  String get companyLegalFormHint;

  /// No description provided for @companyTaxId.
  ///
  /// In fr, this message translates to:
  /// **'NIF (numéro d’identification fiscale)'**
  String get companyTaxId;

  /// No description provided for @companyTradeRegister.
  ///
  /// In fr, this message translates to:
  /// **'RCCM'**
  String get companyTradeRegister;

  /// No description provided for @companyTaxRegime.
  ///
  /// In fr, this message translates to:
  /// **'Régime fiscal'**
  String get companyTaxRegime;

  /// No description provided for @companyAddress.
  ///
  /// In fr, this message translates to:
  /// **'Adresse'**
  String get companyAddress;

  /// No description provided for @companyPhone.
  ///
  /// In fr, this message translates to:
  /// **'Téléphone'**
  String get companyPhone;

  /// No description provided for @companyEmail.
  ///
  /// In fr, this message translates to:
  /// **'Adresse électronique'**
  String get companyEmail;

  /// No description provided for @companySaved.
  ///
  /// In fr, this message translates to:
  /// **'Fiche enregistrée. Les prochaines pièces la porteront.'**
  String get companySaved;

  /// No description provided for @finCulledCount.
  ///
  /// In fr, this message translates to:
  /// **'Pondeuses qui quittent le cheptel'**
  String get finCulledCount;

  /// No description provided for @finCulledCountHelper.
  ///
  /// In fr, this message translates to:
  /// **'Elles sortent de l’effectif avec la vente. Annuler la vente les y remet.'**
  String get finCulledCountHelper;

  /// No description provided for @finEnterCulledCount.
  ///
  /// In fr, this message translates to:
  /// **'Indiquez combien de pondeuses quittent le cheptel.'**
  String get finEnterCulledCount;

  /// No description provided for @finFeedConsumed.
  ///
  /// In fr, this message translates to:
  /// **'Aliment consommé'**
  String get finFeedConsumed;

  /// No description provided for @finOtherCosts.
  ///
  /// In fr, this message translates to:
  /// **'Autres dépenses'**
  String get finOtherCosts;

  /// No description provided for @finRearingLine.
  ///
  /// In fr, this message translates to:
  /// **'Élevage des poussins'**
  String get finRearingLine;

  /// No description provided for @finCharges.
  ///
  /// In fr, this message translates to:
  /// **'Charges'**
  String get finCharges;

  /// No description provided for @finExpensesPaid.
  ///
  /// In fr, this message translates to:
  /// **'Dépenses payées, achats d’aliment compris'**
  String get finExpensesPaid;

  /// No description provided for @finFeedPurchasesInStock.
  ///
  /// In fr, this message translates to:
  /// **'Dont achats d’aliment entrés en stock'**
  String get finFeedPurchasesInStock;

  /// No description provided for @finUnvaluedFeed.
  ///
  /// In fr, this message translates to:
  /// **'{quantity} d’aliment sortis sans prix d’achat connu : comptés à zéro. Saisissez un prix sur le stock initial pour les valoriser.'**
  String finUnvaluedFeed(String quantity);

  /// No description provided for @finCostBasis.
  ///
  /// In fr, this message translates to:
  /// **'Aliment compté quand il est consommé, pas quand il est acheté : {feed} d’aliment, {other} d’autres dépenses.'**
  String finCostBasis(String feed, String other);

  /// No description provided for @feedRationSuggestion.
  ///
  /// In fr, this message translates to:
  /// **'Ration du jour : {quantity} {unit} pour {birds}'**
  String feedRationSuggestion(String quantity, String unit, String birds);

  /// No description provided for @invStateNoStockYet.
  ///
  /// In fr, this message translates to:
  /// **'Pas encore de stock'**
  String get invStateNoStockYet;

  /// No description provided for @stkVoucherInRow.
  ///
  /// In fr, this message translates to:
  /// **'Bon {number} : touchez la ligne pour l’imprimer'**
  String stkVoucherInRow(String number);

  /// No description provided for @docDownloaded.
  ///
  /// In fr, this message translates to:
  /// **'Pièce téléchargée : {file}. Ouvrez-la pour l’imprimer ou l’envoyer.'**
  String docDownloaded(String file);

  /// No description provided for @finEggStock.
  ///
  /// In fr, this message translates to:
  /// **'Œufs disponibles à cette date : {trays} alvéoles'**
  String finEggStock(String trays);

  /// No description provided for @finEggStockExceeded.
  ///
  /// In fr, this message translates to:
  /// **'Cette vente dépasse les œufs ramassés : elle ne peut pas être enregistrée. Réduisez la quantité ou enregistrez d’abord la collecte.'**
  String get finEggStockExceeded;

  /// No description provided for @stkOriginAuto.
  ///
  /// In fr, this message translates to:
  /// **'Ration automatique'**
  String get stkOriginAuto;

  /// No description provided for @finBadgeCancelled.
  ///
  /// In fr, this message translates to:
  /// **'Annulée'**
  String get finBadgeCancelled;

  /// No description provided for @finProofTitle.
  ///
  /// In fr, this message translates to:
  /// **'Justificatifs'**
  String get finProofTitle;

  /// No description provided for @finProofOpen.
  ///
  /// In fr, this message translates to:
  /// **'Voir les justificatifs'**
  String get finProofOpen;

  /// No description provided for @finProofAdd.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter une photo'**
  String get finProofAdd;

  /// No description provided for @finProofCamera.
  ///
  /// In fr, this message translates to:
  /// **'Prendre une photo'**
  String get finProofCamera;

  /// No description provided for @finProofGallery.
  ///
  /// In fr, this message translates to:
  /// **'Choisir dans la galerie'**
  String get finProofGallery;

  /// No description provided for @finProofNone.
  ///
  /// In fr, this message translates to:
  /// **'Aucun justificatif pour cette dépense.'**
  String get finProofNone;

  /// No description provided for @finProofRemove.
  ///
  /// In fr, this message translates to:
  /// **'Retirer'**
  String get finProofRemove;

  /// No description provided for @finProofRemoveConfirm.
  ///
  /// In fr, this message translates to:
  /// **'Retirer ce justificatif ? Le retrait est inscrit au journal.'**
  String get finProofRemoveConfirm;

  /// No description provided for @finProofTooLarge.
  ///
  /// In fr, this message translates to:
  /// **'Cette image pèse plus de 3 Mo. Choisissez une image plus légère.'**
  String get finProofTooLarge;

  /// No description provided for @finProofLimit.
  ///
  /// In fr, this message translates to:
  /// **'Cinq justificatifs au plus par dépense.'**
  String get finProofLimit;

  /// No description provided for @finProofClosedMonth.
  ///
  /// In fr, this message translates to:
  /// **'Mois clôturé : les justificatifs s’ajoutent encore, mais ne se retirent plus.'**
  String get finProofClosedMonth;

  /// No description provided for @finProofNotRemovable.
  ///
  /// In fr, this message translates to:
  /// **'Ce justificatif ne peut pas être retiré.'**
  String get finProofNotRemovable;

  /// No description provided for @finProofUploadFailed.
  ///
  /// In fr, this message translates to:
  /// **'Le justificatif n’a pas pu être envoyé.'**
  String get finProofUploadFailed;

  /// No description provided for @finProofRemoveFailed.
  ///
  /// In fr, this message translates to:
  /// **'Le justificatif n’a pas pu être retiré.'**
  String get finProofRemoveFailed;

  /// No description provided for @finProofLoadFailed.
  ///
  /// In fr, this message translates to:
  /// **'Les justificatifs n’ont pas pu être lus. Vérifiez votre connexion, puis réessayez.'**
  String get finProofLoadFailed;

  /// No description provided for @finProofUnsent.
  ///
  /// In fr, this message translates to:
  /// **'Dépense enregistrée. Photos non envoyées : {count}. Ajoutez-les depuis la liste des dépenses.'**
  String finProofUnsent(int count);

  /// No description provided for @filterWithoutProof.
  ///
  /// In fr, this message translates to:
  /// **'Sans justificatif'**
  String get filterWithoutProof;

  /// No description provided for @finExpAllHaveProof.
  ///
  /// In fr, this message translates to:
  /// **'Toutes les dépenses de la période ont leur justificatif.'**
  String get finExpAllHaveProof;

  /// No description provided for @navContacts.
  ///
  /// In fr, this message translates to:
  /// **'Carnet'**
  String get navContacts;

  /// No description provided for @ctcNew.
  ///
  /// In fr, this message translates to:
  /// **'Nouvelle fiche'**
  String get ctcNew;

  /// No description provided for @ctcEdit.
  ///
  /// In fr, this message translates to:
  /// **'Modifier la fiche'**
  String get ctcEdit;

  /// No description provided for @ctcSave.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrer la fiche'**
  String get ctcSave;

  /// No description provided for @ctcSaveFailed.
  ///
  /// In fr, this message translates to:
  /// **'La fiche n’a pas pu être enregistrée.'**
  String get ctcSaveFailed;

  /// No description provided for @ctcEnterName.
  ///
  /// In fr, this message translates to:
  /// **'Indiquez le nom.'**
  String get ctcEnterName;

  /// No description provided for @ctcChooseRole.
  ///
  /// In fr, this message translates to:
  /// **'Une fiche est cliente, fournisseuse, ou les deux.'**
  String get ctcChooseRole;

  /// No description provided for @ctcPhoneInvalid.
  ///
  /// In fr, this message translates to:
  /// **'Ce numéro n’est pas valide. Indiquez-le avec son indicatif, par exemple +224 622 12 34 56.'**
  String get ctcPhoneInvalid;

  /// No description provided for @ctcPhoneHelper.
  ///
  /// In fr, this message translates to:
  /// **'Un numéro local reçoit {code}.'**
  String ctcPhoneHelper(String code);

  /// No description provided for @ctcPhoneHelperNoCode.
  ///
  /// In fr, this message translates to:
  /// **'Avec l’indicatif du pays, par exemple +224.'**
  String get ctcPhoneHelperNoCode;

  /// No description provided for @ctcPhoneShared.
  ///
  /// In fr, this message translates to:
  /// **'Ce numéro est déjà sur la fiche « {name} ». Vous pouvez enregistrer quand même, ou les fusionner depuis le carnet.'**
  String ctcPhoneShared(String name);

  /// No description provided for @ctcLocality.
  ///
  /// In fr, this message translates to:
  /// **'Localité'**
  String get ctcLocality;

  /// No description provided for @ctcNotes.
  ///
  /// In fr, this message translates to:
  /// **'Notes'**
  String get ctcNotes;

  /// No description provided for @ctcRoleCustomer.
  ///
  /// In fr, this message translates to:
  /// **'Client'**
  String get ctcRoleCustomer;

  /// No description provided for @ctcRoleSupplier.
  ///
  /// In fr, this message translates to:
  /// **'Fournisseur'**
  String get ctcRoleSupplier;

  /// No description provided for @ctcArchived.
  ///
  /// In fr, this message translates to:
  /// **'Archivée'**
  String get ctcArchived;

  /// No description provided for @ctcLinksSalesNamed.
  ///
  /// In fr, this message translates to:
  /// **'Les ventes au nom de « {name} » seront rattachées à cette fiche.'**
  String ctcLinksSalesNamed(String name);

  /// No description provided for @ctcCreateNamed.
  ///
  /// In fr, this message translates to:
  /// **'Créer la fiche « {name} »'**
  String ctcCreateNamed(String name);

  /// No description provided for @ctcUnlink.
  ///
  /// In fr, this message translates to:
  /// **'Retirer la fiche'**
  String get ctcUnlink;

  /// No description provided for @ctcCustomerHelper.
  ///
  /// In fr, this message translates to:
  /// **'Tapez les premières lettres. Une vente à crédit demande une fiche.'**
  String get ctcCustomerHelper;

  /// No description provided for @ctcCreditNeedsContact.
  ///
  /// In fr, this message translates to:
  /// **'Il reste un montant à régler : choisissez ou créez la fiche du client.'**
  String get ctcCreditNeedsContact;

  /// No description provided for @ctcSearch.
  ///
  /// In fr, this message translates to:
  /// **'Rechercher un nom ou un numéro'**
  String get ctcSearch;

  /// No description provided for @ctcFilterAll.
  ///
  /// In fr, this message translates to:
  /// **'Tous'**
  String get ctcFilterAll;

  /// No description provided for @ctcFilterCustomers.
  ///
  /// In fr, this message translates to:
  /// **'Clients'**
  String get ctcFilterCustomers;

  /// No description provided for @ctcFilterSuppliers.
  ///
  /// In fr, this message translates to:
  /// **'Fournisseurs'**
  String get ctcFilterSuppliers;

  /// No description provided for @ctcFilterArchived.
  ///
  /// In fr, this message translates to:
  /// **'Archivées'**
  String get ctcFilterArchived;

  /// No description provided for @ctcUnavailableTitle.
  ///
  /// In fr, this message translates to:
  /// **'Carnet indisponible'**
  String get ctcUnavailableTitle;

  /// No description provided for @ctcUnavailableDescription.
  ///
  /// In fr, this message translates to:
  /// **'Le carnet n’a pas pu être lu. Vérifiez votre connexion, puis réessayez.'**
  String get ctcUnavailableDescription;

  /// No description provided for @ctcNone.
  ///
  /// In fr, this message translates to:
  /// **'Aucune fiche'**
  String get ctcNone;

  /// No description provided for @ctcNoneDescription.
  ///
  /// In fr, this message translates to:
  /// **'Clients et fournisseurs : créez une fiche ici, ou directement depuis une vente ou une dépense.'**
  String get ctcNoneDescription;

  /// No description provided for @ctcNoMatch.
  ///
  /// In fr, this message translates to:
  /// **'Aucune fiche ne correspond'**
  String get ctcNoMatch;

  /// No description provided for @ctcNoMatchDescription.
  ///
  /// In fr, this message translates to:
  /// **'Essayez un autre nom, ou retirez un filtre.'**
  String get ctcNoMatchDescription;

  /// No description provided for @ctcFoundInSales.
  ///
  /// In fr, this message translates to:
  /// **'Clients trouvés dans vos ventes'**
  String get ctcFoundInSales;

  /// No description provided for @ctcFoundInSalesHelp.
  ///
  /// In fr, this message translates to:
  /// **'Ces noms ont été tapés sur des ventes. Touchez-en un pour créer sa fiche : elle reprendra ses ventes.'**
  String get ctcFoundInSalesHelp;

  /// No description provided for @ctcSalesCount.
  ///
  /// In fr, this message translates to:
  /// **'Ventes : {count}'**
  String ctcSalesCount(int count);

  /// No description provided for @ctcSalesAndDue.
  ///
  /// In fr, this message translates to:
  /// **'Ventes : {count}. Reste dû : {amount}'**
  String ctcSalesAndDue(int count, String amount);

  /// No description provided for @ctcArchive.
  ///
  /// In fr, this message translates to:
  /// **'Archiver'**
  String get ctcArchive;

  /// No description provided for @ctcRestore.
  ///
  /// In fr, this message translates to:
  /// **'Rétablir'**
  String get ctcRestore;

  /// No description provided for @ctcMerge.
  ///
  /// In fr, this message translates to:
  /// **'Fusionner avec une autre fiche'**
  String get ctcMerge;

  /// No description provided for @ctcMergePick.
  ///
  /// In fr, this message translates to:
  /// **'Quelle fiche fondre dans « {name} » ?'**
  String ctcMergePick(String name);

  /// No description provided for @ctcMergeConfirm.
  ///
  /// In fr, this message translates to:
  /// **'Les ventes et dépenses de « {absorbed} » passeront à « {kept} », puis « {absorbed} » disparaîtra. C’est définitif.'**
  String ctcMergeConfirm(String absorbed, String kept);

  /// No description provided for @ctcDelete.
  ///
  /// In fr, this message translates to:
  /// **'Effacer la fiche'**
  String get ctcDelete;

  /// No description provided for @ctcDeleteConfirm.
  ///
  /// In fr, this message translates to:
  /// **'Effacer la fiche « {name} » ?'**
  String ctcDeleteConfirm(String name);

  /// No description provided for @ctcDeleteLinked.
  ///
  /// In fr, this message translates to:
  /// **'Cette fiche est rattachée à des ventes ou des dépenses : elle ne s’efface pas. Archivez-la.'**
  String get ctcDeleteLinked;

  /// No description provided for @ctcAsCustomer.
  ///
  /// In fr, this message translates to:
  /// **'Comme client'**
  String get ctcAsCustomer;

  /// No description provided for @ctcAsSupplier.
  ///
  /// In fr, this message translates to:
  /// **'Comme fournisseur'**
  String get ctcAsSupplier;

  /// No description provided for @ctcNoSales.
  ///
  /// In fr, this message translates to:
  /// **'Aucune vente rattachée à cette fiche.'**
  String get ctcNoSales;

  /// No description provided for @ctcNoExpenses.
  ///
  /// In fr, this message translates to:
  /// **'Aucune dépense rattachée à cette fiche.'**
  String get ctcNoExpenses;

  /// No description provided for @ctcSalesHistory.
  ///
  /// In fr, this message translates to:
  /// **'Ventes'**
  String get ctcSalesHistory;

  /// No description provided for @ctcOutstanding.
  ///
  /// In fr, this message translates to:
  /// **'Reste dû'**
  String get ctcOutstanding;

  /// No description provided for @ctcTotalBought.
  ///
  /// In fr, this message translates to:
  /// **'Total acheté'**
  String get ctcTotalBought;

  /// No description provided for @ctcLastSale.
  ///
  /// In fr, this message translates to:
  /// **'Dernier achat'**
  String get ctcLastSale;

  /// No description provided for @ctcAverageTrayPrice.
  ///
  /// In fr, this message translates to:
  /// **'Prix moyen de l’alvéole'**
  String get ctcAverageTrayPrice;

  /// No description provided for @ctcAveragePricePer.
  ///
  /// In fr, this message translates to:
  /// **'Prix moyen par {unit}'**
  String ctcAveragePricePer(String unit);

  /// No description provided for @ctcLastPricePer.
  ///
  /// In fr, this message translates to:
  /// **'Dernier prix par {unit}'**
  String ctcLastPricePer(String unit);

  /// No description provided for @navContactCard.
  ///
  /// In fr, this message translates to:
  /// **'Fiche'**
  String get navContactCard;

  /// No description provided for @remindAction.
  ///
  /// In fr, this message translates to:
  /// **'Relancer'**
  String get remindAction;

  /// No description provided for @remindPreparing.
  ///
  /// In fr, this message translates to:
  /// **'Préparation…'**
  String get remindPreparing;

  /// No description provided for @remindNoPhone.
  ///
  /// In fr, this message translates to:
  /// **'Ajoutez un numéro à la fiche pour relancer ce client.'**
  String get remindNoPhone;

  /// No description provided for @remindNothingDue.
  ///
  /// In fr, this message translates to:
  /// **'Ce client ne doit rien dans vos fermes.'**
  String get remindNothingDue;

  /// No description provided for @remindChooseChannel.
  ///
  /// In fr, this message translates to:
  /// **'Relancer par'**
  String get remindChooseChannel;

  /// No description provided for @remindWhatsapp.
  ///
  /// In fr, this message translates to:
  /// **'WhatsApp'**
  String get remindWhatsapp;

  /// No description provided for @remindSms.
  ///
  /// In fr, this message translates to:
  /// **'SMS'**
  String get remindSms;

  /// No description provided for @remindRecentWarning.
  ///
  /// In fr, this message translates to:
  /// **'{name} a déjà été relancé il y a moins de 24 heures. Relancer quand même ?'**
  String remindRecentWarning(String name);

  /// No description provided for @remindAnyway.
  ///
  /// In fr, this message translates to:
  /// **'Relancer quand même'**
  String get remindAnyway;

  /// No description provided for @remindFailed.
  ///
  /// In fr, this message translates to:
  /// **'La relance n’a pas pu être notée. Rien n’a été ouvert.'**
  String get remindFailed;

  /// No description provided for @remindOpenFailed.
  ///
  /// In fr, this message translates to:
  /// **'La relance est notée, mais l’application de messagerie ne s’est pas ouverte.'**
  String get remindOpenFailed;

  /// No description provided for @remindGreeting.
  ///
  /// In fr, this message translates to:
  /// **'Bonjour {name},'**
  String remindGreeting(String name);

  /// No description provided for @remindIntro.
  ///
  /// In fr, this message translates to:
  /// **'Sauf erreur de notre part, il reste à régler :'**
  String get remindIntro;

  /// No description provided for @remindLine.
  ///
  /// In fr, this message translates to:
  /// **'{date}, {farm} : {amount}'**
  String remindLine(String date, String farm, String amount);

  /// No description provided for @remindTotal.
  ///
  /// In fr, this message translates to:
  /// **'Total : {amount}'**
  String remindTotal(String amount);

  /// No description provided for @remindClosing.
  ///
  /// In fr, this message translates to:
  /// **'Merci de nous dire quand vous pourrez régler.'**
  String get remindClosing;

  /// No description provided for @remindWhenToday.
  ///
  /// In fr, this message translates to:
  /// **'aujourd’hui'**
  String get remindWhenToday;

  /// No description provided for @remindWhenYesterday.
  ///
  /// In fr, this message translates to:
  /// **'hier'**
  String get remindWhenYesterday;

  /// No description provided for @remindWhenDays.
  ///
  /// In fr, this message translates to:
  /// **'il y a {count} jours'**
  String remindWhenDays(int count);

  /// No description provided for @remindLast.
  ///
  /// In fr, this message translates to:
  /// **'Relancé {when}'**
  String remindLast(String when);

  /// No description provided for @remindLastBy.
  ///
  /// In fr, this message translates to:
  /// **'Relancé {when} par {author}'**
  String remindLastBy(String when, String author);

  /// No description provided for @waSection.
  ///
  /// In fr, this message translates to:
  /// **'Saisir par WhatsApp'**
  String get waSection;

  /// No description provided for @waNotOpen.
  ///
  /// In fr, this message translates to:
  /// **'La saisie par WhatsApp n’est pas encore ouverte.'**
  String get waNotOpen;

  /// No description provided for @waUnreadable.
  ///
  /// In fr, this message translates to:
  /// **'Impossible de savoir si un numéro est relié. Réessayez plus tard.'**
  String get waUnreadable;

  /// No description provided for @waExplain.
  ///
  /// In fr, this message translates to:
  /// **'Reliez votre numéro WhatsApp pour saisir la collecte, la mortalité ou la sortie d’aliment en écrivant à Wousson, sans ouvrir l’application.'**
  String get waExplain;

  /// No description provided for @waLink.
  ///
  /// In fr, this message translates to:
  /// **'Relier mon WhatsApp'**
  String get waLink;

  /// No description provided for @waCodeShown.
  ///
  /// In fr, this message translates to:
  /// **'Votre code : {code}'**
  String waCodeShown(String code);

  /// No description provided for @waCodeHelp.
  ///
  /// In fr, this message translates to:
  /// **'Envoyez « WOUSSON » suivi du code depuis le WhatsApp à relier, dans les 15 minutes. Le bouton l’écrit pour vous.'**
  String get waCodeHelp;

  /// No description provided for @waOpen.
  ///
  /// In fr, this message translates to:
  /// **'Ouvrir WhatsApp'**
  String get waOpen;

  /// No description provided for @waLinkedCheck.
  ///
  /// In fr, this message translates to:
  /// **'J’ai envoyé le code'**
  String get waLinkedCheck;

  /// No description provided for @waLinkedTo.
  ///
  /// In fr, this message translates to:
  /// **'Relié au {phone}'**
  String waLinkedTo(String phone);

  /// No description provided for @waLinkedHelp.
  ///
  /// In fr, this message translates to:
  /// **'Écrivez à Wousson sur WhatsApp pour saisir la collecte, la mortalité ou la sortie d’aliment. Chaque saisie se confirme avant d’être enregistrée.'**
  String get waLinkedHelp;

  /// No description provided for @waUnlink.
  ///
  /// In fr, this message translates to:
  /// **'Délier ce numéro'**
  String get waUnlink;

  /// No description provided for @waFailed.
  ///
  /// In fr, this message translates to:
  /// **'L’opération n’a pas abouti.'**
  String get waFailed;

  /// No description provided for @navWhatsapp.
  ///
  /// In fr, this message translates to:
  /// **'WhatsApp'**
  String get navWhatsapp;

  /// No description provided for @waDeskLoading.
  ///
  /// In fr, this message translates to:
  /// **'Chargement des conversations'**
  String get waDeskLoading;

  /// No description provided for @waDeskUnavailableTitle.
  ///
  /// In fr, this message translates to:
  /// **'Conversations indisponibles'**
  String get waDeskUnavailableTitle;

  /// No description provided for @waDeskUnavailable.
  ///
  /// In fr, this message translates to:
  /// **'Les conversations WhatsApp n’ont pas pu être lues. Vérifiez votre connexion, puis réessayez.'**
  String get waDeskUnavailable;

  /// No description provided for @waDeskEmptyTitle.
  ///
  /// In fr, this message translates to:
  /// **'Aucune conversation'**
  String get waDeskEmptyTitle;

  /// No description provided for @waDeskEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Les messages reçus par l’assistant WhatsApp apparaîtront ici.'**
  String get waDeskEmpty;

  /// No description provided for @waDeskStatusToHandle.
  ///
  /// In fr, this message translates to:
  /// **'À traiter'**
  String get waDeskStatusToHandle;

  /// No description provided for @waDeskStatusAuto.
  ///
  /// In fr, this message translates to:
  /// **'Assistant'**
  String get waDeskStatusAuto;

  /// No description provided for @waDeskStatusClosed.
  ///
  /// In fr, this message translates to:
  /// **'Close'**
  String get waDeskStatusClosed;

  /// No description provided for @waDeskLinked.
  ///
  /// In fr, this message translates to:
  /// **'Compte relié'**
  String get waDeskLinked;

  /// No description provided for @waDeskUnmatched.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, one{{count} message non compris} other{{count} messages non compris}}'**
  String waDeskUnmatched(int count);

  /// No description provided for @waDeskMessagesLoading.
  ///
  /// In fr, this message translates to:
  /// **'Chargement des échanges'**
  String get waDeskMessagesLoading;

  /// No description provided for @waDeskMessagesUnavailableTitle.
  ///
  /// In fr, this message translates to:
  /// **'Échanges indisponibles'**
  String get waDeskMessagesUnavailableTitle;

  /// No description provided for @waDeskMessagesUnavailable.
  ///
  /// In fr, this message translates to:
  /// **'Les échanges n’ont pas pu être lus. Vérifiez votre connexion, puis réessayez.'**
  String get waDeskMessagesUnavailable;

  /// No description provided for @waDeskMessagesEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Aucun échange dans cette conversation.'**
  String get waDeskMessagesEmpty;

  /// No description provided for @waDeskNotFoundTitle.
  ///
  /// In fr, this message translates to:
  /// **'Conversation introuvable'**
  String get waDeskNotFoundTitle;

  /// No description provided for @waDeskNotFound.
  ///
  /// In fr, this message translates to:
  /// **'Elle a pu être effacée : rien ne se garde au-delà de 90 jours.'**
  String get waDeskNotFound;

  /// No description provided for @waDeskSourceUser.
  ///
  /// In fr, this message translates to:
  /// **'Interlocuteur'**
  String get waDeskSourceUser;

  /// No description provided for @waDeskSourceBot.
  ///
  /// In fr, this message translates to:
  /// **'Assistant'**
  String get waDeskSourceBot;

  /// No description provided for @waDeskSourceAdmin.
  ///
  /// In fr, this message translates to:
  /// **'Équipe Wousson'**
  String get waDeskSourceAdmin;

  /// No description provided for @waDeskNotUnderstood.
  ///
  /// In fr, this message translates to:
  /// **'Non compris'**
  String get waDeskNotUnderstood;

  /// No description provided for @waDeskClose.
  ///
  /// In fr, this message translates to:
  /// **'Clore'**
  String get waDeskClose;

  /// No description provided for @waDeskCloseFailed.
  ///
  /// In fr, this message translates to:
  /// **'La conversation n’a pas pu être close.'**
  String get waDeskCloseFailed;

  /// No description provided for @waDeskReplyLabel.
  ///
  /// In fr, this message translates to:
  /// **'Votre réponse'**
  String get waDeskReplyLabel;

  /// No description provided for @waDeskSend.
  ///
  /// In fr, this message translates to:
  /// **'Envoyer'**
  String get waDeskSend;

  /// No description provided for @waDeskWindowClosed.
  ///
  /// In fr, this message translates to:
  /// **'Fenêtre fermée : le dernier message date de plus de 24 heures. Répondez par e-mail.'**
  String get waDeskWindowClosed;

  /// No description provided for @waDeskReplyFailed.
  ///
  /// In fr, this message translates to:
  /// **'La réponse n’a pas pu être envoyée.'**
  String get waDeskReplyFailed;

  /// No description provided for @waDeskReplyForbidden.
  ///
  /// In fr, this message translates to:
  /// **'Réservé à l’équipe Wousson.'**
  String get waDeskReplyForbidden;

  /// No description provided for @waDeskReplySendFailed.
  ///
  /// In fr, this message translates to:
  /// **'WhatsApp n’a pas accepté le message. Réessayez dans un instant.'**
  String get waDeskReplySendFailed;

  /// No description provided for @expExport.
  ///
  /// In fr, this message translates to:
  /// **'Exporter'**
  String get expExport;

  /// No description provided for @expMonthlyReportPdf.
  ///
  /// In fr, this message translates to:
  /// **'Bilan du mois (PDF)'**
  String get expMonthlyReportPdf;

  /// No description provided for @expMonthCsv.
  ///
  /// In fr, this message translates to:
  /// **'Écritures du mois (CSV)'**
  String get expMonthCsv;

  /// No description provided for @expYearCsv.
  ///
  /// In fr, this message translates to:
  /// **'Écritures de {year} (CSV)'**
  String expYearCsv(int year);

  /// No description provided for @expFailed.
  ///
  /// In fr, this message translates to:
  /// **'L’export n’a pas pu être préparé.'**
  String get expFailed;

  /// No description provided for @expStatement.
  ///
  /// In fr, this message translates to:
  /// **'Relevé de compte'**
  String get expStatement;

  /// No description provided for @expStatementAsOf.
  ///
  /// In fr, this message translates to:
  /// **'Au {date}'**
  String expStatementAsOf(String date);

  /// No description provided for @expStatementHeading.
  ///
  /// In fr, this message translates to:
  /// **'RELEVÉ DE COMPTE'**
  String get expStatementHeading;

  /// No description provided for @expStatementSales.
  ///
  /// In fr, this message translates to:
  /// **'Ventes non soldées'**
  String get expStatementSales;

  /// No description provided for @expStatementFile.
  ///
  /// In fr, this message translates to:
  /// **'releve'**
  String get expStatementFile;

  /// No description provided for @expMonthlyReportHeading.
  ///
  /// In fr, this message translates to:
  /// **'BILAN MENSUEL'**
  String get expMonthlyReportHeading;

  /// No description provided for @expMonthlyReportFile.
  ///
  /// In fr, this message translates to:
  /// **'bilan'**
  String get expMonthlyReportFile;

  /// No description provided for @expLedgerFile.
  ///
  /// In fr, this message translates to:
  /// **'ecritures'**
  String get expLedgerFile;

  /// No description provided for @expProvisional.
  ///
  /// In fr, this message translates to:
  /// **'Mois non clôturé, chiffres provisoires.'**
  String get expProvisional;

  /// No description provided for @expMonthFigures.
  ///
  /// In fr, this message translates to:
  /// **'Chiffres du mois'**
  String get expMonthFigures;

  /// No description provided for @expNotAvailable.
  ///
  /// In fr, this message translates to:
  /// **'Non disponible'**
  String get expNotAvailable;

  /// No description provided for @expTotal.
  ///
  /// In fr, this message translates to:
  /// **'Total'**
  String get expTotal;

  /// No description provided for @expKindSale.
  ///
  /// In fr, this message translates to:
  /// **'Vente'**
  String get expKindSale;

  /// No description provided for @expKindPayment.
  ///
  /// In fr, this message translates to:
  /// **'Encaissement'**
  String get expKindPayment;

  /// No description provided for @expKindExpense.
  ///
  /// In fr, this message translates to:
  /// **'Dépense'**
  String get expKindExpense;

  /// No description provided for @expColType.
  ///
  /// In fr, this message translates to:
  /// **'Type'**
  String get expColType;

  /// No description provided for @expColDate.
  ///
  /// In fr, this message translates to:
  /// **'Date'**
  String get expColDate;

  /// No description provided for @expColFarm.
  ///
  /// In fr, this message translates to:
  /// **'Ferme'**
  String get expColFarm;

  /// No description provided for @expColCategory.
  ///
  /// In fr, this message translates to:
  /// **'Catégorie'**
  String get expColCategory;

  /// No description provided for @expColDescription.
  ///
  /// In fr, this message translates to:
  /// **'Désignation'**
  String get expColDescription;

  /// No description provided for @expColParty.
  ///
  /// In fr, this message translates to:
  /// **'Client ou fournisseur'**
  String get expColParty;

  /// No description provided for @expColQuantity.
  ///
  /// In fr, this message translates to:
  /// **'Quantité'**
  String get expColQuantity;

  /// No description provided for @expColUnit.
  ///
  /// In fr, this message translates to:
  /// **'Unité'**
  String get expColUnit;

  /// No description provided for @expColUnitPrice.
  ///
  /// In fr, this message translates to:
  /// **'Prix unitaire'**
  String get expColUnitPrice;

  /// No description provided for @expColAmount.
  ///
  /// In fr, this message translates to:
  /// **'Montant'**
  String get expColAmount;

  /// No description provided for @expColCurrency.
  ///
  /// In fr, this message translates to:
  /// **'Devise'**
  String get expColCurrency;

  /// No description provided for @expColStatus.
  ///
  /// In fr, this message translates to:
  /// **'Statut'**
  String get expColStatus;

  /// No description provided for @expColDocument.
  ///
  /// In fr, this message translates to:
  /// **'N° de pièce'**
  String get expColDocument;

  /// No description provided for @expColMethod.
  ///
  /// In fr, this message translates to:
  /// **'Mode de règlement'**
  String get expColMethod;

  /// No description provided for @billPayPrice.
  ///
  /// In fr, this message translates to:
  /// **'Payer {price}'**
  String billPayPrice(String price);

  /// No description provided for @billOpenFailed.
  ///
  /// In fr, this message translates to:
  /// **'Le paiement n’a pas pu s’ouvrir. Réessayez dans un instant.'**
  String get billOpenFailed;

  /// No description provided for @billPaymentLine.
  ///
  /// In fr, this message translates to:
  /// **'{formula}, le {date}'**
  String billPaymentLine(String date, String formula);

  /// No description provided for @billFormulaMonthly.
  ///
  /// In fr, this message translates to:
  /// **'Mensuelle'**
  String get billFormulaMonthly;

  /// No description provided for @billFormulaYearly.
  ///
  /// In fr, this message translates to:
  /// **'Annuelle'**
  String get billFormulaYearly;

  /// No description provided for @subBannerLockedPayOnline.
  ///
  /// In fr, this message translates to:
  /// **'Vos données restent consultables. Réglez votre abonnement pour reprendre la saisie.'**
  String get subBannerLockedPayOnline;

  /// No description provided for @finExpContactNotLinked.
  ///
  /// In fr, this message translates to:
  /// **'Dépense enregistrée. Elle n’a pas pu être rattachée à la fiche du fournisseur : reprenez-la depuis la liste des dépenses.'**
  String get finExpContactNotLinked;

  /// No description provided for @billTrial.
  ///
  /// In fr, this message translates to:
  /// **'Essai'**
  String get billTrial;

  /// No description provided for @dateInFutureRefused.
  ///
  /// In fr, this message translates to:
  /// **'Une date future n’est pas acceptée.'**
  String get dateInFutureRefused;

  /// No description provided for @invNoEntryYet.
  ///
  /// In fr, this message translates to:
  /// **'Aucune entrée'**
  String get invNoEntryYet;

  /// No description provided for @lsNoteHintCulling.
  ///
  /// In fr, this message translates to:
  /// **'Acheteur, motif de la réforme.'**
  String get lsNoteHintCulling;

  /// No description provided for @lsNoteHintOther.
  ///
  /// In fr, this message translates to:
  /// **'Observations.'**
  String get lsNoteHintOther;

  /// No description provided for @remindNothingDueYet.
  ///
  /// In fr, this message translates to:
  /// **'Rien à relancer : ce client ne doit rien.'**
  String get remindNothingDueYet;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'fr'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'fr':
      return AppLocalizationsFr();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
