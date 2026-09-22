// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get settingsTabLanguage => 'Language';

  @override
  String get languageTitle => 'App language';

  @override
  String get languageNotSaved =>
      'The language changed on this device, but your account did not save it. Check your connection, then choose it again.';

  @override
  String get languageMenuTooltip => 'Change language';

  @override
  String get settingsTabProfile => 'My profile';

  @override
  String get settingsTabSecurity => 'Security';

  @override
  String get settingsTabNotifications => 'Notifications';

  @override
  String get settingsTabOperations => 'Farm settings';

  @override
  String get settingsTabBilling => 'Billing';

  @override
  String get emailLabel => 'Email address';

  @override
  String get emailRequired => 'Enter your email address.';

  @override
  String get emailInvalid => 'This address does not look valid.';

  @override
  String get passwordLabel => 'Password';

  @override
  String get passwordRequired => 'Enter your password.';

  @override
  String get passwordShow => 'Show';

  @override
  String get passwordHide => 'Hide';

  @override
  String get cancel => 'Cancel';

  @override
  String get serverUnreachable =>
      'Server unreachable. Check your connection and try again.';

  @override
  String get signInButton => 'Sign in';

  @override
  String get signInRejected => 'Incorrect email address or password.';

  @override
  String signInFailed(String reason) {
    return 'Unable to sign in. $reason';
  }

  @override
  String get signInLinkUnusable => 'Link cannot be used';

  @override
  String get signInForgotPassword => 'Forgot your password?';

  @override
  String get signInByInvitation =>
      'Access to Wousson is by invitation only. Contact your farm’s supervisor.';

  @override
  String get resetTitle => 'Forgot password';

  @override
  String get resetIntro =>
      'Enter your account’s email address. You will receive a link to choose a new password.';

  @override
  String get resetSend => 'Send the link';

  @override
  String get resetSentTitle => 'Check your email';

  @override
  String resetSentMessage(String email) {
    return 'If an account exists for $email, a link has just been sent to it. It expires after one hour.';
  }

  @override
  String get resetSentDelay =>
      'The email may take a few minutes to arrive, and may end up in your spam folder.';

  @override
  String get resetDone => 'Done';
}
