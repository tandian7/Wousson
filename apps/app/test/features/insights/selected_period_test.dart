import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/features/insights/domain/period.dart';
import 'package:wousson/features/insights/presentation/insights_providers.dart';

/// La periode choisie ne passe pas d'un ecran a l'autre.
///
/// Recette du 12 decembre : le 6 decembre choisi sur Ponte s'appliquait
/// encore aux Ventes, qui annoncaient « Aucune vente ».
void main() {
  late ProviderContainer container;
  late SelectedPeriod period;

  final now = DateTime.now();
  final firstDay = PeriodFocus(PeriodGrain.day, DateTime(now.year, now.month));

  setUp(() {
    container = ProviderContainer();
    period = container.read(selectedPeriodProvider.notifier);
  });
  tearDown(() => container.dispose());

  test('changer d’écran revient au mois en cours', () {
    period
      ..enterScreen('/production')
      ..select(firstDay);
    expect(container.read(selectedPeriodProvider), firstDay);

    period.enterScreen('/sales');
    expect(container.read(selectedPeriodProvider).isDefault(), isTrue);
  });

  test('rester sur le même écran garde la période', () {
    period
      ..enterScreen('/production')
      ..select(firstDay)
      ..enterScreen('/production');
    expect(container.read(selectedPeriodProvider), firstDay);
  });

  test('une période transmise passe à l’écran ouvert, et à lui seul', () {
    period
      ..enterScreen('/home')
      ..carry(firstDay)
      ..enterScreen('/sales');
    expect(container.read(selectedPeriodProvider), firstDay);

    period.enterScreen('/expenses');
    expect(container.read(selectedPeriodProvider).isDefault(), isTrue);
  });
}
