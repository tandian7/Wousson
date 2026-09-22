import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

import '../../l10n/generated/app_localizations.dart';

export '../../l10n/generated/app_localizations.dart';

/// `context.l10n.settingsTabLanguage` : les textes de la langue active.
extension L10nContext on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}

/// Les textes de la langue active, là où il n'y a pas de `BuildContext` :
/// un dépôt qui traduit un refus, un libellé du domaine, une pièce PDF.
///
/// La langue est celle que `LanguageController` pose dans
/// `Intl.defaultLocale`, la même que celle des écrans. Dans un widget,
/// `context.l10n` reste la règle : il se reconstruit quand la langue change.
AppLocalizations get currentL10n {
  final code = (Intl.defaultLocale ?? 'fr').split(RegExp('[-_]')).first;
  final supported = AppLocalizations.supportedLocales.any(
    (locale) => locale.languageCode == code,
  );
  return lookupAppLocalizations(Locale(supported ? code : 'fr'));
}
