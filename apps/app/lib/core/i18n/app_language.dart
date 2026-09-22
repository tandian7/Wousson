import 'package:flutter/widgets.dart';

/// Les deux langues de l'application (ADR-022). Le français est la langue
/// par défaut.
enum AppLanguage {
  fr('fr', 'Français'),
  en('en', 'English');

  const AppLanguage(this.code, this.nativeName);

  /// Valeur de `profiles.locale`, bornée par une contrainte en base.
  final String code;

  /// Le nom de la langue dans cette langue. Celui qui ne lit pas le
  /// français doit reconnaître « English » sans savoir lire « Anglais ».
  final String nativeName;

  Locale get locale => Locale(code);

  /// Un code inconnu ou absent retombe sur le français, jamais sur une
  /// erreur : une langue illisible ne doit pas empêcher d'ouvrir l'écran.
  static AppLanguage fromCode(String? code) {
    for (final language in values) {
      if (language.code == code) return language;
    }
    return AppLanguage.fr;
  }
}
