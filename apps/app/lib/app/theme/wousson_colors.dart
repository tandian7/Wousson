import 'package:flutter/material.dart';

/// Palette Wousson.
///
/// Source unique : `docs/design-system.md` et `wousson-logo/README.md`.
/// Aucune valeur de couleur n'est ecrite ailleurs dans l'application.
///
/// Toutes les couleurs sont des aplats pleins : ni fond pale, ni
/// transparence. Une teinte delavee se lit comme un gabarit.
///
/// Le vert dit ce qui va bien, le rouge ce qui va mal, le jaune ce qui
/// attend. Aucun des trois n'entre dans la marque.
abstract final class WoussonColors {
  const WoussonColors._();

  // --- Bleu, couleur dominante ------------------------------------------

  /// Barre laterale, navigation, boutons primaires, elements actifs, focus,
  /// etats selectionnes.
  static const Color bluePrimary = Color(0xFF124483);

  /// Texte et icones secondaires poses sur le bleu. Jamais sur fond clair :
  /// le contraste y tombe sous 2:1.
  static const Color blueLight = Color(0xFF98C0F1);

  /// Barres de graphique : 3:1 sur blanc, et la ligne bleu marque reste
  /// distincte par-dessus.
  static const Color blueMedium = Color(0xFF6093D3);

  /// Texte courant sur la barre laterale bleue, et survol d'un controle.
  /// Jamais le fond d'un etat durable.
  static const Color blueLightest = Color(0xFFE9F1FC);

  /// Entree selectionnee ou ouverte, sur la barre laterale bleue.
  static const Color blueSelected = Color(0xFF2F5B92);

  /// Separateurs sur la barre laterale bleue.
  static const Color blueDivider = Color(0xFF386297);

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
  //
  // Un texte pose sur l'un de ces aplats est blanc, sauf sur le jaune, ou
  // il est noir.

  /// Hausse, succes, etat favorable.
  static const Color positive = Color(0xFF117A4E);

  /// Fond de la marge positive, et d'elle seule : [positive] s'y lit
  /// a 4,5:1.
  static const Color positiveTint = Color(0xFFE8F5EE);

  /// Mise en avant, attente, cout. Ne porte jamais de texte blanc et ne
  /// s'ecrit pas sur fond clair : [costInk] l'y remplace.
  static const Color accent = Color(0xFFF5B83D);

  /// Le jaune quand il s'ecrit sur fond clair : 4,5:1 sur blanc.
  static const Color costInk = Color(0xFFB45309);

  /// Baisse, alertes, erreurs, actions destructrices.
  static const Color redAccent = Color(0xFFC8323A);

  /// Fond de la marge negative, et d'elle seule : [redAccent] s'y lit
  /// a 4,5:1.
  static const Color redTint = Color(0xFFFCEBEC);

  /// Categorie secondaire.
  static const Color secondary = Color(0xFF6D28D9);
}
