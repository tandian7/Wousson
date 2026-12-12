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
  String get settingsTabBilling => 'Subscription';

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

  @override
  String get navAccount => 'Account';

  @override
  String get navCollection => 'Collection';

  @override
  String get navStock => 'Stock';

  @override
  String get navSales => 'Sales';

  @override
  String get navExpenses => 'Expenses';

  @override
  String get navFlock => 'Flock';

  @override
  String get navFinances => 'Finances';

  @override
  String get navFarm => 'Farm';

  @override
  String get navOrganisation => 'Organisation';

  @override
  String get navHome => 'Home';

  @override
  String get navFeedStock => 'Feed stock';

  @override
  String get navMoney => 'Money';

  @override
  String homeLayingRateOn(String day) {
    return 'Laying rate, $day';
  }

  @override
  String get homeNoLayingYet => 'No collection over the last seven days.';

  @override
  String get homeEggsToday => 'Eggs today';

  @override
  String homeTraysAndUnits(String trays, String units) {
    return '$trays trays and $units eggs';
  }

  @override
  String homeLayersAndChicks(String layers, String chicks) {
    return '$layers layers, $chicks chicks';
  }

  @override
  String get homeToWatch => 'Keep an eye on';

  @override
  String get homeNothingToWatch => 'Nothing to report for now.';

  @override
  String get homeSeeAlerts => 'All alerts';

  @override
  String get homeUnreadable => 'Could not be read';

  @override
  String get feedStockEmpty => 'No feed is declared for this farm.';

  @override
  String get feedStockNoRation => 'No ration declared: autonomy not calculated';

  @override
  String get moneyCostPerTray => 'Cost of a tray';

  @override
  String get moneyCostPerTrayHint =>
      'Layer and shared expenses for the period, divided by the trays produced.';

  @override
  String get navProduction => 'Production';

  @override
  String get navCustomers => 'Customers';

  @override
  String get navCustomer => 'Customer';

  @override
  String get navFarms => 'Farms';

  @override
  String get navSupport => 'Support';

  @override
  String get navPayment => 'Payment';

  @override
  String get navSettings => 'Settings';

  @override
  String get navHelpCentre => 'Help centre';

  @override
  String get navUserGuide => 'User guide';

  @override
  String get navAboutWousson => 'About Wousson';

  @override
  String get navContact => 'Contact';

  @override
  String get navLegalNotice => 'Legal notice';

  @override
  String get navPrivacy => 'Privacy';

  @override
  String get navTermsShort => 'Terms of use';

  @override
  String get navLivestock => 'Livestock';

  @override
  String get navArrivals => 'Arrivals';

  @override
  String get navMovements => 'Movements';

  @override
  String get navLaying => 'Laying';

  @override
  String get navCollections => 'Collections';

  @override
  String get navHistory => 'History';

  @override
  String get navDeaths => 'Deaths';

  @override
  String get navMortality => 'Mortality';

  @override
  String get navOverview => 'Overview';

  @override
  String get navReceivables => 'Receivables';

  @override
  String get navMargins => 'Margins';

  @override
  String get navMonthlyReport => 'Monthly report';

  @override
  String get navUsers => 'Users';

  @override
  String get navPlatform => 'Platform';

  @override
  String get navSubscription => 'Subscription';

  @override
  String get navAlerts => 'Alerts';

  @override
  String get navMyProfile => 'My profile';

  @override
  String get navHelpAndSupport => 'Help and support';

  @override
  String get navPrivacyPolicy => 'Privacy policy';

  @override
  String get navTermsOfUse => 'Terms of use';

  @override
  String get navSignOut => 'Sign out';

  @override
  String get navSignOutFailed => 'Signing out failed.';

  @override
  String get navExpandMenu => 'Expand the menu';

  @override
  String get navCollapseMenu => 'Collapse the menu';

  @override
  String get navContactWousson => 'Contact Wousson';

  @override
  String get commonRetry => 'Try again';

  @override
  String get commonLoading => 'Loading';

  @override
  String get commonClose => 'Close';

  @override
  String get commonDecrease => 'Decrease';

  @override
  String get commonIncrease => 'Increase';

  @override
  String commonCounterAtMost(int maximum) {
    return 'Brought down to $maximum, the most allowed here.';
  }

  @override
  String commonCounterAtLeast(int minimum) {
    return 'Brought up to $minimum, the least allowed here.';
  }

  @override
  String commonPercent(int value) {
    return '$value%';
  }

  @override
  String get commonSignOut => 'Sign out';

  @override
  String get routerUnknownTitle => 'Unknown address';

  @override
  String get routerUnknownDescription =>
      'This address does not match any Wousson page. The link may be incomplete.';

  @override
  String get routerUnknownAction => 'Go to sign in';

  @override
  String get routerNoAccessTitle => 'No access';

  @override
  String get routerNoAccessDescription =>
      'Your account exists but is not attached to any active farm. Contact your organisation’s supervisor.';

  @override
  String get errorOfflineTitle => 'Server unreachable';

  @override
  String get errorOfflineDescription =>
      'The app needs the network to save. Check your connection, then try again without leaving this screen.';

  @override
  String get errorTechnicalDetail => 'Technical details';

  @override
  String errorServiceNoResponse(String action) {
    return '$action The service did not respond.';
  }

  @override
  String errorFileNotProcessed(String action) {
    return '$action The file could not be processed.';
  }

  @override
  String errorNetwork(String action) {
    return '$action The server cannot be reached. Check your connection, then try again.';
  }

  @override
  String errorUnexpected(String action) {
    return '$action Try again; if it happens again, report it to Wousson.';
  }

  @override
  String get errorForbidden => 'You are not allowed to perform this action.';

  @override
  String errorConflict(String action) {
    return '$action This record already exists.';
  }

  @override
  String errorMissing(String action) {
    return '$action The item does not exist, or it is still linked to something else.';
  }

  @override
  String errorValidation(String action) {
    return '$action One of the values entered is not valid.';
  }

  @override
  String errorBusinessRule(String action) {
    return '$action A business rule does not allow it.';
  }

  @override
  String get siteLinkNotOpened => 'Page not opened';

  @override
  String get siteNotConfigured =>
      'The Wousson website address is not configured in this installation. Tell your organisation’s supervisor.';

  @override
  String siteBrowserNotOpenedAt(String address) {
    return 'The browser did not open. The page is still available at $address';
  }

  @override
  String get siteBrowserNotOpened => 'The browser did not open. Try again.';

  @override
  String get unitTray => 'Tray';

  @override
  String get unitTrayPlural => 'Trays';

  @override
  String get unitPiece => 'Unit';

  @override
  String get unitPiecePlural => 'Units';

  @override
  String get unitHen => 'Hen';

  @override
  String get unitHenPlural => 'Hens';

  @override
  String get unitBag => 'Bag';

  @override
  String get unitBagPlural => 'Bags';

  @override
  String get unitKilogram => 'Kilogram (kg)';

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
  String get unitFieldLabel => 'Unit';

  @override
  String get authLinkExpired =>
      'This link has expired or has already been used. Request a new one below.';

  @override
  String get authLinkInvalid =>
      'This link is no longer valid. Request a new one below.';

  @override
  String get authLinkUnusable =>
      'This link could not be used. Request a new one below.';

  @override
  String get authSignInFailedAction => 'Sign-in failed.';

  @override
  String get authRequestNotSentAction => 'The request could not be sent.';

  @override
  String get authTooManyRequests =>
      'Too many requests in a short time. Try again in an hour.';

  @override
  String get authAddressInvalid => 'This address does not look valid.';

  @override
  String get authRequestNotSentLater =>
      'The request could not be sent. Try again in a moment.';

  @override
  String get authPasswordRefused =>
      'This password is not accepted. Choose another one.';

  @override
  String get authPasswordNotChanged =>
      'The password could not be changed. Try again.';

  @override
  String get authPasswordNotChangedAction =>
      'The password could not be changed.';

  @override
  String get authEmailInvalid => 'This is not a valid email address.';

  @override
  String get authEmailSame => 'This is already your sign-in address.';

  @override
  String get authEmailTaken =>
      'This address is already used by another account.';

  @override
  String get authTooManyEmails =>
      'Too many emails sent in a short time. Try again in an hour.';

  @override
  String get authTooManyAttempts =>
      'Too many attempts in a short time. Try again in a moment.';

  @override
  String get authSessionExpired =>
      'Your session has expired. Sign in again, then start over.';

  @override
  String get authRequestNotSent => 'The request could not be sent. Try again.';

  @override
  String get authChangeNotConfirmedAction =>
      'The change could not be confirmed.';

  @override
  String get authChangeNotConfirmed =>
      'The change could not be confirmed. Try again.';

  @override
  String get commonContinue => 'Continue';

  @override
  String get commonSave => 'Save';

  @override
  String get commonConfirm => 'Confirm';

  @override
  String get authBackToSignIn => 'Back to sign in';

  @override
  String get authInvalidLinkTitle => 'Invalid link';

  @override
  String get emailChangeConfirming => 'Confirming';

  @override
  String get emailChangeDoneTitle => 'Sign-in address changed';

  @override
  String get emailChangeDoneNoEmail =>
      'Your account now uses your new address. Your data, your role and your access are unchanged.';

  @override
  String emailChangeDoneWithEmail(String email) {
    return 'You now sign in with $email. Your data, your role and your access are unchanged.';
  }

  @override
  String get emailChangeHalfTitle => 'One more link to open';

  @override
  String get emailChangeHalfMessage =>
      'This half is confirmed. Your organisation requires a confirmation from both inboxes: open the second link, sent to your old address, to finish. Until then, you sign in with the old address.';

  @override
  String get emailChangeInvalidMessage =>
      'This link has expired or has already been used. Your sign-in address has not changed: make the request again from Settings, Security section.';

  @override
  String get emailChangeFailedTitle => 'Confirmation failed';

  @override
  String get emailChangeUnchanged => 'Your sign-in address has not changed.';

  @override
  String get newPasswordFailedAction =>
      'The password could not be changed. The link may have expired: request a new one.';

  @override
  String get newPasswordLinkUsed =>
      'This link has expired or has already been used. Request a new one from the sign-in screen.';

  @override
  String get newPasswordDoneTitle => 'Password changed';

  @override
  String get newPasswordDoneByToken =>
      'All of the account’s sessions have been closed. Sign in with your new password.';

  @override
  String get newPasswordDoneInSession =>
      'You can now sign in with this password.';

  @override
  String get newPasswordTitle => 'New password';

  @override
  String newPasswordHint(int count) {
    return 'Choose a password of at least $count characters.';
  }

  @override
  String newPasswordTooShort(int count) {
    return 'At least $count characters.';
  }

  @override
  String get newPasswordMismatch => 'The two entries do not match.';

  @override
  String get commonSaveChanges => 'Save changes';

  @override
  String get commonSaveFailedAction => 'Saving failed.';

  @override
  String get commonSaveFailedCheckNetwork =>
      'Saving failed. Check your connection, then try again.';

  @override
  String get commonOperationFailedAction => 'The operation failed.';

  @override
  String get commonOperationFailedCheckNetwork =>
      'The operation failed. Check your connection, then try again.';

  @override
  String get commonNotProvided => 'Not provided';

  @override
  String get commonLastName => 'Last name';

  @override
  String get commonFirstName => 'First name';

  @override
  String get commonPhone => 'Phone';

  @override
  String get commonSignOutFailedAction => 'Signing out failed.';

  @override
  String get roleFarmManager => 'Supervisor';

  @override
  String get roleFarmOperator => 'Farm manager';

  @override
  String get roleNone => 'No role';

  @override
  String get passwordCurrent => 'Current password';

  @override
  String get passwordCurrentWrong => 'Current password is incorrect.';

  @override
  String get passwordCurrentMismatch => 'The current password does not match.';

  @override
  String get passwordNew => 'New password';

  @override
  String get passwordChanged => 'Password changed.';

  @override
  String get passwordChange => 'Change password';

  @override
  String get passwordMinEight => 'At least eight characters.';

  @override
  String get passwordConfirmNew => 'Confirm the new password';

  @override
  String get passwordEntriesDiffer => 'The two entries differ.';

  @override
  String get passwordChangedOthersSignedOut =>
      'Your password has been changed and your other devices have been signed out. You stay signed in here.';

  @override
  String get emailNewSignIn => 'New sign-in address';

  @override
  String get emailNew => 'New address';

  @override
  String get emailChange => 'Change address';

  @override
  String get emailChangeSection => 'Change sign-in address';

  @override
  String get emailConfirmationHint =>
      'A confirmation message will be sent there. The old address stays valid until then.';

  @override
  String emailConfirmationSentUntilOpened(String email) {
    return 'A confirmation message has been sent to $email. Your current address stays valid until you open it.';
  }

  @override
  String emailConfirmationSentOpenLink(String email) {
    return 'A confirmation message has been sent to $email. Open its link to finish. Until then, you sign in with your current address.';
  }

  @override
  String get emailPendingTitle => 'Address change pending';

  @override
  String emailPendingMessage(String pending, String current) {
    return 'Open the confirmation link sent to $pending. Until it is opened, sign in with $current.';
  }

  @override
  String get emailYourCurrentAddress => 'your current address';

  @override
  String get accountSettingsTitle => 'Account settings';

  @override
  String get accountSegmentPassword => 'Password';

  @override
  String get accountSegmentAddress => 'Address';

  @override
  String get profileTitle => 'Profile';

  @override
  String get profileContactDetails => 'Contact details';

  @override
  String get profileSignInAddress => 'Sign-in address';

  @override
  String get profileSaved => 'Your details have been saved.';

  @override
  String get profilePhotoTooHeavy => 'Image too large. Two megabytes at most.';

  @override
  String get profilePhotoFormat => 'Format not accepted. JPEG, PNG or WebP.';

  @override
  String get profilePhotoFailedAction => 'The photo could not be saved.';

  @override
  String get profilePhotoAdd => 'Add a photo';

  @override
  String get profilePhotoChange => 'Change';

  @override
  String get profilePhotoRemove => 'Remove the photo';

  @override
  String get profileLoading => 'Loading your profile';

  @override
  String get profileUnavailableTitle => 'Profile unavailable';

  @override
  String get profileUnavailableDescription =>
      'Your details could not be loaded.';

  @override
  String get profileSectionMore => 'More features';

  @override
  String get profileSectionHelp => 'Help';

  @override
  String get profileSectionLegal => 'Legal';

  @override
  String get profileNoName => 'No name';

  @override
  String get profileWoussonAdmin => 'Wousson admin';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get opsTitle => 'Farm settings';

  @override
  String get currencyGnf => 'Guinean franc (GNF)';

  @override
  String get currencyXof => 'West African CFA franc (XOF)';

  @override
  String get currencyXaf => 'Central African CFA franc (XAF)';

  @override
  String get currencyEur => 'Euro (EUR)';

  @override
  String get currencyUsd => 'US dollar (USD)';

  @override
  String get opsCurrency => 'Currency';

  @override
  String opsCurrencyLocked(String currency) {
    return 'Amounts are already recorded in $currency: the currency can no longer change. To change it, contact support.';
  }

  @override
  String get opsCurrencyUnknown =>
      'Could not check whether the currency can still change. Check your connection and reopen the settings.';

  @override
  String get opsLateDelay => 'Time before overdue';

  @override
  String get opsSaved => 'Your settings have been saved.';

  @override
  String opsDays(int days) {
    return '$days days';
  }

  @override
  String opsDaysAboutOneMonth(int days) {
    return '$days days, about a month';
  }

  @override
  String opsDaysAboutMonths(int days, int months) {
    return '$days days, about $months months';
  }

  @override
  String opsDaysAboutOneYear(int days) {
    return '$days days, about a year';
  }

  @override
  String opsDaysShort(int days) {
    return '$days d';
  }

  @override
  String get notifPrefsReadFailedAction => 'Your settings could not be read.';

  @override
  String get notifPrefSaveFailedAction => 'The setting could not be saved.';

  @override
  String get notifPrefsNoneForRole =>
      'No alert concerns your role at the moment.';

  @override
  String get billingState => 'Status';

  @override
  String get billingPay => 'Pay the subscription';

  @override
  String get billingSeeAll => 'See subscriptions';

  @override
  String get securityTitle => 'Security';

  @override
  String get farmScopeLoading => 'Resolving your scope';

  @override
  String get farmScopeUnavailableTitle => 'Scope unavailable';

  @override
  String get farmScopeUnavailableDescription =>
      'Your farms could not be determined. Without them, no business screen can be shown.';

  @override
  String get farmNoneTitle => 'No farm';

  @override
  String get farmNoneAttached =>
      'Your account is not attached to any farm. Contact your organisation’s supervisor.';

  @override
  String get farmChange => 'Change farm';

  @override
  String get farmsLoading => 'Loading farms';

  @override
  String get farmsUnavailableTitle => 'Farms unavailable';

  @override
  String get farmsUnavailableDescription =>
      'The list of farms could not be read. Check your connection, then try again.';

  @override
  String get farmsNoneDescription =>
      'Your organisation has no farm yet, or none has been assigned to you. The farm owner can open one.';

  @override
  String get farmAdd => 'Add a farm';

  @override
  String get farmAddHint =>
      'The farm opens empty. You will then record its starting flock.';

  @override
  String get farmAddName => 'Farm name';

  @override
  String get farmAddLocation => 'Location (optional)';

  @override
  String get farmAddSubmit => 'Open the farm';

  @override
  String get farmAddFailedAction => 'The farm could not be opened.';

  @override
  String farmAdded(String name) {
    return '$name is open. Now record its starting flock.';
  }

  @override
  String get farmClosed => 'Closed';

  @override
  String get farmCurrent => 'Current';

  @override
  String get notifKindInventoryLow => 'Low stock';

  @override
  String get notifKindReceivableOverdue => 'Overdue receivable';

  @override
  String get notifKindCollectionMissing => 'Collection not entered';

  @override
  String get notifChannelInApp => 'App';

  @override
  String get notifChannelEmail => 'Email';

  @override
  String get notifChannelSms => 'SMS';

  @override
  String get notifLoading => 'Loading alerts';

  @override
  String get notifUnavailableTitle => 'Alerts unavailable';

  @override
  String get notifUnavailableDescription => 'Your alerts could not be loaded.';

  @override
  String get notifEmptyTitle => 'Nothing to report';

  @override
  String get notifEmptyDescription =>
      'Wousson will warn you about stock below its threshold, an overdue receivable or a collection not entered.';

  @override
  String get notifSettings => 'Set my alerts';

  @override
  String get notifMarkOneRead => 'Mark as read';

  @override
  String get notifMarkAllRead => 'Mark all as read';

  @override
  String notifUnreadTooltip(int count) {
    return '$count unread alert(s)';
  }

  @override
  String get periodDay => 'Day';

  @override
  String get periodMonth => 'Month';

  @override
  String get periodYear => 'Year';

  @override
  String get periodToday => 'Today';

  @override
  String get periodThisMonth => 'This month';

  @override
  String get periodThisYear => 'This year';

  @override
  String get periodPrevious => 'Previous period';

  @override
  String get periodNext => 'Next period';

  @override
  String get liveOn => 'Live';

  @override
  String get liveInterrupted => 'Live paused';

  @override
  String get liveInterruptedHint =>
      'Live updates interrupted: the figures shown may be out of date. They catch up as soon as the network is back, or when you pull down.';

  @override
  String get periodFilterTitle => 'Period';

  @override
  String get periodCustom => 'Custom period';

  @override
  String get periodPick => 'Choose a specific period';

  @override
  String get periodOptions => 'Shortcuts, day, month or year';

  @override
  String get periodLastMonth => 'Last month';

  @override
  String get periodLastYear => 'Last year';

  @override
  String periodYearLabel(int year) {
    return 'Year $year';
  }

  @override
  String get filtersReset => 'Clear filters';

  @override
  String get filterCategoryTitle => 'Category';

  @override
  String get finTotalConfirmed => 'Confirmed total for the period';

  @override
  String get finTotalNone => 'Nothing confirmed';

  @override
  String get finTotalLoading => 'Computing the total…';

  @override
  String get finTotalUnavailable =>
      'Total unavailable: pull down to try again.';

  @override
  String get metricNotComputed => 'Not calculated';

  @override
  String prodTraysAndUnits(int trays, int units) {
    return '$trays trays and $units eggs';
  }

  @override
  String prodBrokenSuffix(int count) {
    return ', $count broken';
  }

  @override
  String prodEggs(String count) {
    return '$count eggs';
  }

  @override
  String prodLost(int count) {
    return '$count lost';
  }

  @override
  String get prodRecorded => 'Collection saved';

  @override
  String get prodCollectionsSubtitle => 'From newest to oldest';

  @override
  String get prodHistoryUnreadable =>
      'The history could not be read. You can still record a collection.';

  @override
  String get prodNoCollectionYet => 'No collection recorded yet.';

  @override
  String get prodOrgUnknown => 'Your organisation could not be determined.';

  @override
  String prodEggsSaved(int count) {
    return '$count eggs saved.';
  }

  @override
  String get prodAlreadyTodayNoCount =>
      'A collection has already been recorded for this farm today.';

  @override
  String get prodAlreadyThatDayNoCount =>
      'A collection has already been recorded for this farm on that day.';

  @override
  String prodAlreadyToday(int eggs) {
    return 'A collection of $eggs eggs has already been recorded for this farm today.';
  }

  @override
  String prodAlreadyThatDay(int eggs) {
    return 'A collection of $eggs eggs has already been recorded for this farm on that day.';
  }

  @override
  String get prodSaveFailedAction => 'The collection could not be saved.';

  @override
  String get prodNewCollection => 'New collection';

  @override
  String get prodTraysOf30 => 'Trays of 30 eggs';

  @override
  String get prodLooseEggs => 'Loose eggs';

  @override
  String get prodTotal => 'Total';

  @override
  String get prodBroken => 'Broken';

  @override
  String get prodNoLayers =>
      'No laying hens recorded: no laying rate. The collection is still saved.';

  @override
  String prodLayingRateOf(String rate, String layers) {
    return 'Laying rate: $rate% of $layers laying hens';
  }

  @override
  String get prodTodayCollection => 'Today’s collection';

  @override
  String prodCatchUp(String date) {
    return 'Catch-up for $date';
  }

  @override
  String get prodChange => 'Change';

  @override
  String prodMonthClosedTitle(String month) {
    return '$month is closed';
  }

  @override
  String get prodMonthClosedMessage =>
      'This month has been closed by your supervisor: no more collections can go into it. Choose another date, or tell them what was missed.';

  @override
  String get prodAlreadyTitle => 'Collection already recorded';

  @override
  String get prodOnePerDay =>
      'Only one collection per day. Choose another day, or correct this one from History if the count is wrong.';

  @override
  String get prodCorrectionFailedAction => 'The correction could not be saved.';

  @override
  String prodCorrectTitle(String date) {
    return 'Correct the collection of $date';
  }

  @override
  String prodCorrectHint(int eggs) {
    return 'Recorded at $eggs eggs. Adjust what does not match; the entry is never deleted.';
  }

  @override
  String prodNewTotal(int count) {
    return 'New total: $count eggs';
  }

  @override
  String get prodSaveCorrection => 'Save the correction';

  @override
  String get entryDelete => 'Delete';

  @override
  String get entryDeleteIrreversible =>
      'It disappears from the history and from every figure. The log keeps who deleted it and what it contained. This cannot be undone.';

  @override
  String prodDeleteQuestion(String date) {
    return 'Delete the collection of $date?';
  }

  @override
  String get prodDeleteFailedAction => 'The collection was not deleted.';

  @override
  String get prodDeleted => 'Collection deleted.';

  @override
  String lsMortalityDeleteQuestion(String date, String count) {
    return 'Delete the death record of $date ($count)?';
  }

  @override
  String get lsMortalityDeleteFailedAction =>
      'The death record was not deleted.';

  @override
  String get lsMortalityDeleted =>
      'Death record deleted: the flock size is recalculated.';

  @override
  String get lsArrivalActions => 'Arrival actions';

  @override
  String get lsArrivalEdit => 'Edit';

  @override
  String get lsArrivalCancel => 'Cancel';

  @override
  String get lsArrivalEditTitle => 'Edit the arrival';

  @override
  String get lsArrivalEditHint =>
      'The flock size is recalculated. The change is refused if, on any date, the flock size would fall below zero.';

  @override
  String lsArrivalCancelQuestion(String date, String count) {
    return 'Cancel the arrival of $date ($count)?';
  }

  @override
  String get lsArrivalCancelExplanation =>
      'The line stays in the history, struck through, and no longer counts in the flock size. A cancellation cannot be undone.';

  @override
  String get lsArrivalCancelConfirm => 'Cancel the arrival';

  @override
  String lsArrivalDeleteQuestion(String date, String count) {
    return 'Delete the arrival of $date ($count)?';
  }

  @override
  String get lsArrivalDate => 'Arrival date';

  @override
  String get lsArrivalDeleteExplanation =>
      'It disappears from the history and from every calculation. The log keeps who deleted it and what it contained. This cannot be undone.';

  @override
  String get lsArrivalCancelled => 'Cancelled';

  @override
  String get lsArrivalUpdated =>
      'Arrival updated: the flock size is recalculated.';

  @override
  String get lsArrivalCancelDone =>
      'Arrival cancelled: the flock size is recalculated.';

  @override
  String get lsArrivalDeleted =>
      'Arrival deleted: the flock size is recalculated.';

  @override
  String get lsArrivalFailedAction => 'The arrival was not changed.';

  @override
  String get prodHistoryUnavailableTitle => 'History unavailable';

  @override
  String get prodHistoryUnavailableDescription =>
      'Your entries could not be read. Check your connection, then try again.';

  @override
  String get prodPreviousMonth => 'Previous month';

  @override
  String get prodNextMonth => 'Next month';

  @override
  String get prodNothingThisMonthTitle => 'No entries this month';

  @override
  String get prodNothingThisMonthDescription =>
      'No collection has been recorded for this month. Choose another month, or enter the missing days from the Collection tab.';

  @override
  String get prodMonthTotal => 'Month total';

  @override
  String prodDaysRecorded(int count) {
    return '$count days recorded';
  }

  @override
  String get prodOneDayRecorded => '1 day recorded';

  @override
  String prodTraysAndEggsTail(int eggs) {
    return 'trays and $eggs eggs';
  }

  @override
  String get prodBrokenIncludedOne =>
      'Including 1 broken egg, counted in production but not in what is sold.';

  @override
  String prodBrokenIncludedMany(int count) {
    return 'Including $count broken eggs, counted in production but not in what is sold.';
  }

  @override
  String get prodMyCollections => 'My collections';

  @override
  String get prodMyMortality => 'My death records';

  @override
  String prodMortalityWithNote(String note) {
    return 'Mortality: $note';
  }

  @override
  String get prodUnavailableTitle => 'Production unavailable';

  @override
  String get prodUnavailableDescription =>
      'The figures could not be read. Check your connection, then try again.';

  @override
  String get prodTodayUnreadable =>
      'Today’s collection could not be read. Without it, there is no way to tell whether it has already been entered.';

  @override
  String get prodAlreadyRecordedShort => 'Collection already recorded';

  @override
  String get prodEggsCollected => 'eggs collected';

  @override
  String get prodNoCollectionShort => 'No collection recorded';

  @override
  String get prodEggsProduced => 'Eggs produced';

  @override
  String get prodTrays => 'Trays';

  @override
  String get prodLayingRate => 'Laying rate';

  @override
  String get prodBrokenEggs => 'Broken eggs';

  @override
  String get prodTrend => 'Trend';

  @override
  String get prodEggsPerDay => 'Eggs per day';

  @override
  String get prodEggsPerMonth => 'Eggs per month';

  @override
  String get prodSeeDaily => 'See the day-by-day detail';

  @override
  String get prodNoDataTitle => 'No data for this period';

  @override
  String get prodNoDataDescription =>
      'No collection has been recorded. A period with no data counts as zero; it does not disappear from the table.';

  @override
  String get catChicks => 'Chicks';

  @override
  String get catLayers => 'Laying hens';

  @override
  String get catChickOne => 'chick';

  @override
  String get catChickMany => 'chicks';

  @override
  String get catLayerOne => 'laying hen';

  @override
  String get catLayerMany => 'laying hens';

  @override
  String get catLabel => 'Category';

  @override
  String get lsEvInitial => 'Initial placement';

  @override
  String get lsEvArrival => 'Arrival';

  @override
  String get lsEvMortality => 'Mortality';

  @override
  String get lsEvCulling => 'Culling';

  @override
  String get lsEvTransferIn => 'Incoming transfer';

  @override
  String get lsEvTransferOut => 'Outgoing transfer';

  @override
  String get lsEvLayingStart => 'Start of lay';

  @override
  String get lsNewArrival => 'New arrival';

  @override
  String get lsTransferOutTitle => 'Transfer to another farm';

  @override
  String get lsHintArrival => 'Hens added to the existing flock.';

  @override
  String get lsHintTransferIn => 'Hens received from another farm.';

  @override
  String get lsHintTransferOut => 'Both farms are updated together.';

  @override
  String get lsHintCulling =>
      'Birds removed at the end of the cycle without being sold. A sold cull is recorded in Sales: it leaves the flock with the sale.';

  @override
  String get lsHintMortality => 'Dead hens.';

  @override
  String get lsHintLayingStart => 'Chicks become laying hens.';

  @override
  String get lsActionIn => 'Incoming';

  @override
  String get lsActionOut => 'Outgoing';

  @override
  String lsMovementSaved(String count, String movement) {
    return '$count: $movement saved.';
  }

  @override
  String get lsMovementFailedAction => 'The movement could not be saved.';

  @override
  String lsNumberOf(String animals) {
    return 'Number of $animals';
  }

  @override
  String lsPresent(String count) {
    return 'Flock present: $count.';
  }

  @override
  String lsPresentBoth(String layers, String chicks) {
    return 'Flock present: $layers, $chicks.';
  }

  @override
  String lsRemaining(String count) {
    return 'Flock remaining: $count.';
  }

  @override
  String get lsNote => 'Note';

  @override
  String get lsNoteHintOut => 'Carrier, reason.';

  @override
  String get lsNoteHintIn => 'Origin, breed, reason.';

  @override
  String get lsNoOtherFarm => 'No other farm in your organisation.';

  @override
  String get lsDestination => 'Destination farm';

  @override
  String get lsChooseFarm => 'Choose the farm';

  @override
  String get lsSaved => 'Saved';

  @override
  String get lsMovementsUnreadableCanRecord =>
      'The movements could not be read. You can still record one.';

  @override
  String get lsMovementsUnreadable => 'The movements could not be read.';

  @override
  String get lsNoArrival =>
      'No arrival recorded. The first one sets the farm’s starting flock.';

  @override
  String get lsNoMovement => 'No transfer, cull or laying start recorded.';

  @override
  String get lsLoading => 'Loading the flock';

  @override
  String get lsUnavailableTitle => 'Flock unavailable';

  @override
  String get lsUnavailableDescription =>
      'The flock could not be read. Check your connection, then try again.';

  @override
  String get lsNoHenTitle => 'No hens';

  @override
  String get lsNoHenDeclare =>
      'Record the initial placement of the flock. It sets the starting flock, and everything is counted from it.';

  @override
  String get lsDeclarePlacement => 'Record the initial placement';

  @override
  String get lsReceiveChicks => 'Receive a batch of chicks';

  @override
  String lsTotalAnimals(String count) {
    return 'Total: $count birds. The laying rate only counts laying hens.';
  }

  @override
  String get lsMovementsIn => 'Incoming movements';

  @override
  String get lsMovementsOut => 'Outgoing movements';

  @override
  String lsAgeWeeks(int count) {
    return '$count weeks';
  }

  @override
  String get lsChickPresentOne => 'chick present';

  @override
  String get lsChickPresentMany => 'chicks present';

  @override
  String get lsLayerPresentOne => 'laying hen present';

  @override
  String get lsLayerPresentMany => 'laying hens present';

  @override
  String get lsMortalityRateUnreadable =>
      'The mortality rate could not be read.';

  @override
  String get lsMortalityThisMonth => 'Mortality this month';

  @override
  String get lsDeathsThisMonth => 'Deaths this month';

  @override
  String get lsStartLaying => 'Start laying';

  @override
  String lsHowManyArrive(String animals) {
    return 'Enter how many $animals are arriving.';
  }

  @override
  String get lsPlacementFailedAction =>
      'The initial placement could not be saved.';

  @override
  String get lsPlacementLayers => 'Initial placement of laying hens';

  @override
  String get lsPlacementChicks => 'Arrival of a batch of chicks';

  @override
  String get lsBreed => 'Breed';

  @override
  String get lsBreedHint => 'Optional. For example: Isa Brown.';

  @override
  String get lsPlacementDate => 'Placement date';

  @override
  String get lsHatchDate => 'Hatch date';

  @override
  String get lsHatchHint =>
      'Gives the age of the flock, which is needed to read the laying rate.';

  @override
  String get lsNotProvidedFem => 'Not provided';

  @override
  String lsLayingStartSaved(String chicks, int layers) {
    return '$chicks moved to laying. Laying hens: $layers.';
  }

  @override
  String get lsLayingStartFailedAction =>
      'The start of lay could not be saved.';

  @override
  String get lsChicksJoinLayers => 'The chicks join the laying hens.';

  @override
  String lsChicksPresentAndLayers(String chicks, String layers) {
    return '$chicks present, $layers.';
  }

  @override
  String get lsLayingStartDay => 'Start of lay date';

  @override
  String get lsHowManyChicksMove => 'How many chicks start laying';

  @override
  String get lsLayingRateFromThatDay =>
      'The laying rate will count them from that day.';

  @override
  String get lsDeclarationSaved => 'Record saved';

  @override
  String get lsMortalitiesDeclared => 'Recorded deaths';

  @override
  String get lsMortalityHistoryUnreadable =>
      'The history could not be read. You can still record a death.';

  @override
  String get lsNoMortality =>
      'No death recorded. That is the good news this screen can give.';

  @override
  String get lsCauseUnspecified => 'Cause not specified';

  @override
  String get lsNothingToDeclare =>
      'There is nothing to record until the initial placement of the flock has been saved.';

  @override
  String get lsMortalityFailedAction => 'The record could not be saved.';

  @override
  String get lsDeclareMortality => 'Record a death';

  @override
  String get lsMortalityDay => 'Date of death';

  @override
  String get lsHowManyLayersDied => 'How many laying hens died';

  @override
  String get lsHowManyChicksDied => 'How many chicks died';

  @override
  String get lsSuspectedCause => 'Suspected cause';

  @override
  String get lsDeclare => 'Record';

  @override
  String lsLabelWithNote(String label, String note) {
    return '$label: $note';
  }

  @override
  String get invCatFeed => 'Feed';

  @override
  String get invCatHealth => 'Animal health';

  @override
  String get invCatEnergy => 'Energy';

  @override
  String get invCatEquipment => 'Equipment';

  @override
  String get invCatPackaging => 'Packaging';

  @override
  String get invCatOther => 'Other';

  @override
  String get invMvPurchase => 'Purchase';

  @override
  String get invMvAdjustmentIn => 'Upward correction';

  @override
  String get invMvTransferIn => 'Incoming transfer';

  @override
  String get invMvConsumption => 'Consumption';

  @override
  String get invMvLoss => 'Loss';

  @override
  String get invMvAdjustmentOut => 'Downward correction';

  @override
  String get invMvTransferOut => 'Outgoing transfer';

  @override
  String get invStateAll => 'All';

  @override
  String get invStateNormal => 'Normal';

  @override
  String get invStateLow => 'Below threshold';

  @override
  String get invUnknown => 'Unknown';

  @override
  String get invEntry => 'Entry';

  @override
  String get invExit => 'Exit';

  @override
  String get invCurrentStock => 'Current stock';

  @override
  String get invCategory => 'Category';

  @override
  String get invState => 'Status';

  @override
  String get invAll => 'All';

  @override
  String get invArticle => 'Item';

  @override
  String get invThreshold => 'Minimum level';

  @override
  String get invAlertThreshold => 'Alert threshold';

  @override
  String get invNoThreshold => 'No threshold';

  @override
  String get invWithoutThreshold => 'No threshold';

  @override
  String get invNone => 'None';

  @override
  String get invNoneFem => 'None';

  @override
  String feedExitSaved(
    String quantity,
    String unit,
    String item,
    String elision,
  ) {
    String _temp0 = intl.Intl.selectLogic(elision, {'other': ' of '});
    return '$quantity $unit$_temp0$item handed out.';
  }

  @override
  String get feedExitFailedAction => 'The feed hand-out could not be saved.';

  @override
  String get feedNewExit => 'New hand-out';

  @override
  String get feedType => 'Feed type';

  @override
  String get feedChoose => 'Choose the feed';

  @override
  String get feedExitDay => 'Hand-out date';

  @override
  String get feedQuantityOut => 'Quantity handed out';

  @override
  String feedQuantityOutUnit(String unit) {
    return 'Quantity handed out ($unit)';
  }

  @override
  String get feedChooseToSeeStock =>
      'Choose the feed to see the available stock.';

  @override
  String get feedAvailableStock => 'Available stock';

  @override
  String get feedBelowThreshold => 'Below the alert threshold.';

  @override
  String get feedLoading => 'Loading feed';

  @override
  String get feedUnavailableTitle => 'Feed unavailable';

  @override
  String get feedUnavailableDescription =>
      'The list of feeds could not be read. Check your connection, then try again.';

  @override
  String get feedNoneTitle => 'No feed in stock';

  @override
  String get feedNoneDescription =>
      'The farm manager has not yet recorded any feed item. So there is nothing to hand out.';

  @override
  String get feedExitsTitle => 'Feed hand-outs';

  @override
  String get feedHistoryUnreadable =>
      'The history could not be read. You can still record a hand-out.';

  @override
  String get feedNoExitYet => 'No hand-out recorded yet.';

  @override
  String get invLoading => 'Loading stock';

  @override
  String get invUnavailableTitle => 'Stock unavailable';

  @override
  String get invUnavailableDescription =>
      'The stock could not be read. Check your connection, then try again.';

  @override
  String get invNoItemTitle => 'No item';

  @override
  String get invNoItemDescription =>
      'Record what the farm keeps in stock: feed, veterinary products, packaging.';

  @override
  String get invCreateItem => 'Create an item';

  @override
  String get invSearch => 'Search for an item';

  @override
  String get invClearSearch => 'Clear the search';

  @override
  String get invFilter => 'Filter';

  @override
  String get invBelowOnly => 'Below threshold only';

  @override
  String get invFilterTitle => 'Filter items';

  @override
  String get invClearAll => 'Clear all';

  @override
  String get invSeeItems => 'See items';

  @override
  String get invActions => 'Actions';

  @override
  String get invStockMovement => 'Stock movement';

  @override
  String invNoneShown(int total) {
    return 'No item shown out of $total';
  }

  @override
  String invShowingOne(int from, int to, int total) {
    return 'Showing $from to $to of $total item';
  }

  @override
  String invShowingMany(int from, int to, int total) {
    return 'Showing $from to $to of $total items';
  }

  @override
  String get invPreviousPage => 'Previous page';

  @override
  String get invNextPage => 'Next page';

  @override
  String invPerPage(int size) {
    return '$size / page';
  }

  @override
  String get invNoMatch => 'No item matches';

  @override
  String get invClearFilters => 'Clear filters';

  @override
  String get invCloseDetail => 'Close details';

  @override
  String invAutonomy(int days, String animals) {
    return 'About $days days of stock for $animals';
  }

  @override
  String invBirds(String count) {
    return '$count birds';
  }

  @override
  String get invInformation => 'Information';

  @override
  String get invUnit => 'Unit';

  @override
  String get invLastUpdate => 'Last update';

  @override
  String get invFullHistory => 'Full history';

  @override
  String get invRecentHistory => 'Recent history';

  @override
  String get invHistoryUnreadable =>
      'The history could not be read. The level above is up to date.';

  @override
  String get invNoMovement => 'No movement on this item.';

  @override
  String invSeeAllHistoryCount(int count) {
    return 'See the full history ($count)';
  }

  @override
  String get invSeeAllHistory => 'See the full history';

  @override
  String get invColDate => 'Date';

  @override
  String get invColType => 'Type';

  @override
  String get invColQuantity => 'Quantity';

  @override
  String get invColUser => 'User';

  @override
  String get invReversalReason => 'Cancelled by the farm manager';

  @override
  String get invReversalFailedAction => 'The cancellation failed.';

  @override
  String get invReverseQuestion => 'Cancel this movement?';

  @override
  String get invReverseExplanation =>
      'The movement stays in the history. An opposite movement will be recorded with today’s date to offset it: that is how a correction stays traceable.';

  @override
  String get commonNo => 'No';

  @override
  String get invReverseConfirm => 'Cancel the movement';

  @override
  String invReversalSuffix(String type) {
    return '$type (cancellation)';
  }

  @override
  String get invEnterQuantity => 'Enter the quantity.';

  @override
  String get invStockEntry => 'Stock entry';

  @override
  String get invStockExit => 'Stock exit';

  @override
  String invQuantityIn(String unit) {
    return 'Quantity in $unit';
  }

  @override
  String invUnitCost(String currency) {
    return 'Unit cost ($currency)';
  }

  @override
  String get invUnitCostHelper =>
      'Optional. Left empty, the cost stays unknown: it never counts as zero.';

  @override
  String get invNoteHelper => 'Optional. Supplier, reason for the loss.';

  @override
  String get invMovementDate => 'Movement date';

  @override
  String get invNameRequired => 'Give the item a name.';

  @override
  String get invCreateFailedAction => 'The item could not be created.';

  @override
  String get invNewItem => 'New item';

  @override
  String get invStockUnit => 'Stock unit';

  @override
  String get invThresholdHelper => 'Optional. Below it, the screen warns you.';

  @override
  String get invFeeds => 'Feeds';

  @override
  String invRationPerDay(String animal) {
    return 'Ration per $animal per day';
  }

  @override
  String get invRationHelper =>
      'In the stock unit. For example 0.12 kg for a laying hen, 0.045 kg for a chick. It is what gives the number of days left.';

  @override
  String get invCreate => 'Create the item';

  @override
  String get invReverseTooltip => 'Cancel this movement';

  @override
  String get finStatusDraft => 'Draft';

  @override
  String get finStatusConfirmed => 'Confirmed';

  @override
  String get finStatusCancelled => 'Cancelled';

  @override
  String get finStatusReversed => 'Reversed';

  @override
  String get finExpFeed => 'Feed';

  @override
  String get finExpHealth => 'Animal health';

  @override
  String get finExpEnergy => 'Energy';

  @override
  String get finExpStaff => 'Staff';

  @override
  String get finExpTransport => 'Transport';

  @override
  String get finExpMaintenance => 'Maintenance';

  @override
  String get finExpOther => 'Other';

  @override
  String get finSaleEggs => 'Eggs';

  @override
  String get finSaleCullHens => 'Culled hens';

  @override
  String get finSaleManure => 'Manure';

  @override
  String get finSaleOther => 'Other';

  @override
  String get finPayCash => 'Cash';

  @override
  String get finPayOrangeMoney => 'Orange Money';

  @override
  String get finPayMtnMoney => 'MTN MoMo';

  @override
  String get finPayWave => 'Wave';

  @override
  String get finPayMobileMoney => 'Other mobile money';

  @override
  String get finPayBankTransfer => 'Bank transfer';

  @override
  String get finPayOther => 'Other';

  @override
  String get finScopeAll => 'All';

  @override
  String get finScopeChicks => 'Chicks';

  @override
  String get finScopeLayers => 'Laying hens';

  @override
  String get finScopeShared => 'Shared';

  @override
  String get finEntryLockedExpense =>
      'This expense has been reversed. It can no longer be edited: the reversing entry that corrects it depends on it.';

  @override
  String get finEntryLockedSale =>
      'This sale has been reversed. It can no longer be edited: the reversing entry that corrects it depends on it.';

  @override
  String get finSales => 'Sales';

  @override
  String get finExpenses => 'Expenses';

  @override
  String get finMargin => 'Margin';

  @override
  String get finCollected => 'Collected';

  @override
  String get finCostPerTray => 'Cost per tray';

  @override
  String get finTraysProduced => 'Trays produced';

  @override
  String get finActions => 'Actions';

  @override
  String get finCorrect => 'Correct';

  @override
  String get finRestore => 'Restore';

  @override
  String get finGoBack => 'Go back';

  @override
  String get finCancel => 'Cancel';

  @override
  String finMonthClosed(String month) {
    return '$month is closed';
  }

  @override
  String finMonthClosedNoEntry(String month) {
    return '$month is closed: no more entries can go into it. Choose another date.';
  }

  @override
  String get finCustomerUnknown => 'Customer not provided';

  @override
  String finOutstanding(String amount) {
    return 'Amount due: $amount';
  }

  @override
  String get finToday => 'Today';

  @override
  String get finDayOne => '1 day';

  @override
  String finDaysMany(int count) {
    return '$count days';
  }

  @override
  String get finNoMovementTitle => 'No movement';

  @override
  String get finExpEnterAmount => 'Enter the amount of the expense.';

  @override
  String get finExpSaveFailedAction => 'The expense could not be saved.';

  @override
  String get finExpResume => 'Edit the expense';

  @override
  String get finExpNew => 'New expense';

  @override
  String get finExpCategory => 'Category';

  @override
  String get finExpAttachedTo => 'Attached to';

  @override
  String get finExpShared => 'Shared';

  @override
  String get finExpHintChicks =>
      'Rearing cost: not included in the cost per tray.';

  @override
  String get finExpHintLayers => 'Included in the cost per tray.';

  @override
  String get finExpHintShared =>
      'Electricity, guard, transport: what serves the whole farm. Included in the cost per tray.';

  @override
  String finExpAmount(String currency) {
    return 'Amount ($currency)';
  }

  @override
  String get finExpSupplier => 'Supplier';

  @override
  String get finExpDescription => 'Description';

  @override
  String get finExpDescriptionHelper => 'What the expense covers.';

  @override
  String get finExpDate => 'Expense date';

  @override
  String get finSaveExpense => 'Save the expense';

  @override
  String get finExpUnavailableTitle => 'Expenses unavailable';

  @override
  String get finExpUnavailableDescription =>
      'The expenses could not be read. Check your connection, then try again.';

  @override
  String get finExpNoneChicks => 'No chick expenses';

  @override
  String get finExpNoneLayers => 'No laying hen expenses';

  @override
  String get finExpNoneShared => 'No shared expenses';

  @override
  String get finExpNone => 'No expenses';

  @override
  String get finExpOthersInAll =>
      'The farm’s other expenses remain under “All”.';

  @override
  String get finExpNoneDescription =>
      'Feed, animal health, staff: what the farm pays. It is what gives the production cost per tray.';

  @override
  String get finExpRecord => 'Record an expense';

  @override
  String get finExpShort => 'Expense';

  @override
  String get finExpCancel => 'Cancel the expense';

  @override
  String get finExpCancelQuestion => 'Cancel this expense?';

  @override
  String get finExpCancelExplanation =>
      'It will be removed from the margin and the cost per tray. It will stay visible in the list, crossed out: an expense is never erased.';

  @override
  String get finExpUpdateFailedAction => 'The expense could not be updated.';

  @override
  String get finUnavailableTitle => 'Finances unavailable';

  @override
  String get finUnavailableDescription =>
      'The figures could not be read. Check your connection, then try again.';

  @override
  String get finReceivablesTotal => 'Total receivables';

  @override
  String get finNoEntryYet => 'No sale or expense recorded on this farm';

  @override
  String get finFiguresWillAppear =>
      'The figures will appear with the farm manager’s first entry.';

  @override
  String get finMarginUnavailableTitle => 'Margin unavailable';

  @override
  String get finMarginUnavailableDescription =>
      'The calculation could not be read. Check your connection, then try again.';

  @override
  String finMarginIn(String currency) {
    return 'Margin in $currency';
  }

  @override
  String get finAlreadyCollected => 'Of which already collected';

  @override
  String get finStillToCollect => 'Still to collect for the period';

  @override
  String get finProductionCost => 'Production cost';

  @override
  String get finPerTray => 'Per tray of 30 eggs';

  @override
  String get finCostUnreadable => 'The cost per tray could not be read.';

  @override
  String finRearingCost(String amount) {
    return 'Raising the chicks: $amount, not included in the cost per tray.';
  }

  @override
  String get finTrend => 'Trend';

  @override
  String finMarginPerPeriod(String currency) {
    return 'Margin per period, in $currency';
  }

  @override
  String get finNoMarginTitle => 'No margin to calculate';

  @override
  String get finNoSaleOrExpense => 'No sale or expense on this farm';

  @override
  String get finMarginWillAppear =>
      'The margin will appear with the first entry.';

  @override
  String get finClosureUnreadable =>
      'The closing status of this month could not be read. Refresh to try again.';

  @override
  String get finReportUnavailableTitle => 'Report unavailable';

  @override
  String get finReportUnavailableDescription =>
      'The month’s figures could not be read. Check your connection, then try again.';

  @override
  String get finMonthClosedTitle => 'Month closed';

  @override
  String finClosedOn(String date) {
    return 'Closed on $date. These figures will not change any more.';
  }

  @override
  String get finClosedBadge => 'Closed';

  @override
  String finMonthNotOver(String month) {
    return 'This month is not over. It can be closed from 1 $month.';
  }

  @override
  String finCloseMonth(String month) {
    return 'Close $month';
  }

  @override
  String finCloseMonthQuestion(String month) {
    return 'Close $month?';
  }

  @override
  String get finCloseExplanation =>
      'No more entries or corrections will go into this month: no collection, death, stock movement, expense, sale or payment.\n\nThis action is final. A mistake found later is fixed with an entry dated in the current month.';

  @override
  String get finCloseForGood => 'Close for good';

  @override
  String finAlreadyClosed(String month) {
    return '$month was already closed.';
  }

  @override
  String finNowClosed(String month) {
    return '$month is closed.';
  }

  @override
  String get finCloseFailedAction => 'The month could not be closed.';

  @override
  String get finExpenseDetailUnreadable =>
      'The expense detail could not be read. The totals above are still correct.';

  @override
  String get finExpensesByItem => 'Expenses paid, by item';

  @override
  String get finExpensesByAttachment => 'Expenses by population';

  @override
  String get finChicksOutsideCost => 'Chicks stay outside the cost per tray';

  @override
  String get finShared => 'Shared';

  @override
  String get finOneDraft =>
      'One entry this month is still a draft: it does not count in any figure above, and closing will leave it there for good.';

  @override
  String finManyDrafts(int count) {
    return '$count entries this month are still drafts: they do not count in any figure above, and closing will leave them there for good.';
  }

  @override
  String finNoEntryIn(String month) {
    return 'No sale or expense in $month';
  }

  @override
  String get finEmptyMonthCanClose =>
      'A month with no entry can still be closed: that is what allows the following months to be closed.';

  @override
  String get finPayEnterAmount => 'Enter the amount paid.';

  @override
  String get finPaySaveFailedAction => 'The payment could not be saved.';

  @override
  String get finPaymentsOfSale => 'Payments for this sale';

  @override
  String get finRecordPayment => 'Record a payment';

  @override
  String finSaleOf(String date, String amount) {
    return 'Sale of $date, $amount';
  }

  @override
  String get finSaleSettled => 'Sale paid in full';

  @override
  String get finAmountDue => 'Amount due';

  @override
  String finAmountPaid(String currency) {
    return 'Amount paid ($currency)';
  }

  @override
  String get finReference => 'Reference';

  @override
  String get finReferenceHelper =>
      'Mobile money transaction number, bank slip. It is what lets you find a disputed payment.';

  @override
  String get finPaymentDate => 'Payment date';

  @override
  String get finWillBeSettled => 'The sale will be paid in full.';

  @override
  String finWillRemain(String amount) {
    return '$amount will remain.';
  }

  @override
  String get finSavePayment => 'Save the payment';

  @override
  String get finPayments => 'Payments';

  @override
  String get finRecLoading => 'Loading receivables';

  @override
  String get finRecUnavailableTitle => 'Receivables unavailable';

  @override
  String get finRecUnavailableDescription =>
      'The receivables could not be read. Check your connection, then try again.';

  @override
  String get finRecNoneTitle => 'No receivables';

  @override
  String get finRecNoneDescription =>
      'All confirmed sales are paid. That is the good news this screen can give.';

  @override
  String get finTotalDue => 'Total due';

  @override
  String get finUnpaidSaleOne => '1 unpaid sale';

  @override
  String finUnpaidSalesMany(int count) {
    return '$count unpaid sales';
  }

  @override
  String finRecIn(String currency) {
    return 'Receivables in $currency';
  }

  @override
  String get finPaid => 'Paid';

  @override
  String get finRemaining => 'Remaining';

  @override
  String get finAge => 'Age';

  @override
  String get finCustomer => 'Customer';

  @override
  String get finQuantity => 'Quantity';

  @override
  String get finNumberOfTrays => 'Number of trays';

  @override
  String get finNumberOfHens => 'Number of hens';

  @override
  String get finNumberOfBags => 'Number of bags';

  @override
  String get finNumberOfUnits => 'Number of units';

  @override
  String get finEnterQuantitySold => 'Enter the quantity sold.';

  @override
  String get finSaleCorrectFailedAction => 'The sale could not be corrected.';

  @override
  String get finSaleSaveFailedAction => 'The sale could not be saved.';

  @override
  String get finCorrectSale => 'Correct the sale';

  @override
  String get finNewSale => 'New sale';

  @override
  String get finProduct => 'Product';

  @override
  String finUnitPrice(String currency) {
    return 'Unit price ($currency)';
  }

  @override
  String finTotalAmount(String currency) {
    return 'Total amount ($currency)';
  }

  @override
  String finStoredAs(String amount, String currency) {
    return 'Will be saved as $amount $currency: the derived unit price is rounded to two decimals.';
  }

  @override
  String get finCustomerNameHelper =>
      'Optional. A cash sale can remain anonymous.';

  @override
  String get finCustomerPhoneHelper => 'Useful to chase a receivable.';

  @override
  String get finPaymentSection => 'Payment';

  @override
  String finAlreadyPaid(String currency) {
    return 'Amount already paid ($currency)';
  }

  @override
  String get finAlreadyPaidHelper =>
      'Leave at zero for a sale entirely on credit.';

  @override
  String get finFullyPaid => 'Sale paid in full.';

  @override
  String finStillDue(String amount, String currency) {
    return 'Amount due: $amount $currency';
  }

  @override
  String get finSaleDate => 'Sale date';

  @override
  String get finSaveSale => 'Save the sale';

  @override
  String get finSaleLoading => 'Loading sales';

  @override
  String get finSaleUnavailableTitle => 'Sales unavailable';

  @override
  String get finSaleUnavailableDescription =>
      'The sales could not be read. Check your connection, then try again.';

  @override
  String get finSaleNoneTitle => 'No sales';

  @override
  String get finSaleNoneDescription =>
      'Eggs, culled hens, manure. The customer is entered at the time of sale.';

  @override
  String get finRecordSale => 'Record a sale';

  @override
  String get finSaleShort => 'Sale';

  @override
  String finSoldTo(String customer) {
    return ', sold to $customer';
  }

  @override
  String get finCancelSale => 'Cancel the sale';

  @override
  String get finCancelSaleQuestion => 'Cancel this sale?';

  @override
  String get finCancelSaleExplanation =>
      'It will be removed from revenue and receivables, and its payments will be cancelled with it. It will stay visible in the list: a sale is never erased, and its invoice number stays issued.';

  @override
  String get finSaleUpdateFailedAction => 'The sale could not be updated.';

  @override
  String get finBadgeDraft => 'Draft';

  @override
  String get finBadgePaid => 'Paid';

  @override
  String get finBadgePartial => 'Partial';

  @override
  String get finBadgeCredit => 'On credit';

  @override
  String finQuantityOf(String quantity, String product) {
    return '$quantity of $product';
  }

  @override
  String finQuantityOfVowel(String quantity, String product) {
    return '$quantity of $product';
  }

  @override
  String get usrRoleSupervisor => 'Supervisor';

  @override
  String get usrRoleFarmManager => 'Farm manager';

  @override
  String get usrRoleUnknown => 'Unknown role';

  @override
  String get usrStatusActive => 'Active';

  @override
  String get usrStatusInvited => 'Invited';

  @override
  String get usrStatusSuspended => 'Suspended';

  @override
  String get usrStatusDisabled => 'Disabled';

  @override
  String get usrStatusUnknown => 'Unknown status';

  @override
  String get invStatusPending => 'Pending';

  @override
  String get invStatusAccepted => 'Accepted';

  @override
  String get invStatusRevoked => 'Revoked';

  @override
  String get invStatusExpired => 'Expired';

  @override
  String get usrNoName => 'Unnamed member';

  @override
  String get usrRepoSessionExpired =>
      'Your session has expired. Sign in again to invite.';

  @override
  String get usrRepoInviteFailed =>
      'The invitation could not be created. Try again.';

  @override
  String get usrRepoUnreadable =>
      'The invitation may have been created, but the server’s response could not be read. Check the list before trying again.';

  @override
  String get usrRepoDutiesNotRecorded =>
      'The invitation was cancelled: the server did not record the chosen tasks. The invitation function must be updated before trying again.';

  @override
  String get dutiesTitle => 'Entry tasks';

  @override
  String get dutiesHint =>
      'Each group opens its entry tasks. Every member reads their farms’ data.';

  @override
  String get dutiesNone =>
      'No entry tasks: this member reads without recording anything.';

  @override
  String get dutyCollection => 'Collection and flock';

  @override
  String get dutyInventory => 'Feed and stock';

  @override
  String get dutySales => 'Sales and payments';

  @override
  String get dutyExpenses => 'Expenses';

  @override
  String get accPasswordNotSaved =>
      'Your password could not be saved. Try again: it is what will let you come back.';

  @override
  String get accNameNotSaved =>
      'Your name could not be saved. Try again: it is what signs your entries for your team.';

  @override
  String get accWrongAccount =>
      'This invitation is not for this account, or it no longer exists. Check that you are signed in with the invited address.';

  @override
  String get accExpired =>
      'This invitation has expired. Ask your organisation’s supervisor for a new one.';

  @override
  String get accAlreadyUsed =>
      'This invitation has already been used. You are probably already a member: just sign in.';

  @override
  String get accOtherOrganisation =>
      'This account already belongs to another organisation. Ask to be removed from it, or use another address.';

  @override
  String get accTitle => 'Your invitation';

  @override
  String get accAddress => 'Address';

  @override
  String get accChecking => 'Checking your invitation';

  @override
  String get accSignInRequiredTitle => 'Sign-in required';

  @override
  String get accSignInRequired =>
      'This link did not open a session. Sign in with the invited address: your invitation is waiting for you.';

  @override
  String get accCreateAccount => 'Create your account';

  @override
  String get accPassword => 'Password';

  @override
  String accPasswordHelper(int count) {
    return 'At least $count characters. It is what will let you come back.';
  }

  @override
  String get accConfirmPassword => 'Confirm the password';

  @override
  String get accCreateMyAccount => 'Create my account';

  @override
  String get accJoin => 'Join';

  @override
  String get accWelcome => 'Welcome';

  @override
  String get accJoinedYours => 'You have joined your organisation.';

  @override
  String accJoinedNamed(String organisation) {
    return 'You have joined $organisation.';
  }

  @override
  String get accOpenSpace => 'Open my space';

  @override
  String get accNotAccepted => 'Invitation not accepted';

  @override
  String get invRoleFarmManagerDescription =>
      'Counts the eggs, keeps the stock, sales and expenses of one farm.';

  @override
  String get invRoleSupervisorDescription =>
      'Reads the indicators of all farms, manages the flock and invites members.';

  @override
  String get invChooseFarm => 'Choose the farm to attach the person to.';

  @override
  String get invFailedAction => 'The invitation could not be created.';

  @override
  String get invErrSession =>
      'Your session has expired. Sign in again, then try again.';

  @override
  String get invErrForbidden =>
      'You are not allowed to invite people into this organisation.';

  @override
  String get invErrAlreadyMember =>
      'This address already belongs to a member. Use another one, or reactivate the existing account from the list.';

  @override
  String get invErrInvalidEmail =>
      'This address is not valid. Check what you typed.';

  @override
  String get invErrQuota =>
      'The email quota has been reached for now. Try again later, or pass the link on yourself.';

  @override
  String get invErrNotSent =>
      'The email could not be sent. Pass the link on yourself.';

  @override
  String get invErrProvider =>
      'The sending service refused the message. Pass the link on yourself, and tell Wousson: the project’s SMTP is at fault.';

  @override
  String get invErrKey =>
      'The sending service refused our key. Pass the link on yourself, and tell Wousson.';

  @override
  String get invErrLink =>
      'The link’s destination address is not allowed. Pass the link on yourself, and tell Wousson.';

  @override
  String get invErrMisconfigured =>
      'The invitation service is not configured. Tell Wousson: it is not something you can fix.';

  @override
  String get invErrServer =>
      'The invitation could not be created. Try again in a moment.';

  @override
  String get invTitle => 'Invite a member';

  @override
  String get invEnterAddress => 'Enter an address.';

  @override
  String get invRole => 'Role';

  @override
  String get invSupervisorCoversAll =>
      'A supervisor covers all of the organisation’s farms.';

  @override
  String get invSend => 'Send the invitation';

  @override
  String get invSent => 'Invitation sent';

  @override
  String get invCreated => 'Invitation created';

  @override
  String invEmailSent(String email) {
    return 'An email has been sent to $email. It contains the link to join your organisation.';
  }

  @override
  String get invDone => 'Done';

  @override
  String invDelQuota(String email) {
    return 'The email quota has been reached: nothing was sent to $email. The invitation exists, pass on the link below.';
  }

  @override
  String invDelProvider(String email) {
    return 'The sending service refused the message: nothing was sent to $email. Check the project’s SMTP and the “Invite user” template. The invitation exists, pass on the link below.';
  }

  @override
  String invDelKey(String email) {
    return 'The server key was refused: nothing was sent to $email. The invitation exists, pass on the link below.';
  }

  @override
  String invDelLink(String email) {
    return 'The link’s destination address is not allowed by the project: nothing was sent to $email. The invitation exists, pass on the link below.';
  }

  @override
  String invDelMisconfigured(String email) {
    return 'Email sending is not configured: nothing was sent to $email. The invitation exists, pass on the link below.';
  }

  @override
  String invDelOther(String email) {
    return 'The email could not be sent to $email. The invitation exists, pass on the link below.';
  }

  @override
  String invLinkOnce(String date, String email) {
    return 'This link will not be shown again. It expires on $date and only works for $email.';
  }

  @override
  String get invCopyLink => 'Copy the link';

  @override
  String get invLinkCopied => 'Link copied';

  @override
  String get invFarmsUnreadable =>
      'The farms could not be read. Without them, this member cannot be attached.';

  @override
  String get invNoFarm =>
      'No farm to offer. Open one before inviting a farm manager.';

  @override
  String get invAttachFarm => 'Farm';

  @override
  String get mbrRemoveQuestion => 'Remove this member?';

  @override
  String mbrRemoveExplanation(String name) {
    return '$name will leave your organisation and lose all access. Their past entries keep their name.\n\nTo give them access again, a new invitation will be needed.';
  }

  @override
  String get mbrRemove => 'Remove';

  @override
  String get mbrLastSupervisor =>
      'This organisation must keep at least one active supervisor. Appoint another one before removing this one.';

  @override
  String get mbrOwnAccess =>
      'You cannot reduce your own access. Another supervisor must do it.';

  @override
  String get mbrChangeFailedAction => 'The change failed.';

  @override
  String get mbrOwnAccessShort => 'You cannot reduce your own access.';

  @override
  String get mbrLastSupervisorRole =>
      'Last active supervisor: their role cannot change until another one has been appointed.';

  @override
  String get mbrDeactivate => 'Deactivate this member';

  @override
  String get mbrReactivate => 'Reactivate this member';

  @override
  String get mbrRemoveFromOrg => 'Remove from the organisation';

  @override
  String get mbrThisMember => 'This member';

  @override
  String get mbrFarms => 'Farms';

  @override
  String get mbrSupervisorSeesAll =>
      'A supervisor sees all of their organisation’s farms, attached or not.';

  @override
  String get mbrSeesCheckedOnly =>
      'This member only sees the farms ticked here.';

  @override
  String get teamLoading => 'Loading your team';

  @override
  String get teamContextUnavailableTitle => 'Context unavailable';

  @override
  String get teamContextUnavailable =>
      'Your organisation could not be determined. Check your connection and try again.';

  @override
  String get teamNoOrgTitle => 'No organisation';

  @override
  String get teamNoOrgPlatform =>
      'Your account administers the Wousson platform. It is not attached to any customer organisation, so it has no team to show.';

  @override
  String get teamNoOrg =>
      'Your account is not attached to any active organisation. Contact your farm’s supervisor.';

  @override
  String get teamMembersLoading => 'Loading members';

  @override
  String get teamMembersUnavailableTitle => 'Members unavailable';

  @override
  String get teamMembersUnavailable => 'The list could not be loaded.';

  @override
  String get teamNoMemberTitle => 'No members';

  @override
  String teamInviteColleagues(String organisation) {
    return 'Invite your colleagues to join $organisation.';
  }

  @override
  String get teamYourOrganisation => 'your organisation';

  @override
  String get teamNoActiveMember => 'Your organisation has no active members.';

  @override
  String get teamInviteMember => 'Invite a member';

  @override
  String get teamInvite => 'Invite';

  @override
  String get teamMemberOne => '1 member';

  @override
  String teamMembersMany(int count) {
    return '$count members';
  }

  @override
  String teamMemberSince(String date) {
    return 'Member since $date';
  }

  @override
  String get teamInvitations => 'Invitations';

  @override
  String get teamNothingToPurge => 'No invitation to clear.';

  @override
  String get teamPurgedOne => '1 invitation cleared.';

  @override
  String teamPurgedMany(int count) {
    return '$count invitations cleared.';
  }

  @override
  String get teamPurgeFailedAction => 'Clearing failed.';

  @override
  String teamPurgeClosed(int count) {
    return 'Clear the $count closed ones';
  }

  @override
  String teamInvitationExpires(String role, String date) {
    return '$role, expires on $date';
  }

  @override
  String get teamRevoke => 'Revoke';

  @override
  String get payStatusPending => 'Pending';

  @override
  String get payStatusProcessing => 'Processing';

  @override
  String get payStatusSucceeded => 'Paid';

  @override
  String get payStatusFailed => 'Failed';

  @override
  String get payStatusCancelled => 'Cancelled';

  @override
  String get payStatusRefunded => 'Refunded';

  @override
  String get payStatusExpired => 'Expired';

  @override
  String get billPrepareFailed => 'The payment could not be prepared.';

  @override
  String get billPrepareFailedAction => 'The payment could not be prepared.';

  @override
  String get billLoading => 'Loading the subscription';

  @override
  String get billUnavailableTitle => 'Subscription unavailable';

  @override
  String get billUnavailableDescription =>
      'Your subscription status could not be read. Check your connection, then try again.';

  @override
  String get billChooseMethod => 'Choose a payment method';

  @override
  String get billPayTitle => 'Pay your subscription';

  @override
  String get billOnlineClosed =>
      'Online payment is not open yet. To pay for or extend your subscription, contact the Wousson team: the period is extended as soon as the payment is received.';

  @override
  String billMethodUnavailable(String method) {
    return '$method, unavailable';
  }

  @override
  String billMethodPrice(String method, String price) {
    return '$method, $price';
  }

  @override
  String billPerMonthExclTax(String price) {
    return '$price excl. VAT per month';
  }

  @override
  String get billMobileBrowserHint =>
      'Payment opens in your phone’s browser, on a secure page.';

  @override
  String get billConfirmingTitle => 'Payment awaiting confirmation';

  @override
  String get billConfirmingBody =>
      'We are waiting for the payment service to confirm. Your subscription will update as soon as it arrives, usually within a few seconds.';

  @override
  String get billConfirmingLong =>
      'Confirmation is taking longer than usual. You can leave this screen: the subscription will update as soon as the payment is confirmed.';

  @override
  String get billCheckAgain => 'Check again';

  @override
  String get billConfirmedTitle => 'Payment confirmed';

  @override
  String get billConfirmedBody =>
      'Your subscription is up to date. Data entry is open.';

  @override
  String get billOfflineTitle => 'Connection lost';

  @override
  String get billOfflineBody =>
      'We cannot check your payment: the network is down. If it went through, it is not lost. Check again once you are back online.';

  @override
  String get billOverlayUnavailable =>
      'The payment page could not open. Check your connection and disable any ad blocker, then try again.';

  @override
  String get billDeclined =>
      'The payment did not go through. You can try again.';

  @override
  String get billDismiss => 'Close';

  @override
  String get billExemptTitle => 'Complimentary access';

  @override
  String get billExemptBody =>
      'Your organisation has complimentary access granted by the Wousson team. No payment is requested and data entry stays open.';

  @override
  String get billManage => 'Manage my subscription';

  @override
  String get billManageHint =>
      'Card, invoices, plan changes and cancellation are managed on a secure payment page.';

  @override
  String get billPortalFailedAction =>
      'The management page could not be opened.';

  @override
  String get billPastDue => 'Payment declined';

  @override
  String billGraceUntil(String date) {
    return 'Data entry stays open until $date. Update your card to avoid suspension.';
  }

  @override
  String get billInvoice => 'Invoice';

  @override
  String billTrialUntil(String date) {
    return 'Trial until $date';
  }

  @override
  String get billNoneTitle => 'No subscription';

  @override
  String get billNoneDescription =>
      'Your organisation has no subscription yet. Data entry remains open.';

  @override
  String get billSubscription => 'Subscription';

  @override
  String get billEntrySuspended => 'Data entry suspended';

  @override
  String get billActive => 'Active';

  @override
  String billPeriodEnded(String date) {
    return 'Period ended on $date';
  }

  @override
  String billValidUntil(String date) {
    return 'Valid until $date';
  }

  @override
  String get billNoRenewal =>
      'You asked not to renew. The current period runs to its end.';

  @override
  String get billDataReadable =>
      'Your data stays available. Pay to reopen data entry.';

  @override
  String get billHistory => 'History';

  @override
  String get billSeeHistory => 'Payment history';

  @override
  String get billHistoryEmptyTitle => 'No payments';

  @override
  String get billHistoryEmptyBody =>
      'Your subscription payments will appear here.';

  @override
  String get navSubscriptionHistory => 'Payment history';

  @override
  String get docInvoice => 'Invoice';

  @override
  String get docReceipt => 'Receipt';

  @override
  String get docEntryVoucher => 'Goods received note';

  @override
  String get docExitVoucher => 'Goods issued note';

  @override
  String get docInvoiceHeading => 'INVOICE';

  @override
  String get docReceiptHeading => 'PAYMENT RECEIPT';

  @override
  String get docEntryHeading => 'GOODS RECEIVED NOTE';

  @override
  String get docExitHeading => 'GOODS ISSUED NOTE';

  @override
  String get docDraftSale =>
      'This sale is a draft: it has no invoice number yet. Confirm it first.';

  @override
  String get docCustomer => 'Customer';

  @override
  String get docCashCustomer => 'Cash customer';

  @override
  String get docTotal => 'Total';

  @override
  String get docAmountPaid => 'Amount paid';

  @override
  String get docAmountDue => 'Amount due';

  @override
  String get docSettled => 'Paid in full, nothing due';

  @override
  String get docObservation => 'Remarks';

  @override
  String get docNoReceiptNumber => 'This payment has no receipt number.';

  @override
  String get docReceivedFrom => 'Received from';

  @override
  String docPaymentForSaleOf(String date) {
    return 'Payment for the sale of $date';
  }

  @override
  String docPaymentForInvoice(String number) {
    return 'Payment of invoice $number';
  }

  @override
  String get docAmountReceived => 'Amount received';

  @override
  String get docPaymentMethod => 'Payment method';

  @override
  String get docReference => 'Reference';

  @override
  String get docVoucherBeforeNumbering =>
      'This movement predates the numbering of notes: it has none.';

  @override
  String get docMovementValue => 'Movement value';

  @override
  String get docNature => 'Type';

  @override
  String get docCorrection => 'Correction';

  @override
  String get docCancelledEarlier => 'Cancels an earlier movement';

  @override
  String get docEnteredBy => 'Entered by';

  @override
  String get docReason => 'Reason';

  @override
  String docDateOn(String date) {
    return 'Date: $date';
  }

  @override
  String docTaxId(String value) {
    return 'Tax ID (NIF): $value';
  }

  @override
  String docTradeRegister(String value) {
    return 'Trade register (RCCM): $value';
  }

  @override
  String docTaxRegime(String value) {
    return 'Tax regime: $value';
  }

  @override
  String get docFarm => 'Farm';

  @override
  String get docRecipient => 'Recipient';

  @override
  String get docDesignation => 'Description';

  @override
  String get docQuantity => 'Quantity';

  @override
  String get docUnitPrice => 'Unit price';

  @override
  String get docAmount => 'Amount';

  @override
  String get docSignCustomer => 'The customer';

  @override
  String get docSignDeliverer => 'Delivered by';

  @override
  String get docSignReceiver => 'Received by';

  @override
  String get docSignFarm => 'For the farm';

  @override
  String docPageOf(int page, int pages) {
    return 'Page $page of $pages';
  }

  @override
  String get docMissingLegalName => 'the registered name';

  @override
  String get docMissingTaxId => 'the tax ID (NIF)';

  @override
  String get docMissingTradeRegister => 'the trade register number (RCCM)';

  @override
  String get docMissingAddress => 'the address';

  @override
  String get docPreparing => 'Preparing…';

  @override
  String get docNoIssuer =>
      'No organisation is attached to this account: there is no issuer to print on the document.';

  @override
  String get docIncompleteMentions => 'Incomplete legal details';

  @override
  String docMissingMentions(String items) {
    return 'Document issued without $items: “Xxxxx” appears instead. Complete them in Settings, Company section: without them, the document is not legally valid.';
  }

  @override
  String get docIssueFailedAction => 'The document could not be issued.';

  @override
  String docAnd(String first, String last) {
    return '$first and $last';
  }

  @override
  String get platRepoOpenFailed =>
      'The customer could not be opened. Try again.';

  @override
  String get platRepoUnreadable =>
      'The customer may have been opened, but the server’s response could not be read. Check the customer list before trying again.';

  @override
  String get platNoNameAccount => 'Unnamed account';

  @override
  String get platFarmOne => '1 farm';

  @override
  String platFarmsMany(int count) {
    return '$count farms';
  }

  @override
  String platFarmsAndMembers(String farms, String members) {
    return '$farms, $members';
  }

  @override
  String get platFarmCreateFailedAction => 'The farm could not be created.';

  @override
  String get platNewFarm => 'New farm';

  @override
  String get platFarmName => 'Farm name';

  @override
  String get platFarmNameRequired => 'The farm name is required.';

  @override
  String get platCreateFarm => 'Create the farm';

  @override
  String get platLegalSaveFailedAction =>
      'The legal identity could not be saved.';

  @override
  String get platLegalIdentity => 'Legal identity';

  @override
  String platLegalIntro(String organisation) {
    return 'These details are printed at the top of $organisation’s invoices, receipts and notes. As long as the registered name, tax ID (NIF), trade register number (RCCM) and address are missing, the customer cannot issue any document.';
  }

  @override
  String get platLegalName => 'Registered name';

  @override
  String get platLegalNameHelper =>
      'As it appears in the trade register (RCCM).';

  @override
  String get platLegalForm => 'Legal form';

  @override
  String get platLegalFormHelper => 'Sole proprietorship, SARLU, SARL, GIE.';

  @override
  String get platTaxIdHelper => 'Tax identification number.';

  @override
  String get platTaxRegime => 'Tax regime';

  @override
  String get platTaxRegimeHelper => 'As notified by the tax office.';

  @override
  String get platAddress => 'Address';

  @override
  String get platEmail => 'Email';

  @override
  String get platClientLoading => 'Loading the customer';

  @override
  String get platClientUnavailableTitle => 'Customer unavailable';

  @override
  String get platClientUnavailable =>
      'The record could not be read. Check your connection, then try again.';

  @override
  String get platClientNotFoundTitle => 'Customer not found';

  @override
  String get platClientNotFound =>
      'This organisation no longer exists, or you do not have access to it.';

  @override
  String get platNoFarmInOrg =>
      'No farm. An organisation without a farm cannot record anything.';

  @override
  String get platDeleteOrganisation => 'Delete this organisation';

  @override
  String get platFarm => 'Farm';

  @override
  String get platNameEmpty => 'The name cannot be empty.';

  @override
  String get platNameSaveFailedAction => 'The name could not be saved.';

  @override
  String get platOrganisationName => 'Organisation name';

  @override
  String get platOrganisationNameHelper =>
      'It appears on documents and in billing. Changing it does not rename any farm.';

  @override
  String get platEdit => 'Edit';

  @override
  String get platComplete => 'Complete';

  @override
  String get platCanIssue => 'This customer can issue legally valid documents.';

  @override
  String platCannotIssue(String items) {
    return 'No document can be issued: $items is missing.';
  }

  @override
  String get platSupervisor => 'Supervisor';

  @override
  String get platSupervisorSubtitle =>
      'Runs the organisation and invites its team';

  @override
  String get platNoActiveSupervisor =>
      'No active supervisor. Nobody can invite people or run this organisation.';

  @override
  String get platReinviteSupervisor => 'Re-invite the supervisor';

  @override
  String get platActive => 'Active';

  @override
  String get platDisabled => 'Disabled';

  @override
  String get platCopyAddress => 'Copy the address';

  @override
  String get platAddressCopied => 'Address copied';

  @override
  String get platDeactivate => 'Deactivate';

  @override
  String get platReactivate => 'Reactivate';

  @override
  String get platFarmActive => 'Active';

  @override
  String get platFarmClosed => 'Closed';

  @override
  String get platRename => 'Rename';

  @override
  String get platClose => 'Close';

  @override
  String get platReopen => 'Reopen';

  @override
  String get platDelete => 'Delete';

  @override
  String get platOrganisation => 'Organisation';

  @override
  String get platClientsLoading => 'Loading customers';

  @override
  String get platOrgsUnavailableTitle => 'Organisations unavailable';

  @override
  String get platOrgsUnavailable => 'The customer list could not be loaded.';

  @override
  String get platNoClientTitle => 'No customers';

  @override
  String get platNoClient =>
      'Open a first customer organisation: its farm and its supervisor will be created with it.';

  @override
  String get platClientOrgOne => '1 customer organisation';

  @override
  String platClientOrgsMany(int count) {
    return '$count customer organisations';
  }

  @override
  String get platSeeFarmsAndSupervisor => 'See the farms and the supervisor';

  @override
  String get platNoActiveSupervisorShort =>
      'No active supervisor. Nobody can invite people into this organisation.';

  @override
  String get platDeleteFailedAction => 'Deletion failed.';

  @override
  String get platDeleteForever => 'Delete permanently';

  @override
  String get platDeleteFarmWarning =>
      'All of this farm’s collections, sales, expenses, stock movements and flock movements will be erased. Nothing can be restored.';

  @override
  String get platDeleteOrgWarning =>
      'This organisation, its farms and all their records will be erased. Members’ accounts remain, their membership does not. Nothing can be restored.';

  @override
  String get platRetypeFarmName => 'Type the farm’s name to confirm.';

  @override
  String get platRetypeOrgName => 'Type the organisation’s name to confirm.';

  @override
  String get platExactName => 'Exact name';

  @override
  String get platFarmsLoading => 'Loading farms';

  @override
  String get platFarmsUnavailableTitle => 'Farms unavailable';

  @override
  String get platListUnavailable =>
      'The list could not be read. Check your connection, then try again.';

  @override
  String get platNoFarmTitle => 'No farm';

  @override
  String get platNoFarmYet =>
      'No customer organisation has a farm yet. Open one from an organisation’s record.';

  @override
  String get platFarmsOnPlatformOne => '1 farm on the platform';

  @override
  String platFarmsOnPlatformMany(int count) {
    return '$count farms on the platform';
  }

  @override
  String get platPayment => 'Payment';

  @override
  String get platNoSupervisor => 'No supervisor';

  @override
  String get platNoSubscription => 'No subscription';

  @override
  String get platFarmActiveLong => 'Active farm';

  @override
  String get platFarmClosedLong => 'Closed farm';

  @override
  String get platSubUpToDate => 'Up to date';

  @override
  String get platSubTrial => 'Trial period';

  @override
  String get platSubLate => 'Overdue';

  @override
  String get platSubCancelled => 'Cancelled';

  @override
  String get platSubActive => 'Active';

  @override
  String get platSubUnpaid => 'Unpaid';

  @override
  String get platSubsLoading => 'Loading subscriptions';

  @override
  String get platSubsUnavailableTitle => 'Subscriptions unavailable';

  @override
  String get platNoSubYet =>
      'No customer organisation has a recorded subscription yet.';

  @override
  String get platReadOnly =>
      'Read only. A subscription changes when a payment goes through, never from this screen.';

  @override
  String get platUnnamedOrg => 'Unnamed organisation';

  @override
  String get platTrial => 'Trial';

  @override
  String platPeriodUntil(String date) {
    return 'Current period until $date';
  }

  @override
  String get platAuditLoading => 'Loading the log';

  @override
  String get platAuditUnavailableTitle => 'Log unavailable';

  @override
  String get platAuditUnavailable =>
      'The audit log could not be read. Check your connection, then try again.';

  @override
  String get platAuditEmptyTitle => 'Empty log';

  @override
  String get platAuditEmpty => 'No logged entry yet.';

  @override
  String get platAuditTitle => 'Audit log';

  @override
  String platAuditLatest(int count) {
    return 'Latest $count entries';
  }

  @override
  String get platProvisionFailedAction =>
      'The organisation could not be created.';

  @override
  String get platOpenClient => 'Open a customer';

  @override
  String get platProvisionIntro =>
      'The organisation, its first farm and its supervisor’s invitation are created together.';

  @override
  String get platOrgNameHint => 'Coyah poultry farm';

  @override
  String get platNameRequired => 'The name is required.';

  @override
  String get platFirstFarm => 'First farm';

  @override
  String get platFirstFarmHelper =>
      'Optional. The supervisor will be able to create more.';

  @override
  String get platSupervisorAddress => 'Supervisor’s address';

  @override
  String get platSupervisorAddressHelper =>
      'They will receive an invitation and manage their team.';

  @override
  String get platOpenTheClient => 'Open the customer';

  @override
  String platOrgOpened(String organisation) {
    return '$organisation is open';
  }

  @override
  String platProvisionEmailSent(String email) {
    return 'An email has been sent to $email. It contains the link to join their organisation as supervisor.';
  }

  @override
  String get platLinkShownOnce => 'This link will not be shown again.';

  @override
  String get platReinviteFailedAction => 'The invitation could not be sent.';

  @override
  String get platReinviteRevokes =>
      'The previous invitation for this address is revoked: its link stops working as soon as the new one is sent.';

  @override
  String get platAddressRequired => 'The address is required.';

  @override
  String get platAddressInvalid => 'This address is not valid.';

  @override
  String get platInvitationCreatedNotSent =>
      'Invitation created, email not sent';

  @override
  String platReinviteEmailSent(String email, String organisation) {
    return 'An email has been sent to $email. It carries the link that will let them join $organisation as supervisor.';
  }

  @override
  String get authNoSession => 'no session in the response';

  @override
  String get billUnexpectedResponse =>
      'unexpected response from the payment service';

  @override
  String get errorServerGeneric => 'The server refused the operation.';

  @override
  String get signInCreateAccount => 'Create an account';

  @override
  String get signupTitle => 'Create your account';

  @override
  String get signupTrialHint => '14-day trial, no card required.';

  @override
  String signupPasswordTooShort(int count) {
    return 'At least $count characters.';
  }

  @override
  String get signupAcceptTerms =>
      'I accept the terms of use and the privacy policy.';

  @override
  String get signupAcceptRequired =>
      'Accept the terms of use to create your account.';

  @override
  String get signupButton => 'Create my account';

  @override
  String get signupHaveAccount => 'I already have an account';

  @override
  String get signupSentTitle => 'Check your inbox';

  @override
  String signupSentMessage(String email) {
    return 'If $email does not have a confirmed account yet, a confirmation link has just been sent. Open it, then sign in with your password.';
  }

  @override
  String get signupTermsOutdated =>
      'The terms of use changed while you were filling in the form. Read them again, then accept them.';

  @override
  String get signupPasswordRefused =>
      'This password is refused. Choose another one.';

  @override
  String get signupNotSentAction => 'The sign-up could not be sent.';

  @override
  String get signupNotSentLater =>
      'The sign-up could not be completed. Try again in a moment.';

  @override
  String get signupConfirming => 'Confirming your address…';

  @override
  String get signupConfirmedTitle => 'Address confirmed';

  @override
  String get signupConfirmedMessage =>
      'Sign in with your password to create your farm.';

  @override
  String get signupInvalidLink =>
      'This link has expired or has already been used. Sign in: if your address is already confirmed, you will get in. Otherwise, sign up again with the same address and a new link will be sent.';

  @override
  String get signupConfirmFailedAction => 'The confirmation failed.';

  @override
  String get signupConfirmLater =>
      'The confirmation could not be completed. Try again in a moment.';

  @override
  String get legalTitle => 'Terms of use';

  @override
  String get legalMessage =>
      'To continue, read and accept the current terms of use and privacy policy.';

  @override
  String get legalAccept => 'I accept';

  @override
  String get onboardingTitle => 'Your farm';

  @override
  String get onboardingHint =>
      'Three names, and you can start recording. Your 14-day trial starts now.';

  @override
  String get onboardingFullName =>
      'Your name, as it will appear on your records';

  @override
  String get onboardingOrganizationName => 'Name of your business';

  @override
  String get onboardingFarmName => 'Farm name';

  @override
  String get onboardingFieldRequired => 'This field is required.';

  @override
  String get onboardingCreate => 'Start';

  @override
  String get onboardingCreateFailedAction => 'The farm could not be created.';

  @override
  String get firstStepsTitle => 'First steps';

  @override
  String get firstStepsSubtitle =>
      'Two actions, and your indicators start filling in.';

  @override
  String get firstStepsFlock => 'Record your starting flock';

  @override
  String get firstStepsCollection => 'Enter your first collection';

  @override
  String get firstStepsTeam => 'Invite your team';

  @override
  String get firstStepsOptional => 'Optional, if someone records with you';

  @override
  String get subBannerTrialOverTitle => 'Your trial has ended';

  @override
  String get subBannerLapsedTitle => 'Your subscription has lapsed';

  @override
  String get subBannerLockedPay =>
      'Your data stays readable. Data entry resumes as soon as payment arrives: message us or call us.';

  @override
  String get subBannerLockedTellManager =>
      'Your data stays readable. Data entry will resume once your organisation’s supervisor has paid the subscription.';

  @override
  String get subBannerPastDueTitle => 'The last payment was declined';

  @override
  String subBannerGracePay(String date) {
    return 'Data entry stays open until $date. Update your card from the subscription page.';
  }

  @override
  String subBannerGraceTellManager(String date) {
    return 'Data entry stays open until $date. Your organisation’s supervisor needs to update the payment.';
  }

  @override
  String get subBannerSeeSubscription => 'See the subscription';

  @override
  String get subBannerWhatsapp => 'Message on WhatsApp';

  @override
  String get subBannerWhatsappMessage =>
      'Hello, I would like to pay my Wousson subscription.';

  @override
  String get subBannerCall => 'Call';

  @override
  String get subBannerTrialLastDay => 'Last day of your trial.';

  @override
  String subBannerTrialDaysLeft(int days) {
    return '$days days of trial left.';
  }

  @override
  String get signupTooManyRequests =>
      'Too many requests for this address. Wait a few minutes, then try again.';

  @override
  String get signInWelcome => 'Welcome to Wousson';

  @override
  String get signInPrompt => 'Sign in to access your workspace.';

  @override
  String get homeHello => 'Hello';

  @override
  String get homeIntro => 'Here is how your farm is doing today.';

  @override
  String homeEggsOn(String day) {
    return 'Eggs on $day';
  }

  @override
  String get homeVsDayBefore => 'compared with the day before';

  @override
  String get homeVsWeekBefore => 'compared with last week';

  @override
  String get homeNoComparison => 'Nothing to compare with';

  @override
  String get homeHeadcount => 'Headcount';

  @override
  String get homeProduction => 'Egg production';

  @override
  String get homeLast7Days => 'Last 7 days';

  @override
  String get homeNoCollectionInWindow => 'No collection over this period.';

  @override
  String get homeChartLabel => 'Eggs produced and laying rate, day by day';

  @override
  String get homeFinance => 'Finances';

  @override
  String get homeSeeDetail => 'See details';

  @override
  String get homeActivities => 'Recent activity';

  @override
  String get homeNoActivity => 'Nothing recorded yet.';

  @override
  String get homeActCollection => 'Egg collection';

  @override
  String homeEggsCount(String eggs) {
    return '$eggs eggs';
  }

  @override
  String get homeYesterday => 'Yesterday';

  @override
  String get signInNewHere => 'New to Wousson?';

  @override
  String get homePeriod => 'Period';

  @override
  String get homeVsSamePeriodLastMonth =>
      'compared with the same days last month';

  @override
  String get homeVsSamePeriodLastYear =>
      'compared with the same period last year';

  @override
  String homeDeathsIn(String count, String period) {
    return '$count deaths $period';
  }

  @override
  String homeOneDeathIn(String period) {
    return '1 death $period';
  }

  @override
  String homeNoDeathsIn(String period) {
    return 'No deaths $period';
  }

  @override
  String homeEggsIn(String period) {
    return 'Eggs produced, $period';
  }

  @override
  String homeMarginIn(String period) {
    return 'Margin, $period';
  }

  @override
  String homeTrayCostIn(String period) {
    return 'Cost per tray, $period';
  }

  @override
  String get stocksItemsCount => 'Items';

  @override
  String get stocksAlertsCount => 'Stock alerts';

  @override
  String get stocksRecentExitsCount => 'Exits over 7 days';

  @override
  String get invReason => 'Reason';

  @override
  String get invAllReasons => 'All reasons';

  @override
  String get invPeriod => 'Period';

  @override
  String get invPeriod7 => 'Last 7 days';

  @override
  String get invPeriod30 => 'Last 30 days';

  @override
  String get invPeriod90 => 'Last 90 days';

  @override
  String get invPeriodAll => 'Full history';

  @override
  String get invExitsNoMatch => 'No exit matches these filters.';

  @override
  String invExitsNoneShown(int total) {
    return 'No exit shown out of $total';
  }

  @override
  String invExitsShowingOne(int from, int to, int total) {
    return 'Showing $from to $to of $total exit';
  }

  @override
  String invExitsShowingMany(int from, int to, int total) {
    return 'Showing $from to $to of $total exits';
  }

  @override
  String invExitsLimit(int count) {
    return 'Only the $count most recent exits are loaded.';
  }

  @override
  String invExceedsStock(String requested, String available, String unit) {
    return 'The requested quantity ($requested $unit) exceeds the available stock ($available $unit).';
  }

  @override
  String get homeCardEggs => 'Eggs produced';

  @override
  String get homeCardLaying => 'Laying rate';

  @override
  String get homeCardHeadcount => 'Headcount';

  @override
  String get homeCardMargin => 'Margin';

  @override
  String get homeCardProduction => 'Egg production';

  @override
  String get homeCardFinance => 'Finances';

  @override
  String get homeCardWatch => 'Keep an eye on';

  @override
  String get homeCardTrayCost => 'Cost per tray';

  @override
  String get homeCardActivity => 'Recent activity';

  @override
  String get homeCustomize => 'Customize';

  @override
  String get homeCustomizeTitle => 'Customize the home page';

  @override
  String get homeCustomizeHint =>
      'Tick the cards to show, and drag them to set their order.';

  @override
  String get homeCustomizeReset => 'Restore the original order';

  @override
  String get homeCustomizeAtLeastOne => 'Keep at least one card visible.';

  @override
  String get homeCustomizeSaveFailedAction =>
      'The home page layout could not be saved.';

  @override
  String get homeCustomizeMove => 'Move';

  @override
  String get invMvOpening => 'Opening stock';

  @override
  String get stkDetailTitle => 'Movement details';

  @override
  String get stkDirection => 'Direction';

  @override
  String get stkEntry => 'Entry';

  @override
  String get stkExit => 'Exit';

  @override
  String get stkDestination => 'Given to';

  @override
  String get stkOccurredOn => 'Movement date';

  @override
  String get stkRecordedAt => 'Recorded on';

  @override
  String get stkOrigin => 'Origin';

  @override
  String get stkOriginExpense => 'Expense';

  @override
  String get stkOriginManual => 'Manual';

  @override
  String get stkAuthor => 'Recorded by';

  @override
  String get stkUnitCost => 'Unit cost';

  @override
  String stkPerUnit(String amount, String unit) {
    return '$amount per $unit';
  }

  @override
  String get stkNote => 'Note or reason';

  @override
  String get stkVoucher => 'Voucher';

  @override
  String get stkLinked => 'Linked movements';

  @override
  String get stkFromExpenseHint =>
      'This movement comes from an expense. Correct or cancel it from Expenses, which remains the accounting reference.';

  @override
  String get stkSeeExpense => 'Open expenses';

  @override
  String get stkCorrect => 'Correct';

  @override
  String get stkCancel => 'Cancel the movement';

  @override
  String stkCancellationOf(String reason) {
    return 'Cancellation: $reason';
  }

  @override
  String stkCorrectionOf(String reason) {
    return 'Correction: $reason';
  }

  @override
  String get stkPurchaseFromExpense => 'Purchase from an expense';

  @override
  String get stkStatusCorrected => 'Corrected';

  @override
  String get stkStatusCancelled => 'Cancelled';

  @override
  String stkPackagingContainer(
    String count,
    String containers,
    String size,
    String unit,
  ) {
    return '$count $containers of $size $unit';
  }

  @override
  String get stkBags => 'Bags';

  @override
  String get stkCans => 'Cans';

  @override
  String get stkLinkedPurchase => 'Linked purchase';

  @override
  String get stkTotalAmount => 'Total amount';

  @override
  String get stkPackaging => 'Packaging';

  @override
  String get stkReceived => 'Quantity received';

  @override
  String get stkStatus => 'Status';

  @override
  String get stkExpenseCancelled => 'Expense cancelled';

  @override
  String get stkOriginal => 'Original entry';

  @override
  String get stkCancelTitle => 'Cancel this movement';

  @override
  String get stkCorrectTitle => 'Correct this movement';

  @override
  String get stkCancelExplanation =>
      'The movement stays in the history, marked cancelled. A reverse movement offsets its current effect, corrections included. A movement can be cancelled only once.';

  @override
  String get stkCorrectExplanation =>
      'Enter the actual quantity. The difference is recorded in a linked movement; the original entry stays as it was.';

  @override
  String stkRealQuantity(String unit) {
    return 'Actual quantity ($unit)';
  }

  @override
  String get stkJustification => 'Reason';

  @override
  String get stkJustificationRequired => 'Required: it stays in the history.';

  @override
  String get stkCancelFailedAction => 'The cancellation could not be saved.';

  @override
  String get stkCorrectFailedAction => 'The correction could not be saved.';

  @override
  String get stkAll => 'All';

  @override
  String get stkEntries => 'Entries';

  @override
  String get stkExits => 'Exits';

  @override
  String get stkHistoryTitle => 'Movement history';

  @override
  String get stkHistorySubtitle => 'Entries and exits, most recent first';

  @override
  String get stkSearch => 'Search an item or a note';

  @override
  String get stkAllItems => 'All items';

  @override
  String get stkShowMore => 'Show more';

  @override
  String stkRecordedOn(String date) {
    return 'recorded $date';
  }

  @override
  String get stocksPageSubtitle => 'Stock management, entries and exits';

  @override
  String get stkSelectedItem => 'Selected item';

  @override
  String get stkSeeDetail => 'Details and history';

  @override
  String get stkNoMovementYet => 'No movement recorded yet.';

  @override
  String get stkNoMatch => 'No movement matches these filters.';

  @override
  String get finOptional => 'Optional.';

  @override
  String get finFeedPurchaseIncomplete =>
      'Choose the item and describe what was delivered.';

  @override
  String get finFeedCorrectionHelper =>
      'Required. A different quantity is recorded in stock as a difference; changing only the amount leaves stock untouched.';

  @override
  String get finFeedPurchaseSave => 'Save, the feed enters stock';

  @override
  String get finFeedItem => 'Feed item';

  @override
  String get finFeedPackaging => 'Delivered as';

  @override
  String finFeedQuantity(String unit) {
    return 'Quantity ($unit)';
  }

  @override
  String get finFeedContainerCount => 'Number of containers';

  @override
  String finFeedContainerSize(String unit) {
    return 'Size of each ($unit)';
  }

  @override
  String get finFeedContainerSizeHelper => 'A common size, or another one.';

  @override
  String get finFeedReceivedUnknown => 'Quantity received: to be completed.';

  @override
  String finFeedReceived(String quantity) {
    return 'Will enter stock: $quantity';
  }

  @override
  String get finFeedUnitCostUnknown => 'Unit cost: enter the amount.';

  @override
  String finFeedUnitCost(String cost) {
    return 'Unit cost: $cost';
  }

  @override
  String get finFeedCancelExplanation =>
      'The expense stays in the journal, cancelled. Stock gives back what the purchase brought in, which is refused if the feed has already been used. A cancellation happens once and cannot be undone.';

  @override
  String get delTitle => 'Delete the organisation';

  @override
  String get delExplain =>
      'All farms and all records of the organisation will be erased, with no way back.';

  @override
  String delExplainDelay(int days) {
    return 'After your request, you have $days days to cancel it.';
  }

  @override
  String get delAction => 'Request deletion';

  @override
  String get delPasswordPrompt => 'Enter your password to confirm the request.';

  @override
  String get delPassword => 'Password';

  @override
  String get delConfirm => 'Confirm the request';

  @override
  String get delPasswordWrong => 'Incorrect password.';

  @override
  String delPending(String date) {
    return 'Deletion has been requested. The organisation will be erased from $date.';
  }

  @override
  String get delCancelAction => 'Cancel the request';

  @override
  String get delCancelled => 'The deletion request has been cancelled.';

  @override
  String get delStatusFailedAction =>
      'The state of the request could not be read.';

  @override
  String get delRequestFailedAction => 'The request could not be sent.';

  @override
  String get delCancelFailedAction => 'The cancellation failed.';

  @override
  String get delBannerTitle => 'Deletion of the organisation requested';

  @override
  String delBannerManager(String date) {
    return 'All data will be erased from $date. You can still cancel.';
  }

  @override
  String delBannerMember(String date) {
    return 'All data will be erased from $date. Only the supervisor can cancel.';
  }

  @override
  String get delBannerSee => 'See the request';

  @override
  String get accDeleteTitle => 'Delete my account';

  @override
  String get accDeleteExplain =>
      'You leave the organisation, and your address, password, phone and photo are erased at once, with no way back. Your name stays on the records you entered.';

  @override
  String get accDeleteAction => 'Delete my account';

  @override
  String get accDeletePasswordPrompt =>
      'Enter your password to delete your account.';

  @override
  String get accDeleteConfirm => 'Delete permanently';

  @override
  String get accDeleteFailedAction => 'The account could not be deleted.';

  @override
  String get navSteering => 'Dashboard';

  @override
  String get navDashboard => 'Dashboard';

  @override
  String get notifDelete => 'Delete';

  @override
  String get notifDeleteFailed =>
      'The alert could not be deleted. Check your connection, then try again.';

  @override
  String get dashLoading => 'Loading the dashboard';

  @override
  String get dashUnavailableTitle => 'Dashboard unavailable';

  @override
  String get dashCustomers => 'Customers';

  @override
  String get dashCustomersTotal => 'Client accounts';

  @override
  String get dashNew30d => 'New in 30 days';

  @override
  String dashPrevious30d(int count) {
    return '$count in the previous 30 days.';
  }

  @override
  String get dashActivated => 'Activated';

  @override
  String get dashActive7d => 'Active in 7 days';

  @override
  String get dashActive30d => 'Active in 30 days';

  @override
  String get dashPaying => 'Paying';

  @override
  String get dashFarms => 'Open farms';

  @override
  String get dashMembers => 'Active members';

  @override
  String get dashCustomersNote =>
      'Activated: a first collection recorded. Active: at least one entry in the period.';

  @override
  String get dashSubscriptions => 'Subscriptions';

  @override
  String get dashTrialing => 'On trial';

  @override
  String get dashSubActive => 'Active';

  @override
  String get dashPastDue => 'Past due';

  @override
  String get dashLocked => 'Read-only';

  @override
  String get dashTrialsEnding => 'Trials ending within 7 days';

  @override
  String get dashCancelling => 'Scheduled cancellations';

  @override
  String get dashNoSubscription => 'No subscription';

  @override
  String get dashRevenueTitle => 'Sales';

  @override
  String dashRevenueIn(String currency) {
    return 'Sales in $currency';
  }

  @override
  String get dashMrr => 'Monthly recurring revenue';

  @override
  String get dashThisMonth => 'Collected this month';

  @override
  String get dashLastMonth => 'Collected last month';

  @override
  String get dashTotalCollected => 'Total collected';

  @override
  String dashPaymentsCount(int count) {
    return '$count payment(s) collected since launch. Below, the last twelve months.';
  }

  @override
  String get dashNoRevenue => 'No subscription payment collected yet.';

  @override
  String dashRefunds(int count) {
    return '$count refunded payment(s), not included in these totals.';
  }

  @override
  String get dashSignups => 'Sign-ups over twelve months';

  @override
  String get dashUsage => 'Usage over 30 days';

  @override
  String get dashUsageNote => 'Counts of entries, never their content.';

  @override
  String get dashCollections => 'Collections';

  @override
  String get dashLivestockEvents => 'Flock events';

  @override
  String get dashInventoryMovements => 'Stock movements';

  @override
  String get dashSales => 'Sales entered';

  @override
  String get dashExpenses => 'Expenses entered';

  @override
  String get dashRecentPayments => 'Latest payments';

  @override
  String get settingsTabCompany => 'Company';

  @override
  String get companyTitle => 'Company details';

  @override
  String get companyHint =>
      'These details appear at the top of your invoices, receipts and vouchers. An empty field prints as “Xxxxx”. Every change is kept in the log.';

  @override
  String get companyLoading => 'Loading company details…';

  @override
  String get companyUnavailable => 'Details unavailable';

  @override
  String get companyUnavailableDescription =>
      'The company details could not be loaded. Check your connection.';

  @override
  String companyMissing(String items) {
    return 'Still missing: $items. Your documents are not legally valid while they show “Xxxxx”.';
  }

  @override
  String get companySectionIdentity => 'LEGAL IDENTITY';

  @override
  String get companySectionContact => 'CONTACT';

  @override
  String get companyLegalName => 'Registered name';

  @override
  String get companyLegalForm => 'Legal form';

  @override
  String get companyLegalFormHint => 'For example: LLC, sole trader';

  @override
  String get companyTaxId => 'Tax identification number';

  @override
  String get companyTradeRegister => 'Trade register number';

  @override
  String get companyTaxRegime => 'Tax regime';

  @override
  String get companyAddress => 'Address';

  @override
  String get companyPhone => 'Phone';

  @override
  String get companyEmail => 'Email address';

  @override
  String get companySaved =>
      'Details saved. Your next documents will show them.';

  @override
  String get finCulledCount => 'Laying hens leaving the flock';

  @override
  String get finCulledCountHelper =>
      'They leave the flock with the sale. Cancelling the sale puts them back.';

  @override
  String get finEnterCulledCount =>
      'Enter how many laying hens leave the flock.';

  @override
  String get finFeedConsumed => 'Feed consumed';

  @override
  String get finOtherCosts => 'Other expenses';

  @override
  String get finRearingLine => 'Chick rearing';

  @override
  String get finCharges => 'Costs';

  @override
  String get finExpensesPaid => 'Expenses paid, feed purchases included';

  @override
  String get finFeedPurchasesInStock =>
      'Of which feed purchases put into stock';

  @override
  String finUnvaluedFeed(String quantity) {
    return '$quantity of feed used with no known purchase price: counted at zero. Enter a price on the opening stock to value it.';
  }

  @override
  String finCostBasis(String feed, String other) {
    return 'Feed counts when it is used, not when it is bought: $feed of feed, $other of other expenses.';
  }

  @override
  String feedRationSuggestion(String quantity, String unit, String birds) {
    return 'Daily ration: $quantity $unit for $birds';
  }

  @override
  String get invStateNoStockYet => 'No stock yet';

  @override
  String stkVoucherInRow(String number) {
    return 'Voucher $number: tap the row to print it';
  }

  @override
  String docDownloaded(String file) {
    return 'Document downloaded: $file. Open it to print or send it.';
  }

  @override
  String finEggStock(String trays) {
    return 'Eggs available on this date: $trays trays';
  }

  @override
  String get finEggStockExceeded =>
      'This sale exceeds the eggs collected: it cannot be saved. Reduce the quantity or record the collection first.';

  @override
  String get stkOriginAuto => 'Automatic ration';

  @override
  String get finBadgeCancelled => 'Cancelled';

  @override
  String get finProofTitle => 'Receipts';

  @override
  String get finProofOpen => 'View receipts';

  @override
  String get finProofAdd => 'Add a photo';

  @override
  String get finProofCamera => 'Take a photo';

  @override
  String get finProofGallery => 'Choose from gallery';

  @override
  String get finProofNone => 'No receipt for this expense.';

  @override
  String get finProofRemove => 'Remove';

  @override
  String get finProofRemoveConfirm =>
      'Remove this receipt? The removal is recorded in the log.';

  @override
  String get finProofTooLarge =>
      'This image is larger than 3 MB. Choose a lighter image.';

  @override
  String get finProofLimit => 'Five receipts at most per expense.';

  @override
  String get finProofClosedMonth =>
      'Month closed: receipts can still be added, but no longer removed.';

  @override
  String get finProofNotRemovable => 'This receipt cannot be removed.';

  @override
  String get finProofUploadFailed => 'The receipt could not be sent.';

  @override
  String get finProofRemoveFailed => 'The receipt could not be removed.';

  @override
  String get finProofLoadFailed =>
      'The receipts could not be read. Check your connection, then try again.';

  @override
  String finProofUnsent(int count) {
    return 'Expense saved. Photos not sent: $count. Add them from the expense list.';
  }

  @override
  String get filterWithoutProof => 'Without receipt';

  @override
  String get finExpAllHaveProof =>
      'Every expense in this period has its receipt.';

  @override
  String get navContacts => 'Contacts';

  @override
  String get ctcNew => 'New contact';

  @override
  String get ctcEdit => 'Edit contact';

  @override
  String get ctcSave => 'Save contact';

  @override
  String get ctcSaveFailed => 'The contact could not be saved.';

  @override
  String get ctcEnterName => 'Enter the name.';

  @override
  String get ctcChooseRole => 'A contact is a customer, a supplier, or both.';

  @override
  String get ctcPhoneInvalid =>
      'This number is not valid. Enter it with its country code, for example +224 622 12 34 56.';

  @override
  String ctcPhoneHelper(String code) {
    return 'A local number gets $code.';
  }

  @override
  String get ctcPhoneHelperNoCode => 'With the country code, for example +224.';

  @override
  String ctcPhoneShared(String name) {
    return 'This number is already on the contact “$name”. You can save anyway, or merge them from the contact book.';
  }

  @override
  String get ctcLocality => 'Town';

  @override
  String get ctcNotes => 'Comments';

  @override
  String get ctcRoleCustomer => 'Customer';

  @override
  String get ctcRoleSupplier => 'Supplier';

  @override
  String get ctcArchived => 'Archived';

  @override
  String ctcLinksSalesNamed(String name) {
    return 'Sales under the name “$name” will be linked to this contact.';
  }

  @override
  String ctcCreateNamed(String name) {
    return 'Create the contact “$name”';
  }

  @override
  String get ctcUnlink => 'Remove the contact';

  @override
  String get ctcCustomerHelper =>
      'Type the first letters. A credit sale needs a contact.';

  @override
  String get ctcCreditNeedsContact =>
      'An amount is still due: choose or create the customer’s contact.';

  @override
  String get ctcSearch => 'Search a name or a number';

  @override
  String get ctcFilterAll => 'All';

  @override
  String get ctcFilterCustomers => 'Customers';

  @override
  String get ctcFilterSuppliers => 'Suppliers';

  @override
  String get ctcFilterArchived => 'Archived';

  @override
  String get ctcUnavailableTitle => 'Contacts unavailable';

  @override
  String get ctcUnavailableDescription =>
      'The contact book could not be read. Check your connection, then try again.';

  @override
  String get ctcNone => 'No contacts';

  @override
  String get ctcNoneDescription =>
      'Customers and suppliers: create a contact here, or straight from a sale or an expense.';

  @override
  String get ctcNoMatch => 'No contact matches';

  @override
  String get ctcNoMatchDescription => 'Try another name, or remove a filter.';

  @override
  String get ctcFoundInSales => 'Customers found in your sales';

  @override
  String get ctcFoundInSalesHelp =>
      'These names were typed on sales. Tap one to create its contact: it will take over those sales.';

  @override
  String ctcSalesCount(int count) {
    return 'Sales: $count';
  }

  @override
  String ctcSalesAndDue(int count, String amount) {
    return 'Sales: $count. Still due: $amount';
  }

  @override
  String get ctcArchive => 'Archive';

  @override
  String get ctcRestore => 'Restore';

  @override
  String get ctcMerge => 'Merge with another contact';

  @override
  String ctcMergePick(String name) {
    return 'Which contact should be merged into “$name”?';
  }

  @override
  String ctcMergeConfirm(String absorbed, String kept) {
    return 'The sales and expenses of “$absorbed” will move to “$kept”, then “$absorbed” will disappear. This is final.';
  }

  @override
  String get ctcDelete => 'Delete the contact';

  @override
  String ctcDeleteConfirm(String name) {
    return 'Delete the contact “$name”?';
  }

  @override
  String get ctcDeleteLinked =>
      'This contact is linked to sales or expenses: it cannot be deleted. Archive it.';

  @override
  String get ctcAsCustomer => 'As a customer';

  @override
  String get ctcAsSupplier => 'As a supplier';

  @override
  String get ctcNoSales => 'No sale linked to this contact.';

  @override
  String get ctcNoExpenses => 'No expense linked to this contact.';

  @override
  String get ctcSalesHistory => 'Sales';

  @override
  String get ctcOutstanding => 'Still due';

  @override
  String get ctcTotalBought => 'Total bought';

  @override
  String get ctcLastSale => 'Last purchase';

  @override
  String get ctcAverageTrayPrice => 'Average tray price';

  @override
  String ctcAveragePricePer(String unit) {
    return 'Average price per $unit';
  }

  @override
  String ctcLastPricePer(String unit) {
    return 'Last price per $unit';
  }

  @override
  String get navContactCard => 'Contact card';

  @override
  String get remindAction => 'Remind';

  @override
  String get remindPreparing => 'Preparing…';

  @override
  String get remindNoPhone =>
      'Add a number to the contact card to remind this customer.';

  @override
  String get remindNothingDue => 'This customer owes nothing on your farms.';

  @override
  String get remindChooseChannel => 'Remind by';

  @override
  String get remindWhatsapp => 'WhatsApp';

  @override
  String get remindSms => 'SMS';

  @override
  String remindRecentWarning(String name) {
    return '$name was already reminded less than 24 hours ago. Remind anyway?';
  }

  @override
  String get remindAnyway => 'Remind anyway';

  @override
  String get remindFailed =>
      'The reminder could not be recorded. Nothing was opened.';

  @override
  String get remindOpenFailed =>
      'The reminder is recorded, but the messaging app did not open.';

  @override
  String remindGreeting(String name) {
    return 'Hello $name,';
  }

  @override
  String get remindIntro =>
      'Unless we are mistaken, the following remains to be paid:';

  @override
  String remindLine(String date, String farm, String amount) {
    return '$date, $farm: $amount';
  }

  @override
  String remindTotal(String amount) {
    return 'Total: $amount';
  }

  @override
  String get remindClosing =>
      'Please let us know when you will be able to pay.';

  @override
  String get remindWhenToday => 'today';

  @override
  String get remindWhenYesterday => 'yesterday';

  @override
  String remindWhenDays(int count) {
    return '$count days ago';
  }

  @override
  String remindLast(String when) {
    return 'Reminded $when';
  }

  @override
  String remindLastBy(String when, String author) {
    return 'Reminded $when by $author';
  }

  @override
  String get waSection => 'Enter by WhatsApp';

  @override
  String get waNotOpen => 'Entering data by WhatsApp is not open yet.';

  @override
  String get waUnreadable =>
      'Could not check whether a number is linked. Try again later.';

  @override
  String get waExplain =>
      'Link your WhatsApp number to record the collection, deaths or feed used by writing to Wousson, without opening the app.';

  @override
  String get waLink => 'Link my WhatsApp';

  @override
  String waCodeShown(String code) {
    return 'Your code: $code';
  }

  @override
  String get waCodeHelp =>
      'Send “WOUSSON” followed by the code from the WhatsApp to link, within 15 minutes. The button writes it for you.';

  @override
  String get waOpen => 'Open WhatsApp';

  @override
  String get waLinkedCheck => 'I have sent the code';

  @override
  String waLinkedTo(String phone) {
    return 'Linked to $phone';
  }

  @override
  String get waLinkedHelp =>
      'Write to Wousson on WhatsApp to record the collection, deaths or feed used. Every entry is confirmed before it is recorded.';

  @override
  String get waUnlink => 'Unlink this number';

  @override
  String get waFailed => 'The operation did not complete.';

  @override
  String get navWhatsapp => 'WhatsApp';

  @override
  String get waDeskLoading => 'Loading conversations';

  @override
  String get waDeskUnavailableTitle => 'Conversations unavailable';

  @override
  String get waDeskUnavailable =>
      'The WhatsApp conversations could not be read. Check your connection, then try again.';

  @override
  String get waDeskEmptyTitle => 'No conversations';

  @override
  String get waDeskEmpty =>
      'Messages received by the WhatsApp assistant will appear here.';

  @override
  String get waDeskStatusToHandle => 'To handle';

  @override
  String get waDeskStatusAuto => 'Automated';

  @override
  String get waDeskStatusClosed => 'Closed';

  @override
  String get waDeskLinked => 'Linked account';

  @override
  String waDeskUnmatched(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count messages not understood',
      one: '$count message not understood',
    );
    return '$_temp0';
  }

  @override
  String get waDeskMessagesLoading => 'Loading messages';

  @override
  String get waDeskMessagesUnavailableTitle => 'Messages unavailable';

  @override
  String get waDeskMessagesUnavailable =>
      'The messages could not be read. Check your connection, then try again.';

  @override
  String get waDeskMessagesEmpty => 'No messages in this conversation.';

  @override
  String get waDeskNotFoundTitle => 'Conversation not found';

  @override
  String get waDeskNotFound =>
      'It may have been deleted: nothing is kept beyond 90 days.';

  @override
  String get waDeskSourceUser => 'Contact';

  @override
  String get waDeskSourceBot => 'Bot';

  @override
  String get waDeskSourceAdmin => 'Wousson team';

  @override
  String get waDeskNotUnderstood => 'Not understood';

  @override
  String get waDeskClose => 'Close';

  @override
  String get waDeskCloseFailed => 'The conversation could not be closed.';

  @override
  String get waDeskReplyLabel => 'Your reply';

  @override
  String get waDeskSend => 'Send';

  @override
  String get waDeskWindowClosed =>
      'Window closed: the last message is more than 24 hours old. Reply by email.';

  @override
  String get waDeskReplyFailed => 'The reply could not be sent.';

  @override
  String get waDeskReplyForbidden => 'Reserved for the Wousson team.';

  @override
  String get waDeskReplySendFailed =>
      'WhatsApp did not accept the message. Try again in a moment.';

  @override
  String get expExport => 'Export';

  @override
  String get expMonthlyReportPdf => 'Monthly report (PDF)';

  @override
  String get expMonthCsv => 'Entries for the month (CSV)';

  @override
  String expYearCsv(int year) {
    return 'Entries for $year (CSV)';
  }

  @override
  String get expFailed => 'The export could not be prepared.';

  @override
  String get expStatement => 'Account statement';

  @override
  String expStatementAsOf(String date) {
    return 'As of $date';
  }

  @override
  String get expStatementHeading => 'ACCOUNT STATEMENT';

  @override
  String get expStatementSales => 'Unsettled sales';

  @override
  String get expStatementFile => 'statement';

  @override
  String get expMonthlyReportHeading => 'MONTHLY REPORT';

  @override
  String get expMonthlyReportFile => 'report';

  @override
  String get expLedgerFile => 'entries';

  @override
  String get expProvisional => 'Month not closed, figures are provisional.';

  @override
  String get expMonthFigures => 'Figures for the month';

  @override
  String get expNotAvailable => 'Not available';

  @override
  String get expTotal => 'Total';

  @override
  String get expKindSale => 'Sale';

  @override
  String get expKindPayment => 'Payment received';

  @override
  String get expKindExpense => 'Expense';

  @override
  String get expColType => 'Kind';

  @override
  String get expColDate => 'Date';

  @override
  String get expColFarm => 'Farm';

  @override
  String get expColCategory => 'Category';

  @override
  String get expColDescription => 'Description';

  @override
  String get expColParty => 'Customer or supplier';

  @override
  String get expColQuantity => 'Quantity';

  @override
  String get expColUnit => 'Unit';

  @override
  String get expColUnitPrice => 'Unit price';

  @override
  String get expColAmount => 'Amount';

  @override
  String get expColCurrency => 'Currency';

  @override
  String get expColStatus => 'Status';

  @override
  String get expColDocument => 'Document no.';

  @override
  String get expColMethod => 'Payment method';

  @override
  String billPayPrice(String price) {
    return 'Pay $price';
  }

  @override
  String get billOpenFailed =>
      'The payment could not be opened. Try again in a moment.';

  @override
  String billPaymentLine(String date, String formula) {
    return '$formula, on $date';
  }

  @override
  String get billFormulaMonthly => 'Monthly';

  @override
  String get billFormulaYearly => 'Yearly';

  @override
  String get subBannerLockedPayOnline =>
      'Your data stays readable. Pay your subscription to resume data entry.';

  @override
  String get finExpContactNotLinked =>
      'Expense saved. It could not be linked to the supplier’s contact: edit it from the expense list.';

  @override
  String get billTrial => 'Trial';

  @override
  String get dateInFutureRefused => 'A future date is not accepted.';

  @override
  String get invNoEntryYet => 'No entry yet';

  @override
  String get lsNoteHintCulling => 'Buyer, reason for culling.';

  @override
  String get lsNoteHintOther => 'Remarks.';

  @override
  String get remindNothingDueYet =>
      'Nothing to chase: this customer owes nothing.';
}
