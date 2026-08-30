import 'package:flutter/material.dart';

/// Palette Wousson.
///
/// Source unique : `docs/design-system.md` et `wousson-logo/README.md`.
/// Aucune valeur de couleur n'est ecrite ailleurs dans l'application.
///
/// Le rouge est un accent : alertes, erreurs, actions importantes. Il n'est
/// jamais dominant, et il n'entre jamais dans la marque.
abstract final class WoussonColors {
  const WoussonColors._();

  // --- Bleu, couleur dominante ------------------------------------------

  /// Navigation, titres importants, boutons primaires, elements actifs.
  static const Color bluePrimary = Color(0xFF124483);

  /// Texte secondaire sur fond bleu, elements inactifs.
  static const Color blueLight = Color(0xFF98C0F1);

  /// Bordures et separateurs sur fond bleu.
  static const Color blueLight2 = Color(0xFFC0D9F6);

  /// Arriere-plans secondaires, cartes, etats selectionnes.
  static const Color blueLightest = Color(0xFFE9F1FC);

  // --- Rouge, accent parcimonieux ---------------------------------------

  /// Actions importantes, alertes, erreurs. Jamais dominant.
  static const Color redAccent = Color(0xFFDA1F26);

  /// Bordures d'alerte.
  static const Color redLight = Color(0xFFF0989B);

  /// Etats associes au rouge.
  static const Color redLight2 = Color(0xFFF6C1C2);

  /// Arriere-plans d'alerte.
  static const Color redLightest = Color(0xFFFCE9E9);

  // --- Surfaces ----------------------------------------------------------

  /// Fonds principaux et surfaces.
  static const Color white = Color(0xFFFFFFFF);

  // --- Neutres -----------------------------------------------------------
  //
  // `docs/design-system.md` autorise un gris discret lorsque
  // l'accessibilite l'exige. Ces deux valeurs viennent des variantes
  // monochromes du logo.

  /// Noir d'impression, declare dans `wousson-logo/README.md`.
  /// Sert au texte principal et a la variante noire de la marque.
  static const Color neutralInk = Color(0xFF1F2937);

  /// Gris tres clair de la variante noire de la marque.
  ///
  /// Utilise par les fichiers livres mais absent de la liste de couleurs
  /// du README de la marque. Signale a la validation de l'identite.
  static const Color neutralPaper = Color(0xFFF4F4F5);
}
