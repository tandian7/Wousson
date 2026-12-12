import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/shared/utils/list_date.dart';

void main() {
  final now = DateTime(2026, 12, 12);

  test('cette année, le jour et le mois suffisent', () {
    expect(formatListDate(DateTime(2026, 3, 5), now: now), '05/03');
  });

  test('une autre année porte son année', () {
    expect(formatListDate(DateTime(2025, 12, 12), now: now), '12/12/2025');
  });
}
