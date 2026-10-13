import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/theme/wousson_colors.dart';

/// Rapport de contraste WCAG entre deux couleurs opaques.
double contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final (hi, lo) = la > lb ? (la, lb) : (lb, la);
  return (hi + 0.05) / (lo + 0.05);
}

/// Seuil d'un texte de moins de 18 px : on lit en plein soleil, sur un
/// téléphone d'entrée de gamme, et presque tout le texte de l'app est petit.
const double texte = 4.5;

void main() {
  // Chaque paire est un texte réellement posé sur un fond dans l'app.
  final paires = <String, (Color, Color)>{
    'texte sur page': (WoussonColors.neutralInk, WoussonColors.background),
    'texte secondaire sur carte': (
      WoussonColors.textMuted,
      WoussonColors.white,
    ),
    'texte secondaire sur page': (
      WoussonColors.textMuted,
      WoussonColors.background,
    ),
    'bleu sur carte': (WoussonColors.bluePrimary, WoussonColors.white),
    'bleu sur page': (WoussonColors.bluePrimary, WoussonColors.background),
    'blanc sur bouton bleu': (WoussonColors.white, WoussonColors.bluePrimary),
    'barre latérale, entrée': (
      WoussonColors.blueLightest,
      WoussonColors.bluePrimary,
    ),
    'barre latérale, titre de groupe': (
      WoussonColors.blueLight,
      WoussonColors.bluePrimary,
    ),
    'rouge sur carte': (WoussonColors.redAccent, WoussonColors.white),
    'rouge sur page': (WoussonColors.redAccent, WoussonColors.background),
    'blanc sur aplat rouge': (WoussonColors.white, WoussonColors.redAccent),
    'vert sur carte': (WoussonColors.positive, WoussonColors.white),
    'vert sur page': (WoussonColors.positive, WoussonColors.background),
    'blanc sur aplat vert': (WoussonColors.white, WoussonColors.positive),
    'marge positive': (WoussonColors.positive, WoussonColors.positiveTint),
    'marge négative': (WoussonColors.redAccent, WoussonColors.redTint),
    'libellé sur marge positive': (
      WoussonColors.textMuted,
      WoussonColors.positiveTint,
    ),
    'libellé sur marge négative': (
      WoussonColors.textMuted,
      WoussonColors.redTint,
    ),
    'texte sur aplat jaune': (WoussonColors.neutralInk, WoussonColors.accent),
    'jaune écrit sur carte': (WoussonColors.costInk, WoussonColors.white),
    'violet sur carte': (WoussonColors.secondary, WoussonColors.white),
    'blanc sur aplat violet': (WoussonColors.white, WoussonColors.secondary),
    'bouton désactivé': (WoussonColors.textMuted, WoussonColors.background),
    'ligne choisie, texte': (
      WoussonColors.neutralInk,
      WoussonColors.blueLightest,
    ),
    'ligne choisie, seuil': (
      WoussonColors.textMuted,
      WoussonColors.blueLightest,
    ),
    'ligne choisie, stock': (
      WoussonColors.bluePrimary,
      WoussonColors.blueLightest,
    ),
    'ligne choisie, stock bas': (
      WoussonColors.redAccent,
      WoussonColors.blueLightest,
    ),
    'barre latérale, entrée sélectionnée': (
      WoussonColors.blueLightest,
      WoussonColors.blueSelected,
    ),
  };

  // Un trait ou une barre de graphique se lit a 3:1 (WCAG 1.4.11).
  final graphiques = <String, (Color, Color)>{
    'barre de graphique sur carte': (
      WoussonColors.blueMedium,
      WoussonColors.white,
    ),
    'ligne de ponte sur ses barres': (
      WoussonColors.bluePrimary,
      WoussonColors.blueMedium,
    ),
  };
  for (final MapEntry(key: nom, value: (trait, fond)) in graphiques.entries) {
    test('$nom se voit à 3:1 au moins', () {
      expect(contrast(trait, fond), greaterThanOrEqualTo(3));
    });
  }

  for (final MapEntry(key: nom, value: (encre, fond)) in paires.entries) {
    test('$nom se lit à 4,5:1 au moins', () {
      expect(contrast(encre, fond), greaterThanOrEqualTo(texte));
    });
  }
}
