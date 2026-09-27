import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/features/insights/domain/period.dart';
import 'package:wousson/features/overview/application/home_period.dart';

void main() {
  final now = DateTime(2026, 9, 27, 15, 30);

  test('jour : aujourd’hui contre la veille', () {
    final w = comparisonWindows(PeriodGrain.day, now: now);
    expect(w.current.from, DateTime(2026, 9, 27));
    expect(w.current.to, DateTime(2026, 9, 27));
    expect(w.previous.from, DateTime(2026, 9, 26));
    expect(w.previous.to, DateTime(2026, 9, 26));
  });

  test('mois : le 1er-27 septembre contre le 1er-27 août', () {
    final w = comparisonWindows(PeriodGrain.month, now: now);
    expect(w.current.from, DateTime(2026, 9));
    expect(w.current.to, DateTime(2026, 9, 27));
    expect(w.previous.from, DateTime(2026, 8));
    expect(w.previous.to, DateTime(2026, 8, 27));
  });

  test('un 31 mars se compare à tout février, pas à début mars', () {
    final w = comparisonWindows(PeriodGrain.month, now: DateTime(2026, 3, 31));
    expect(w.previous.from, DateTime(2026, 2));
    expect(w.previous.to, DateTime(2026, 2, 28));
  });

  test('année : à la même date l’an dernier', () {
    final w = comparisonWindows(PeriodGrain.year, now: now);
    expect(w.current.from, DateTime(2026));
    expect(w.previous.from, DateTime(2025));
    expect(w.previous.to, DateTime(2025, 9, 27));
  });

  test('un 29 février se compare au 28 février de l’an passé', () {
    final w = comparisonWindows(PeriodGrain.year, now: DateTime(2028, 2, 29));
    expect(w.previous.to, DateTime(2027, 2, 28));
  });

  test('la période précédente entière finit à son dernier jour', () {
    final w = previousWhole(PeriodGrain.month, now: now);
    expect(w.from, DateTime(2026, 8));
    expect(w.to, DateTime(2026, 8, 31));
  });
}
