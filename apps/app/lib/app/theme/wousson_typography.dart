/// Typographie Wousson.
///
/// `docs/design-system.md` demande Affogato lorsque la police est
/// disponible, sinon une sans-serif tres proche en conservant exactement la
/// hierarchie. `wousson-logo/README.md` nomme ce repli : Plus Jakarta Sans.
///
/// C'est donc Plus Jakarta Sans qui est embarquee, sous licence SIL Open
/// Font License 1.1 (voir `assets/fonts/OFL.txt`). Le jour ou Affogato sera
/// disponible et licenciee pour l'embarquement mobile et web, seule la
/// constante ci-dessous change.
library;

import 'package:flutter/material.dart';

abstract final class WoussonTypography {
  const WoussonTypography._();

  /// Famille declaree dans `pubspec.yaml`.
  static const String fontFamily = 'PlusJakartaSans';

  /// Chiffres a chasse fixe : dans une colonne de montants ou d'effectifs,
  /// les unites tombent les unes sous les autres.
  static const List<FontFeature> _figures = <FontFeature>[
    FontFeature.tabularFigures(),
  ];

  static TextStyle _style(double size, FontWeight weight, double height) =>
      TextStyle(
        fontSize: size,
        fontWeight: weight,
        height: height,
        fontFeatures: _figures,
      );

  /// L'echelle entiere. Seules les graisses embarquees y figurent
  /// (400, 600, 700, 800) : une graisse absente serait remplacee par sa
  /// voisine, sans que rien ne le signale.
  ///
  /// 800 porte les nombres qu'on vient lire, 700 les titres, 600 les
  /// libelles et boutons, 400 le texte courant. Rien sous 12 px : on lit
  /// en plein soleil, sur un telephone d'entree de gamme.
  static final TextTheme textTheme = TextTheme(
    displaySmall: _style(32, FontWeight.w800, 1.15),
    headlineMedium: _style(26, FontWeight.w800, 1.2),
    headlineSmall: _style(22, FontWeight.w700, 1.25),
    titleLarge: _style(19, FontWeight.w700, 1.3),
    titleMedium: _style(16, FontWeight.w600, 1.35),
    titleSmall: _style(14, FontWeight.w600, 1.35),
    bodyLarge: _style(16, FontWeight.w400, 1.45),
    bodyMedium: _style(14, FontWeight.w400, 1.45),
    bodySmall: _style(13, FontWeight.w400, 1.4),
    labelLarge: _style(14, FontWeight.w600, 1.3),
    labelMedium: _style(13, FontWeight.w600, 1.3),
    labelSmall: _style(12, FontWeight.w600, 1.3),
  );

  /// Graisse du mot de la marque.
  ///
  /// `wousson-logo/README.md` : graisse 800. Jamais de graisse legere.
  static const int wordmarkWeight = 800;

  /// Interlettrage du mot de la marque, en fraction du corps.
  ///
  /// `wousson-logo/README.md` : -3 %. Un interlettrage positif est interdit.
  static const double wordmarkLetterSpacing = -0.03;
}
