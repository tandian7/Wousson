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
    'texte secondaire sur sélection': (
      WoussonColors.textMuted,
      WoussonColors.blueLightest,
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
    'rouge sur fond d’alerte': (
      WoussonColors.redAccent,
      WoussonColors.redLightest,
    ),
    'blanc sur bouton rouge': (WoussonColors.white, WoussonColors.redAccent),
    'vert sur carte': (WoussonColors.positive, WoussonColors.white),
    'vert sur page': (WoussonColors.positive, WoussonColors.background),
    'vert sur fond favorable': (
      WoussonColors.positive,
      WoussonColors.positiveLightest,
    ),
    'blanc sur bouton vert': (WoussonColors.white, WoussonColors.positive),
    'texte sur fond d’attente': (
      WoussonColors.neutralInk,
      WoussonColors.accentLightest,
    ),
    'chiffre bleu sur carte': (WoussonColors.infoInk, WoussonColors.white),
    'chiffre bleu sur son badge': (
      WoussonColors.infoInk,
      WoussonColors.infoTint,
    ),
    'chiffre violet sur carte': (
      WoussonColors.secondaryInk,
      WoussonColors.white,
    ),
    'chiffre orange sur carte': (WoussonColors.costInk, WoussonColors.white),
    'chiffre orange sur fond de coût': (
      WoussonColors.costInk,
      WoussonColors.costTint,
    ),
    'marge positive sur fond de coût': (
      WoussonColors.positive,
      WoussonColors.costTint,
    ),
    'marge négative sur fond de coût': (
      WoussonColors.redAccent,
      WoussonColors.costTint,
    ),
    'vert sur fond de progression': (
      WoussonColors.positive,
      WoussonColors.growthTint,
    ),
    'rouge sur fond de problème': (
      WoussonColors.redAccent,
      WoussonColors.problemTint,
    ),
    'texte secondaire sur fond de progression': (
      WoussonColors.textMuted,
      WoussonColors.growthTint,
    ),
    'texte secondaire sur fond de coût': (
      WoussonColors.textMuted,
      WoussonColors.costTint,
    ),
    'texte secondaire sur fond de problème': (
      WoussonColors.textMuted,
      WoussonColors.problemTint,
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
