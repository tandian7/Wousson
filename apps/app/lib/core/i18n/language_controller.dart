import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../app/providers.dart';
import 'app_language.dart';
import 'language_store.dart';

/// Ce que l'appareil garde. Remplacé dans `main.dart` par la copie
/// `shared_preferences`, lue avant le premier écran.
final languageStoreProvider = Provider<LanguageStore>(
  (ref) => MemoryLanguageStore(),
);

/// La langue de toute l'interface.
///
/// ORDRE DE PRIORITÉ : le compte, puis l'appareil, puis le français. Le
/// compte fait foi dès qu'il est lu ; l'appareil ne sert qu'avant, à
/// l'écran de connexion, et s'aligne sur le compte ensuite.
final languageProvider = NotifierProvider<LanguageController, AppLanguage>(
  LanguageController.new,
);

class LanguageController extends Notifier<AppLanguage> {
  /// La dernière langue lue sur le compte. Une relecture qui redit la même
  /// chose ne défait pas un choix que le compte n'a pas pu enregistrer.
  String? _accountLocale;

  /// Un choix en cours d'enregistrement : une lecture du profil partie
  /// avant lui est périmée.
  bool _choosing = false;

  @override
  AppLanguage build() {
    ref.listen(userProfileProvider, (_, next) {
      if (!next.hasValue) return;
      final profile = next.value;
      if (profile == null) {
        _accountLocale = null;
        return;
      }
      if (profile.locale == _accountLocale) return;
      _accountLocale = profile.locale;
      if (_choosing) return;
      _apply(AppLanguage.fromCode(profile.locale));
    });

    final initial = ref.read(languageStoreProvider).read() ?? AppLanguage.fr;
    Intl.defaultLocale = initial.code;
    return initial;
  }

  /// Change la langue tout de suite, puis l'enregistre.
  ///
  /// L'ÉCRAN CHANGE AVANT LE RÉSEAU. Attendre la réponse du serveur pour
  /// changer de langue ferait croire que le choix n'a pas été pris. Si
  /// l'écriture échoue, l'appelant le dit : la langue reste choisie sur cet
  /// appareil, mais le compte ne s'en souviendra pas ailleurs.
  Future<void> choose(AppLanguage language) async {
    _apply(language);

    final signedIn = ref.read(authUserProvider).value != null;
    if (!signedIn) return;

    _choosing = true;
    try {
      // Laisser arriver la lecture en route avant d'écrire : sans cela,
      // elle reviendrait après l'échec et rétablirait l'ancienne langue.
      try {
        await ref.read(userProfileProvider.future);
      } on Object {
        // Le profil illisible n'empêche pas d'essayer d'écrire.
      }
      await ref.read(profileRepositoryProvider).updateLocale(language.code);
      _accountLocale = language.code;
    } finally {
      _choosing = false;
    }
    ref.invalidate(userProfileProvider);
  }

  void _apply(AppLanguage language) {
    Intl.defaultLocale = language.code;
    unawaited(ref.read(languageStoreProvider).write(language));
    if (state != language) state = language;
  }
}
