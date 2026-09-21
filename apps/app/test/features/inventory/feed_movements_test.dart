import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/providers.dart';
import 'package:wousson/features/inventory/data/inventory_repository.dart';
import 'package:wousson/features/inventory/domain/inventory.dart';
import 'package:wousson/features/inventory/presentation/inventory_providers.dart';
import 'package:wousson/features/livestock/domain/livestock_category.dart';

/// L'historique de l'ecran Aliment.
///
/// Deux proprietes, et elles ne se voient pas a la lecture de l'ecran :
///
///   1. il ne montre QUE des sorties -- une reception du gestionnaire n'a
///      rien a faire dans « qu'ai-je distribue » ;
///   2. il ne demande QUE les articles d'aliment, et il les demande au
///      serveur -- filtrer apres coup laisserait la limite de cinquante
///      tomber sur du materiel, et l'ecran montrerait une liste vide alors
///      que de l'aliment est sorti ce matin.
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

  test('une réception n’apparaît pas dans les sorties', () async {
    final repository = FakeInventoryRepository(
      stockLines: <StockLine>[
        StockLine(
          item: item('feed-1', 'Ponte', InventoryCategory.feed),
          level: null,
        ),
      ],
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
    ).read(feedMovementsProvider(farmId).future);

    expect(
      rows.map((m) => m.id),
      <String>['m1', 'm3'],
      reason: 'seules les sorties composent l’historique de l’aliment',
    );
  });

  test('seuls les articles d’aliment sont demandes au serveur', () async {
    final repository = FakeInventoryRepository(
      stockLines: <StockLine>[
        StockLine(
          item: item('feed-1', 'Ponte', InventoryCategory.feed),
          level: null,
        ),
        StockLine(
          item: item('feed-2', 'Démarrage', InventoryCategory.feed),
          level: null,
        ),
      ],
      movementsList: const <InventoryMovement>[],
    );

    await containerWith(repository).read(feedMovementsProvider(farmId).future);

    expect(
      repository.requestedItemIds,
      <String>['feed-1', 'feed-2'],
      reason: 'le filtre part au serveur, avant la limite de cinquante lignes',
    );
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

    final container = containerWith(repository);
    final rows = await container.read(feedMovementsProvider(farmId).future);

    expect(rows, isEmpty);
    expect(repository.requestedItemIds, isEmpty);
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

  /// Identifiants transmis au dernier appel a [movements].
  List<String> requestedItemIds = <String>[];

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
    int limit = 50,
  }) async {
    requestedItemIds = itemIds ?? <String>[];
    if (itemIds != null && itemIds.isEmpty) return const <InventoryMovement>[];

    return movementsList
        .where((m) => itemIds == null || itemIds.contains(m.itemId))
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
    String? reversesMovementId,
    String? notes,
  }) => throw UnimplementedError();

  @override
  Future<InventoryMovement> reverse(
    InventoryMovement original, {
    required String reason,
  }) => throw UnimplementedError();
}
