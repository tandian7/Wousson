import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/theme/wousson_theme.dart';
import 'package:wousson/app/theme/wousson_typography.dart';

/// Une seule police pour l'interface : Inter. Une graisse de l'echelle qui
/// ne serait pas embarquee serait remplacee par sa voisine, sans que rien
/// ne le signale.
void main() {
  test('le thème emploie Inter', () {
    expect(WoussonTheme.light.textTheme.bodyMedium?.fontFamily, 'Inter');
    expect(WoussonTypography.fontFamily, 'Inter');
  });

  test('chaque graisse de l’échelle est embarquée dans pubspec.yaml', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final inter = pubspec.substring(
      pubspec.indexOf('- family: Inter'),
      pubspec.indexOf('- family: PlusJakartaSans'),
    );
    final embedded = RegExp(
      r'weight: (\d+)',
    ).allMatches(inter).map((m) => int.parse(m.group(1)!)).toSet();

    final t = WoussonTypography.textTheme;
    final used = <TextStyle?>[
      t.displaySmall,
      t.headlineMedium,
      t.headlineSmall,
      t.titleLarge,
      t.titleMedium,
      t.titleSmall,
      t.bodyLarge,
      t.bodyMedium,
      t.bodySmall,
      t.labelLarge,
      t.labelMedium,
      t.labelSmall,
    ].map((style) => style!.fontWeight!.value).toSet();

    expect(embedded.containsAll(used), isTrue, reason: '$used / $embedded');
  });
}
