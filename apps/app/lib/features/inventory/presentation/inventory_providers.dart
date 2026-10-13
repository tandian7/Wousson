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
/// L'ecran Aliment ne sort que de l'aliment. Y montrer le materiel et les
/// produits veterinaires allongerait la liste sans rien apporter, et on
/// saisit debout, dans un poulailler.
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

/// Les sorties que la page Stocks propose, dans l'ordre des motifs.
const List<InventoryMovementType> exitTypes = <InventoryMovementType>[
  InventoryMovementType.consumption,
  InventoryMovementType.loss,
  InventoryMovementType.adjustmentOut,
  InventoryMovementType.transferOut,
];

/// Une demande d'historique : la ferme, depuis quand, quel motif.
///
/// `since` nul : tout l'historique, dans la limite de [feedExitsLimit].
/// `type` nul : tous les motifs de sortie.
typedef FeedExitsQuery = ({
  String farmId,
  DateTime? since,
  InventoryMovementType? type,
});

/// Plafond d'une lecture d'historique. La page pagine ce qu'elle a lu.
const int feedExitsLimit = 500;

/// Sorties d'aliment, du plus recent au plus ancien.
///
/// LES SORTIES D'ALIMENT, ET RIEN D'AUTRE. Articles, motifs et periode
/// partent au serveur, avant la limite : filtrer apres coup laisserait du
/// materiel ou des receptions occuper toute la liste.
///
/// Les receptions n'y figurent pas : l'historique repond a « qu'est-ce
/// qui est sorti », pas a « qu'est-il arrive au magasin ».
///
/// DEPEND DU STOCK, dont il tire les identifiants d'aliment : la liste que
/// l'inventaire affiche deja, pas une seconde lecture. Invalider
/// `stockProvider` apres une saisie recalcule donc aussi cette liste.
final feedExitsProvider =
    FutureProvider.family<List<InventoryMovement>, FeedExitsQuery>((
      ref,
      query,
    ) async {
      final stock = await ref.watch(stockProvider(query.farmId).future);

      return ref
          .watch(inventoryRepositoryProvider)
          .movements(
            query.farmId,
            itemIds: <String>[
              for (final line in stock)
                if (line.item.category == InventoryCategory.feed) line.item.id,
            ],
            types: switch (query.type) {
              final type? => <InventoryMovementType>[type],
              null => exitTypes,
            },
            since: query.since,
            limit: feedExitsLimit,
          );
    });

/// Premier jour des « sorties recentes » : les sept derniers jours,
/// aujourd'hui compris.
DateTime recentExitsSince(DateTime now) =>
    DateTime(now.year, now.month, now.day - 6);

/// Relit tout ce que la page Stocks affiche, apres une saisie.
void invalidateStock(WidgetRef ref, String farmId) {
  ref
    ..invalidate(stockProvider(farmId))
    ..invalidate(feedStockProvider(farmId))
    ..invalidate(movementsProvider(farmId))
    ..invalidate(feedExitsProvider)
    ..invalidate(itemMovementsProvider);
}

/// Mouvements d'UN article, du plus recent au plus ancien.
///
/// Le filtre part au serveur. Reprendre [movementsProvider] et trier apres
/// coup donnerait la part d'un article dans les cinquante derniers
/// mouvements de la ferme, soit rien du tout des qu'un autre article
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
