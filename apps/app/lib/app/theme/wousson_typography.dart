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
///
/// L'echelle typographique complete arrive avec le design system.
library;

abstract final class WoussonTypography {
  const WoussonTypography._();

  /// Famille declaree dans `pubspec.yaml`.
  static const String fontFamily = 'PlusJakartaSans';

  /// Graisse du mot de la marque.
  ///
  /// `wousson-logo/README.md` : graisse 800. Jamais de graisse legere.
  static const int wordmarkWeight = 800;

  /// Interlettrage du mot de la marque, en fraction du corps.
  ///
  /// `wousson-logo/README.md` : -3 %. Un interlettrage positif est interdit.
  static const double wordmarkLetterSpacing = -0.03;
}
