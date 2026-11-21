import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../notifications/presentation/notifications_providers.dart';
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
    ..invalidate(itemMovementsProvider)
    ..invalidate(stockHistoryProvider)
    ..invalidate(relatedMovementsProvider)
    // Un stock qui passe sous son seuil, ou le retrouve, change les
    // alertes : elles se recalculent sans attendre un rechargement.
    ..invalidate(notificationsProvider);
}

/// Une demande d'historique unifie : article, sens, recherche, et combien
/// de lignes. `entries` nul : entrees et sorties.
typedef StockHistoryQuery = ({
  String farmId,
  String? itemId,
  bool? entries,
  String search,
  int limit,
});

/// Lignes lues a chaque « Afficher plus ».
const int stockHistoryPage = 50;

/// Historique des entrees et des sorties, du plus recent au plus ancien.
///
/// La recherche porte aussi sur le nom des articles : ceux qui
/// correspondent partent au serveur avec elle, tires du stock deja lu.
final stockHistoryProvider =
    FutureProvider.family<List<InventoryMovement>, StockHistoryQuery>((
      ref,
      query,
    ) async {
      final needle = query.search.trim().toLowerCase();
      final matching = needle.isEmpty
          ? const <String>[]
          : <String>[
              for (final line in await ref.watch(
                stockProvider(query.farmId).future,
              ))
                if (line.item.name.toLowerCase().contains(needle)) line.item.id,
            ];

      return ref
          .watch(inventoryRepositoryProvider)
          .history(
            query.farmId,
            itemId: query.itemId,
            entries: query.entries,
            search: query.search,
            searchItemIds: matching,
            limit: query.limit,
          );
    });

/// L'historique unifie et le nom de ceux qui l'ont saisi.
///
/// Les noms par-dessus la liste : invalider l'historique les relit aussi.
final stockHistoryWithAuthorsProvider =
    FutureProvider.family<MovementsWithAuthors, StockHistoryQuery>((
      ref,
      query,
    ) async {
      final movements = await ref.watch(stockHistoryProvider(query).future);
      final ids = movements.map((m) => m.createdBy).whereType<String>();

      // Une lecture de profils qui echoue ne fait pas disparaitre
      // l'historique : la colonne Auteur dit « Non renseigné ».
      Map<String, String> authors;
      try {
        authors = await ref.watch(inventoryRepositoryProvider).authors(ids);
      } on Object {
        authors = const <String, String>{};
      }
      return (movements: movements, authors: authors);
    });

/// Un mouvement, ses corrections et son annulation.
final relatedMovementsProvider =
    FutureProvider.family<List<InventoryMovement>, String>((ref, originalId) {
      return ref.watch(inventoryRepositoryProvider).related(originalId);
    });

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

/// Des mouvements et le nom de ceux qui les ont saisis.
typedef MovementsWithAuthors = ({
  List<InventoryMovement> movements,
  Map<String, String> authors,
});

/// Nom d'un auteur de mouvement. Nul s'il n'est pas lisible : l'ecran ne
/// l'invente pas.
final movementAuthorProvider = FutureProvider.family<String?, String>((
  ref,
  userId,
) async {
  final names = await ref.watch(inventoryRepositoryProvider).authors(<String>[
    userId,
  ]);
  return names[userId];
});
