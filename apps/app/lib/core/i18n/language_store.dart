import 'package:shared_preferences/shared_preferences.dart';

import 'app_language.dart';

/// La langue que l'appareil garde pour l'écran de connexion.
///
/// Elle ne décide de rien quand un compte est connecté : `profiles.locale`
/// fait foi, et cette copie s'aligne sur lui (ADR-022).
abstract interface class LanguageStore {
  AppLanguage? read();

  Future<void> write(AppLanguage language);
}

class SharedPreferencesLanguageStore implements LanguageStore {
  SharedPreferencesLanguageStore(this._preferences);

  final SharedPreferences _preferences;

  static const String _key = 'wousson.language';

  @override
  AppLanguage? read() {
    final code = _preferences.getString(_key);
    return code == null ? null : AppLanguage.fromCode(code);
  }

  @override
  Future<void> write(AppLanguage language) =>
      _preferences.setString(_key, language.code);
}

/// Pour les tests, et pour une plateforme où l'appareil ne garde rien.
class MemoryLanguageStore implements LanguageStore {
  MemoryLanguageStore([this._language]);

  AppLanguage? _language;

  @override
  AppLanguage? read() => _language;

  @override
  Future<void> write(AppLanguage language) async => _language = language;
}
