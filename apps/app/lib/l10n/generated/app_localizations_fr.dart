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
  String get settingsTabBilling => 'Facturation';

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
  String get signInByInvitation =>
      'L’accès à Wousson se fait par invitation. Contactez le responsable de votre ferme.';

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
}
