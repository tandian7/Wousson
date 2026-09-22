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
  /// **'Facturation'**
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

  /// No description provided for @signInByInvitation.
  ///
  /// In fr, this message translates to:
  /// **'L’accès à Wousson se fait par invitation. Contactez le responsable de votre ferme.'**
  String get signInByInvitation;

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
