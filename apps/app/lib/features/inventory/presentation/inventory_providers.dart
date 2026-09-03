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

/// Sorties d'aliment, du plus recent au plus ancien.
///
/// L'HISTORIQUE DE L'AGENT, ET RIEN D'AUTRE. Deux filtres, chacun a sa
/// place :
///
///   les ARTICLES d'aliment  cote serveur, avant la limite de cinquante,
///                           sinon du materiel occuperait toute la liste ;
///   les SORTIES             cote client, sur `isEntry` -- l'enum Dart
///                           porte deja le sens, et le refaire en SQL
///                           donnerait deux definitions du mot « sortie ».
///
/// Les receptions du gestionnaire n'y figurent pas : l'ecran repond a
/// « qu'ai-je distribue », pas a « qu'est-il arrive au magasin ».
///
/// DEPEND DU STOCK ALIMENT, dont il tire les identifiants. Invalider
/// `feedStockProvider` apres une saisie recalcule donc aussi cette liste,
/// et la sortie apparait sans geste supplementaire.
final feedMovementsProvider =
    FutureProvider.family<List<InventoryMovement>, String>((ref, farmId) async {
      final feed = await ref.watch(feedStockProvider(farmId).future);

      final movements = await ref
          .watch(inventoryRepositoryProvider)
          .movements(
            farmId,
            itemIds: <String>[for (final line in feed) line.item.id],
          );

      return movements
          .where((movement) => !movement.type.isEntry)
          .toList(growable: false);
    });

/// Mouvements d'UN article, du plus recent au plus ancien.
///
/// Le filtre part au serveur. Reprendre [movementsProvider] et trier apres
/// coup donnerait la part d'un article dans les cinquante derniers
/// mouvements de la ferme -- soit rien du tout des qu'un autre article
/// bouge souvent.
final itemMovementsProvider =
    FutureProvider.family<
      List<InventoryMovement>,
      ({String farmId, String itemId})
    >((ref, key) {
      return ref
          .watch(inventoryRepositoryProvider)
          .movements(key.farmId, itemId: key.itemId);
    });

/// Mouvements d'un article et le nom de ceux qui les ont saisis.
///
/// LES NOMS PAR-DESSUS, PAS A LA PLACE. La liste des mouvements reste
/// [itemMovementsProvider] : l'invalider apres une saisie recalcule aussi
/// les noms, et une lecture de profils qui echoue ne fait pas disparaitre
/// l'historique.
typedef ItemHistory = ({
  List<InventoryMovement> movements,
  Map<String, String> authors,
});

final itemHistoryProvider =
    FutureProvider.family<ItemHistory, ({String farmId, String itemId})>((
      ref,
      key,
    ) async {
      final movements = await ref.watch(itemMovementsProvider(key).future);

      final authors = await ref
          .watch(inventoryRepositoryProvider)
          .authors(movements.map((m) => m.createdBy).whereType<String>());

      return (movements: movements, authors: authors);
    });
