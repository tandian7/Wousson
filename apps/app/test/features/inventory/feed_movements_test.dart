import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/providers.dart';
import 'package:wousson/features/inventory/data/inventory_repository.dart';
import 'package:wousson/features/inventory/domain/inventory.dart';
import 'package:wousson/features/inventory/presentation/inventory_providers.dart';
import 'package:wousson/features/livestock/domain/livestock_category.dart';

/// L'historique des sorties de la page Stocks (ADR-034).
///
/// Ce qui ne se voit pas a la lecture de l'ecran : articles, motifs et
/// periode partent AU SERVEUR. Filtrer apres coup laisserait la limite
/// tomber sur du materiel ou des receptions, et l'ecran montrerait une
/// liste vide alors que de l'aliment est sorti ce matin.
void main() {
  const farmId = 'farm-1';
  const orgId = 'org-1';

  InventoryItem item(String id, String name, InventoryCategory category) =>
      InventoryItem(
        id: id,
        organizationId: orgId,
        farmId: farmId,
        name: name,
        category: category,
        unit: 'kg',
      );

  InventoryMovement movement(
    String id,
    String itemId,
    InventoryMovementType type,
  ) => InventoryMovement(
    id: id,
    organizationId: orgId,
    farmId: farmId,
    itemId: itemId,
    type: type,
    quantity: 50,
    occurredOn: DateTime.utc(2026, 8, 30),
    operationId: 'op-$id',
  );

  ProviderContainer containerWith(FakeInventoryRepository repository) {
    final container = ProviderContainer(
      overrides: [inventoryRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);
    return container;
  }

  final ponte = StockLine(
    item: item('feed-1', 'Ponte', InventoryCategory.feed),
    level: null,
  );

  test('une réception n’apparaît pas dans les sorties', () async {
    final repository = FakeInventoryRepository(
      stockLines: <StockLine>[ponte],
      movementsList: <InventoryMovement>[
        movement('m1', 'feed-1', InventoryMovementType.consumption),
        // Le gestionnaire a receptionne une livraison le meme jour.
        movement('m2', 'feed-1', InventoryMovementType.purchase),
        // Une perte est une sortie : elle compte, et l'ecran la distingue.
        movement('m3', 'feed-1', InventoryMovementType.loss),
      ],
    );

    final rows = await containerWith(
      repository,
    ).read(feedExitsProvider((farmId: farmId, since: null, type: null)).future);

    expect(rows.map((m) => m.id), <String>['m1', 'm3']);
    expect(repository.requestedTypes, exitTypes);
  });

  test('seuls les articles d’aliment sont demandes au serveur', () async {
    final repository = FakeInventoryRepository(
      stockLines: <StockLine>[
        ponte,
        StockLine(
          item: item('feed-2', 'Démarrage', InventoryCategory.feed),
          level: null,
        ),
        StockLine(
          item: item('tool-1', 'Pelle', InventoryCategory.equipment),
          level: null,
        ),
      ],
      movementsList: const <InventoryMovement>[],
    );

    await containerWith(
      repository,
    ).read(feedExitsProvider((farmId: farmId, since: null, type: null)).future);

    expect(repository.requestedItemIds, <String>['feed-1', 'feed-2']);
  });

  test('le motif et la période partent au serveur', () async {
    final repository = FakeInventoryRepository(
      stockLines: <StockLine>[ponte],
      movementsList: const <InventoryMovement>[],
    );
    final since = DateTime(2026, 9);

    await containerWith(repository).read(
      feedExitsProvider((
        farmId: farmId,
        since: since,
        type: InventoryMovementType.loss,
      )).future,
    );

    expect(repository.requestedTypes, <InventoryMovementType>[
      InventoryMovementType.loss,
    ]);
    expect(repository.requestedSince, since);
    expect(repository.requestedLimit, feedExitsLimit);
  });

  test('sans article d’aliment, aucun mouvement n’est demande', () async {
    // La ferme ne tient que du materiel. Une liste d'identifiants VIDE ne
    // designe aucun article : la traiter comme « pas de filtre » remonterait
    // tout le stock dans un ecran qui n'attendait rien.
    final repository = FakeInventoryRepository(
      stockLines: const <StockLine>[],
      movementsList: <InventoryMovement>[
        movement('m1', 'tool-1', InventoryMovementType.consumption),
      ],
    );

    final rows = await containerWith(
      repository,
    ).read(feedExitsProvider((farmId: farmId, since: null, type: null)).future);

    expect(rows, isEmpty);
    expect(repository.requestedItemIds, isEmpty);
  });

  test('les sorties récentes couvrent sept jours, aujourd’hui compris', () {
    expect(recentExitsSince(DateTime(2026, 10, 13, 18)), DateTime(2026, 10, 7));
  });
}

/// Depot sans reseau, qui retient ce qu'on lui a demande.
class FakeInventoryRepository implements InventoryRepository {
  FakeInventoryRepository({
    required this.stockLines,
    required this.movementsList,
  });

  final List<StockLine> stockLines;
  final List<InventoryMovement> movementsList;

  /// Ce qu'a recu le dernier appel a [movements].
  List<String> requestedItemIds = <String>[];
  List<InventoryMovementType>? requestedTypes;
  DateTime? requestedSince;
  int? requestedLimit;

  @override
  Future<List<StockLine>> stock(
    String farmId, {
    InventoryCategory? category,
  }) async => stockLines
      .where((line) => category == null || line.item.category == category)
      .toList(growable: false);

  @override
  Future<List<InventoryMovement>> movements(
    String farmId, {
    String? itemId,
    List<String>? itemIds,
    List<InventoryMovementType>? types,
    DateTime? since,
    int limit = 50,
  }) async {
    requestedItemIds = itemIds ?? <String>[];
    requestedTypes = types;
    requestedSince = since;
    requestedLimit = limit;
    if (itemIds != null && itemIds.isEmpty) return const <InventoryMovement>[];

    return movementsList
        .where((m) => itemIds == null || itemIds.contains(m.itemId))
        .where((m) => types == null || types.contains(m.type))
        .toList(growable: false);
  }

  @override
  Future<List<InventoryItem>> items(
    String farmId, {
    InventoryCategory? category,
    bool activeOnly = true,
  }) async => <InventoryItem>[for (final line in stockLines) line.item];

  @override
  Future<Map<String, InventoryLevel>> levels(String farmId) async =>
      const <String, InventoryLevel>{};

  @override
  Future<Map<String, String>> authors(Iterable<String> userIds) async =>
      const <String, String>{};

  @override
  String newOperationId() => 'op';

  @override
  Future<InventoryItem> createItem({
    required String organizationId,
    required String farmId,
    required String name,
    required InventoryCategory category,
    required String unit,
    double? reorderThreshold,
    double? dailyRationPerHen,
    LivestockCategory? livestockCategory,
  }) => throw UnimplementedError();

  @override
  Future<InventoryMovement> recordMovement({
    required String organizationId,
    required String farmId,
    required String itemId,
    required InventoryMovementType type,
    required double quantity,
    required DateTime occurredOn,
    double? unitCost,
    String? currency,
    bool isOpening = false,
    StockDestination? destination,
    String? notes,
    String? operationId,
  }) => throw UnimplementedError();

  /// Ce qu'a recu le dernier appel a [history].
  ({
    String? itemId,
    bool? entries,
    String? search,
    List<String> ids,
    int limit,
  })?
  requestedHistory;

  @override
  Future<List<InventoryMovement>> history(
    String farmId, {
    String? itemId,
    bool? entries,
    String? search,
    Iterable<String> searchItemIds = const <String>[],
    int limit = 50,
  }) async {
    requestedHistory = (
      itemId: itemId,
      entries: entries,
      search: search,
      ids: searchItemIds.toList(),
      limit: limit,
    );
    return movementsList
        .where((m) => itemId == null || m.itemId == itemId)
        .where((m) => entries == null || m.type.isEntry == entries)
        .take(limit)
        .toList(growable: false);
  }

  @override
  Future<List<InventoryMovement>> related(String originalId) async =>
      movementsList
          .where(
            (m) =>
                m.id == originalId ||
                m.correctsMovementId == originalId ||
                m.reversesMovementId == originalId,
          )
          .toList(growable: false);

  @override
  Future<void> correctMovement(
    InventoryMovement original, {
    required double quantity,
    required String reason,
    required String operationId,
  }) => throw UnimplementedError();

  @override
  Future<void> cancelMovement(
    InventoryMovement original, {
    required String reason,
    required String operationId,
  }) => throw UnimplementedError();
}
