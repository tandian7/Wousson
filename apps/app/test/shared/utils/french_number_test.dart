import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:wousson/features/finance/domain/period_closure.dart';
import 'package:wousson/features/insights/presentation/metric_widgets.dart';
import 'package:wousson/shared/utils/french_number.dart';

/// Les nombres qu'affichait l'application avant ce formateur : « 3183 »
/// poussins, « 0.06 » % de mortalité, « 531.0 » alvéoles.
void main() {
  group('Entiers', () {
    test('les milliers se séparent', () {
      expect(formatInteger(3183), '3 183');
      expect(formatInteger(15929), '15 929');
      expect(formatInteger(1840000), '1 840 000');
    });

    test('sous mille, rien ne change', () {
      expect(formatInteger(0), '0');
      expect(formatInteger(999), '999');
    });

    test('le signe précède les chiffres', () {
      expect(formatInteger(-305), '-305');
      expect(formatInteger(-3490), '-3 490');
    });

    test('un décimal est arrondi à l’unité', () {
      expect(formatInteger(530.97), '531');
    });
  });

  group('Décimaux', () {
    test('la virgule remplace le point', () {
      expect(formatDecimal(0.06, 2), '0,06');
      expect(formatDecimal(86.04, 1), '86,0');
    });

    test('les milliers se séparent aussi', () {
      expect(formatDecimal(1250.5, 2), '1 250,50');
    });

    test('zéro décimale donne un entier', () {
      expect(formatDecimal(12.4, 0), '12');
    });

    test('un négatif arrondi à zéro perd son signe', () {
      expect(formatDecimal(-0.001, 2), '0,00');
      expect(formatDecimal(-1.5, 1), '-1,5');
    });
  });

  group('Quantités', () {
    test('entière, sans virgule', () {
      expect(formatQuantity(340), '340');
      expect(formatQuantity(12500.0), '12 500');
    });

    test('fractionnaire, deux décimales', () {
      expect(formatQuantity(12.5), '12,50');
    });
  });

  group('En anglais (ADR-022)', () {
    setUp(() => Intl.defaultLocale = 'en');
    tearDown(() => Intl.defaultLocale = null);

    test('la virgule sépare les milliers, le point les décimales', () {
      expect(formatInteger(15929), '15,929');
      expect(formatDecimal(0.06, 2), '0.06');
      expect(formatDecimal(1250.5, 2), '1,250.50');
      expect(formatQuantity(12.5), '12.50');
    });

    test('un montant garde sa devise', () {
      expect(formatAmount(1400000, 'GNF'), '1,400,000 GNF');
    });

    test('les mois s’écrivent en anglais, le jour avant le mois', () {
      expect(formatMonth(DateTime(2026, 8)), 'August 2026');
      expect(formatLongDate(DateTime(2026, 10, 3)), '3 October 2026');
    });
  });

  group('Les mois en français portent leurs accents', () {
    test('février, août, décembre', () {
      expect(formatMonth(DateTime(2026, 2)), 'février 2026');
      expect(formatMonth(DateTime(2026, 8)), 'août 2026');
      expect(formatMonth(DateTime(2026, 12)), 'décembre 2026');
    });
  });
}
