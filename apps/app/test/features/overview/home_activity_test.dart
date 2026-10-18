import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/features/inventory/domain/inventory.dart';
import 'package:wousson/features/livestock/domain/livestock_category.dart';
import 'package:wousson/features/livestock/domain/livestock_event.dart';
import 'package:wousson/features/overview/application/home_activity.dart';
import 'package:wousson/features/production/domain/egg_collection.dart';

EggCollection _collection(String id, DateTime day) => EggCollection(
  id: id,
  organizationId: 'org',
  farmId: 'farm',
  collectionDate: day,
  operationId: 'op-$id',
  trays: 41,
  units: 10,
);

LivestockEvent _event(String id, DateTime day) => LivestockEvent(
  id: id,
  organizationId: 'org',
  farmId: 'farm',
  category: LivestockCategory.layer,
  type: LivestockEventType.mortality,
  quantity: 3,
  occurredOn: day,
  operationId: 'op-$id',
);

InventoryMovement _movement(String id, DateTime day) => InventoryMovement(
  id: id,
  organizationId: 'org',
  farmId: 'farm',
  itemId: 'item-gone',
  type: InventoryMovementType.purchase,
  quantity: 320,
  occurredOn: day,
  operationId: 'op-$id',
);

void main() {
  final monday = DateTime(2026, 9, 21);
  final tuesday = DateTime(2026, 9, 22);

  test('du plus récent au plus ancien, toutes sources confondues', () {
    final merged = mergeActivities(
      collections: <EggCollection>[_collection('c', monday)],
      events: <LivestockEvent>[_event('e', tuesday)],
      movements: <InventoryMovement>[],
      items: const {},
    );
    expect(merged.map((a) => a.day), <DateTime>[tuesday, monday]);
  });

  test('à jour égal : collecte, puis cheptel, puis stock', () {
    final merged = mergeActivities(
      collections: <EggCollection>[_collection('c', monday)],
      events: <LivestockEvent>[_event('e', monday)],
      movements: <InventoryMovement>[_movement('m', monday)],
      items: const {},
    );
    expect(merged[0], isA<CollectionActivity>());
    expect(merged[1], isA<LivestockActivity>());
    expect(merged[2], isA<StockActivity>());
  });

  test('un article disparu garde la ligne, sans nom', () {
    final merged = mergeActivities(
      collections: const [],
      events: const [],
      movements: <InventoryMovement>[_movement('m', monday)],
      items: const {},
    );
    expect((merged.single as StockActivity).item, isNull);
  });

  test('cinq lignes au plus', () {
    final merged = mergeActivities(
      collections: <EggCollection>[
        for (var i = 0; i < 8; i++)
          _collection('c$i', monday.add(Duration(days: i))),
      ],
      events: const [],
      movements: const [],
      items: const {},
    );
    expect(merged, hasLength(homeActivityCount));
    expect(merged.first.day, monday.add(const Duration(days: 7)));
  });

  test('un arrivage annulé ne paraît pas dans le fil', () {
    final cancelled = LivestockEvent(
      id: 'a',
      organizationId: 'org',
      farmId: 'farm',
      category: LivestockCategory.layer,
      type: LivestockEventType.arrival,
      quantity: 40,
      occurredOn: tuesday,
      operationId: 'op-a',
      cancelledAt: tuesday,
    );
    final merged = mergeActivities(
      collections: const [],
      events: <LivestockEvent>[cancelled, _event('e', monday)],
      movements: const [],
      items: const {},
    );
    expect(merged.map((a) => a.day), <DateTime>[monday]);
  });
}
