import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/providers.dart';
import 'package:wousson/features/livestock/domain/farm_population.dart';
import 'package:wousson/features/livestock/presentation/livestock_providers.dart';
import 'package:wousson/features/production/data/production_live_feed.dart';
import 'package:wousson/features/production/presentation/production_live.dart';

/// Ponte en direct (ADR-030), sans reseau : le canal est simule.
class FakeFeed implements ProductionLiveFeed {
  void Function()? change;
  void Function(bool)? status;
  String? farm;
  var closed = false;

  @override
  void Function() listen(
    String farmId, {
    required void Function() onChange,
    required void Function(bool connected) onStatus,
  }) {
    farm = farmId;
    change = onChange;
    status = onStatus;
    return () => closed = true;
  }
}

void main() {
  late FakeFeed feed;
  late ProviderContainer container;
  late int rereads;

  Future<void> start(WidgetTester tester) async {
    feed = FakeFeed();
    rereads = 0;
    container = ProviderContainer(
      overrides: [
        productionLiveFeedProvider.overrideWithValue(feed),
        farmPopulationProvider.overrideWith((ref, farmId) {
          rereads++;
          return Completer<FarmPopulation>().future;
        }),
      ],
    );
    addTearDown(container.dispose);

    // Garde les deux providers en vie, comme un ecran ouvert.
    container.listen(productionLiveProvider('ferme-1'), (_, _) {});
    container.listen(farmPopulationProvider('ferme-1'), (_, _) {});
    await tester.pump();
  }

  testWidgets('écoute la ferme de l’écran, et attend avant de dire', (
    tester,
  ) async {
    await start(tester);
    expect(feed.farm, 'ferme-1');
    expect(
      container.read(productionLiveProvider('ferme-1')),
      LiveStatus.connecting,
    );

    feed.status!(true);
    expect(container.read(productionLiveProvider('ferme-1')), LiveStatus.live);
  });

  testWidgets('trois écritures rapprochées font une seule relecture', (
    tester,
  ) async {
    await start(tester);
    feed.status!(true);
    final before = rereads;

    feed.change!();
    feed.change!();
    feed.change!();
    await tester.pump(const Duration(milliseconds: 500));
    container.read(farmPopulationProvider('ferme-1'));
    expect(rereads, before, reason: 'rien avant la fin du regroupement');

    await tester.pump(ProductionLive.grouping);
    container.read(farmPopulationProvider('ferme-1'));
    expect(rereads, before + 1);
  });

  testWidgets('une coupure se dit, et le retour rattrape', (tester) async {
    await start(tester);
    feed.status!(true);
    final before = rereads;

    feed.status!(false);
    expect(
      container.read(productionLiveProvider('ferme-1')),
      LiveStatus.interrupted,
    );

    feed.status!(true);
    await tester.pump();
    container.read(farmPopulationProvider('ferme-1'));
    expect(container.read(productionLiveProvider('ferme-1')), LiveStatus.live);
    expect(rereads, before + 1);
    await tester.pump(const Duration(seconds: 1));
  });

  test('le canal se ferme avec le dernier écran', () async {
    feed = FakeFeed();
    final c = ProviderContainer(
      overrides: [productionLiveFeedProvider.overrideWithValue(feed)],
    );
    addTearDown(c.dispose);

    final sub = c.listen(productionLiveProvider('ferme-1'), (_, _) {});
    await c.pump();
    expect(feed.closed, isFalse);

    sub.close();
    await c.pump();
    expect(feed.closed, isTrue);
  });
}
