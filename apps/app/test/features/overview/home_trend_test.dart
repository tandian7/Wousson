import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/features/overview/domain/home_trend.dart';

void main() {
  test('une hausse est positive', () {
    expect(relativeChange(1240, 1146), closeTo(8.2, 0.05));
  });

  test('une baisse est négative', () {
    expect(relativeChange(80, 100), -20);
  });

  test('une marge négative qui se creuse baisse', () {
    expect(relativeChange(-7310000, -6490000), closeTo(-12.6, 0.05));
  });

  test('une marge négative qui se réduit monte', () {
    expect(relativeChange(-5000000, -10000000), 50);
  });

  test('sans référence, aucune variation n’est inventée', () {
    expect(relativeChange(1240, null), isNull);
    expect(relativeChange(null, 1240), isNull);
    expect(relativeChange(1240, 0), isNull);
  });

  test('la devise de l’organisation l’emporte sur l’alphabet', () {
    expect(homeCurrency(<String>['EUR', 'GNF'], 'GNF'), 'GNF');
  });

  test('sans elle, la première par ordre alphabétique', () {
    expect(homeCurrency(<String>['XOF', 'EUR'], 'GNF'), 'EUR');
    expect(homeCurrency(const <String>[], 'GNF'), isNull);
  });

  test('le reste à l’unité ne dépasse jamais une alvéole', () {
    // 850 alvéoles et 412 œufs saisis au fil du mois.
    expect(asTrays(850 * 30 + 412), (trays: 863, units: 22));
    expect(asTrays(29), (trays: 0, units: 29));
    expect(asTrays(0), (trays: 0, units: 0));
  });
}
