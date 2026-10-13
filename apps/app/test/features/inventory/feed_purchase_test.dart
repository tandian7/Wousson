import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/providers.dart';
import 'package:wousson/features/inventory/domain/inventory.dart';
import 'package:wousson/features/inventory/presentation/inventory_providers.dart';

import 'feed_movements_test.dart' show FakeInventoryRepository;

/// L'achat d'aliment et l'historique unifie, cote client (ADR-036).
///
/// Le serveur convertit et calcule ; ces fonctions ne servent qu'a
/// l'apercu. Elles doivent pourtant rendre le meme chiffre : un apercu
/// different de ce qui entre en stock serait pire qu'aucun apercu.
void main() {
  group('conversion', () {
    test('10 sacs de 50 kg font 500 kg', () {
      const packaging = FeedPackaging(
        count: 10,
        unit: 'kg',
        size: 50,
        container: PackageContainer.bag,
      );
      expect(packaging.receivedIn('kg'), 500);
    });

    test('1,5 tonne fait 1 500 kg', () {
      expect(
        const FeedPackaging(count: 1.5, unit: 'tonne').receivedIn('kg'),
        1500,
      );
    });

    test('des sacs en kg dans un article tenu en tonnes', () {
      const packaging = FeedPackaging(
        count: 20,
        unit: 'kg',
        size: 50,
        container: PackageContainer.bag,
      );
      expect(packaging.receivedIn('tonne'), 1);
    });

    test('3 bidons de 20 L font 60 litres', () {
      const packaging = FeedPackaging(
        count: 3,
        unit: 'litre',
        size: 20,
        container: PackageContainer.can,
      );
      expect(packaging.receivedIn('L'), 60);
    });

    test('des litres ne deviennent jamais des kilos', () {
      expect(
        const FeedPackaging(count: 5, unit: 'litre').receivedIn('kg'),
        isNull,
      );
      expect(unitFactor('sac', 'kg'), isNull);
    });

    test('un article tenu en sacs ne recoit que des sacs', () {
      expect(const FeedPackaging(count: 12, unit: 'sac').receivedIn('sac'), 12);
    });

    test('les quantites decimales gardent trois decimales', () {
      expect(
        const FeedPackaging(count: 0.3333, unit: 'tonne').receivedIn('kg'),
        333.3,
      );
    });
  });

  group('coût unitaire', () {
    test('2 500 000 pour 500 kg font 5 000 par kg', () {
      expect(feedUnitCost(2500000, 500), 5000);
    });

    test('250 pour 500 kg font 0,5 par kg', () {
      expect(feedUnitCost(250, 500), 0.5);
    });

    test('arrondi a quatre decimales, comme en base', () {
      expect(feedUnitCost(100, 3), 33.3333);
    });
  });

  group('motifs', () {
    test('le stock initial porte son propre libelle', () {
      final m = InventoryMovement(
        id: 'm',
        organizationId: 'o',
        farmId: 'f',
        itemId: 'i',
        type: InventoryMovementType.adjustmentIn,
        quantity: 10,
        occurredOn: DateTime(2026, 10),
        operationId: 'op',
        isOpening: true,
      );
      expect(m.toPayload()['is_opening'], isTrue);
    });

    test('corrections, pertes et transferts exigent une justification', () {
      expect(
        <InventoryMovementType>[
          for (final t in InventoryMovementType.values)
            if (t.needsJustification) t,
        ],
        <InventoryMovementType>[
          InventoryMovementType.adjustmentIn,
          InventoryMovementType.transferIn,
          InventoryMovementType.loss,
          InventoryMovementType.adjustmentOut,
          InventoryMovementType.transferOut,
        ],
      );
    });

    test('une entree venue d une depense ne se corrige pas depuis Stocks', () {
      final m = InventoryMovement(
        id: 'm',
        organizationId: 'o',
        farmId: 'f',
        itemId: 'i',
        type: InventoryMovementType.purchase,
        quantity: 10,
        occurredOn: DateTime(2026, 10),
        operationId: 'op',
        expenseId: 'e',
      );
      expect(m.isAdjustable, isFalse);
    });

    test('un mouvement annule ne se corrige plus', () {
      final m = InventoryMovement(
        id: 'm',
        organizationId: 'o',
        farmId: 'f',
        itemId: 'i',
        type: InventoryMovementType.loss,
        quantity: 10,
        occurredOn: DateTime(2026, 10),
        operationId: 'op',
      ).withStatus(MovementStatus.cancelled);
      expect(m.isAdjustable, isFalse);
    });

    test('la destination par defaut est la categorie de l article', () {
      expect(StockDestination.fromCategory(null), StockDestination.shared);
    });
  });

  group('historique unifie', () {
    InventoryItem item(String id, String name) => InventoryItem(
      id: id,
      organizationId: 'o',
      farmId: 'farm',
      name: name,
      category: InventoryCategory.feed,
      unit: 'kg',
    );

    test('article, sens et recherche partent au serveur', () async {
      final repository = FakeInventoryRepository(
        stockLines: <StockLine>[
          StockLine(item: item('mais', 'Maïs'), level: null),
          StockLine(item: item('conc', 'Concentré pondeuses'), level: null),
        ],
        movementsList: const <InventoryMovement>[],
      );
      final container = ProviderContainer(
        overrides: [inventoryRepositoryProvider.overrideWithValue(repository)],
      );
      addTearDown(container.dispose);

      await container.read(
        stockHistoryProvider((
          farmId: 'farm',
          itemId: 'mais',
          entries: false,
          search: 'maï',
          limit: 50,
        )).future,
      );

      final asked = repository.requestedHistory!;
      expect(asked.itemId, 'mais');
      expect(asked.entries, isFalse);
      expect(asked.search, 'maï');
      // Le nom de l'article cherche part avec la recherche.
      expect(asked.ids, <String>['mais']);
      expect(asked.limit, 50);
    });
  });
}
