import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../domain/inventory.dart';

/// Stock complet d'une ferme : articles et niveaux assembles.
final stockProvider = FutureProvider.family<List<StockLine>, String>((
  ref,
  farmId,
) {
  return ref.watch(inventoryRepositoryProvider).stock(farmId);
});

/// Aliment seulement.
///
/// L'agent terrain ne sort que de l'aliment. Lui montrer le materiel et les
/// produits veterinaires allongerait sa liste sans rien lui apporter -- et
/// il saisit debout, dans un poulailler.
final feedStockProvider = FutureProvider.family<List<StockLine>, String>((
  ref,
  farmId,
) {
  return ref
      .watch(inventoryRepositoryProvider)
      .stock(farmId, category: InventoryCategory.feed);
});

/// Derniers mouvements d'une ferme.
final movementsProvider =
    FutureProvider.family<List<InventoryMovement>, String>((ref, farmId) {
      return ref.watch(inventoryRepositoryProvider).movements(farmId);
    });
