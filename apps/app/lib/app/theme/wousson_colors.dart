import 'package:flutter/material.dart';

/// Palette Wousson.
///
/// Source unique : `docs/design-system.md` et `wousson-logo/README.md`.
/// Aucune valeur de couleur n'est ecrite ailleurs dans l'application.
///
/// Le vert dit ce qui va bien, le rouge ce qui va mal, le jaune ce qui
/// attend. Aucun des trois n'entre dans la marque.
abstract final class WoussonColors {
  const WoussonColors._();

  // --- Bleu, couleur dominante ------------------------------------------

  /// Barre laterale, navigation, boutons primaires, elements actifs, focus.
  static const Color bluePrimary = Color(0xFF124483);

  /// Texte et icones secondaires poses sur le bleu. Jamais sur fond clair :
  /// le contraste y tombe sous 2:1.
  static const Color blueLight = Color(0xFF98C0F1);

  /// Barres de graphique : 3:1 sur blanc, et la ligne bleu marque reste
  /// distincte par-dessus.
  static const Color blueMedium = Color(0xFF6093D3);

  /// Arriere-plans secondaires, etats selectionnes.
  static const Color blueLightest = Color(0xFFE9F1FC);

  /// Entree selectionnee ou ouverte, sur la barre laterale bleue.
  static const Color blueSelected = Color(0x1FFFFFFF);

  /// Separateurs sur la barre laterale bleue.
  static const Color blueDivider = Color(0x29FFFFFF);

  // --- Surfaces ----------------------------------------------------------

  /// Fond des pages. Les cartes blanches s'en detachent.
  static const Color background = Color(0xFFF4F7FB);

  /// Cartes, tableaux, champs, menus.
  static const Color white = Color(0xFFFFFFFF);

  /// Contours et separateurs.
  static const Color border = Color(0xFFE3E9F2);

  /// Ombre des cartes, a 4 %.
  static const Color shadow = Color(0x0A0F172A);

  // --- Texte -------------------------------------------------------------

  /// Noir d'impression, declare dans `wousson-logo/README.md`.
  /// Sert au texte principal et a la variante noire de la marque.
  static const Color neutralInk = Color(0xFF1F2937);

  /// Libelles, legendes, icones inactives. 5:1 sur le fond des pages.
  static const Color textMuted = Color(0xFF5B6B82);

  /// Gris tres clair de la variante noire de la marque.
  static const Color neutralPaper = Color(0xFFF4F4F5);

  // --- Sens --------------------------------------------------------------

  /// Hausse, succes, etat favorable.
  static const Color positive = Color(0xFF117A4E);

  /// Arriere-plan d'un etat favorable.
  static const Color positiveLightest = Color(0xFFE6F6EF);

  /// Mise en avant, attente.
  static const Color accent = Color(0xFFF5B83D);

  /// Arriere-plan d'une attente.
  static const Color accentLightest = Color(0xFFFEF4DE);

  /// Baisse, alertes, erreurs, actions destructrices.
  static const Color redAccent = Color(0xFFC8323A);

  /// Bordures d'alerte.
  static const Color redLight = Color(0xFFF2A4A6);

  /// Etats associes au rouge.
  static const Color redLight2 = Color(0xFFF8C9CA);

  /// Arriere-plans d'alerte.
  static const Color redLightest = Color(0xFFFDECEC);

  // --- Teintes fonctionnelles --------------------------------------------
  //
  // Chaque teinte a trois tons. La MARQUE (icone, point, courbe) est vive
  // et ne porte jamais de texte : le vert, l'orange et le violet y tombent
  // sous 4,5:1. L'ENCRE porte les chiffres. Le FOND sert de pastille ou de
  // zone interne, jamais de carte entiere.
  //
  // Bleu : information. Vert : progression. Orange : cout, attention.
  // Rouge : probleme. Violet : categorie secondaire.

  static const Color infoMark = Color(0xFF2563EB);
  static const Color infoInk = Color(0xFF174F8F);
  static const Color infoTint = Color(0xFFEAF2FF);

  /// Nuance a peine visible, sous une courbe.
  static const Color infoWash = Color(0xFFF3F7FF);

  static const Color growthMark = Color(0xFF10B981);
  static const Color growthTint = Color(0xFFECFDF5);

  static const Color costMark = Color(0xFFF59E0B);
  static const Color costInk = Color(0xFFB45309);
  static const Color costTint = Color(0xFFFFF7E8);

  static const Color problemMark = Color(0xFFEF4444);
  static const Color problemTint = Color(0xFFFEF2F2);

  static const Color secondaryMark = Color(0xFF8B5CF6);
  static const Color secondaryInk = Color(0xFF6D28D9);
  static const Color secondaryTint = Color(0xFFF5F3FF);
}
