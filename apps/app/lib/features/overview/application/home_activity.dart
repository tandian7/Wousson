import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../inventory/domain/inventory.dart';
import '../../inventory/presentation/inventory_providers.dart';
import '../../livestock/domain/livestock_event.dart';
import '../../livestock/presentation/livestock_providers.dart';
import '../../production/domain/egg_collection.dart';
import '../../production/presentation/collection_providers.dart';

/// Une ligne du fil « Dernieres activites » de l'accueil.
///
/// Trois gestes de terrain seulement : la collecte, le mouvement de cheptel
/// et le mouvement de stock. Une vente ou une depense se lit dans Argent.
@immutable
sealed class HomeActivity {
  const HomeActivity();

  /// Le jour du geste, pas celui de sa saisie (ADR-010). Aucune heure :
  /// la base ne date les gestes qu'au jour.
  DateTime get day;
}

final class CollectionActivity extends HomeActivity {
  const CollectionActivity(this.collection);

  final EggCollection collection;

  @override
  DateTime get day => collection.collectionDate;
}

final class LivestockActivity extends HomeActivity {
  const LivestockActivity(this.event);

  final LivestockEvent event;

  @override
  DateTime get day => event.occurredOn;
}

final class StockActivity extends HomeActivity {
  const StockActivity(this.movement, this.item);

  final InventoryMovement movement;

  /// Null si l'article n'est plus au stock de la ferme : la ligne garde
  /// alors le geste, sans nom.
  final InventoryItem? item;

  @override
  DateTime get day => movement.occurredOn;
}

/// Combien de lignes l'accueil montre.
const int homeActivityCount = 5;

/// Les gestes les plus recents, toutes sources confondues.
///
/// Relit les trois listes que les ecrans Ponte, Cheptel et Stock lisent
/// deja : une saisie invalidee la-bas reapparait ici sans autre geste.
final homeActivityProvider = FutureProvider.autoDispose
    .family<List<HomeActivity>, String>((ref, farmId) async {
      final (collections, events, movements, stock) = await (
        ref.watch(recentCollectionsProvider(farmId).future),
        ref.watch(livestockEventsProvider(farmId).future),
        ref.watch(movementsProvider(farmId).future),
        ref.watch(stockProvider(farmId).future),
      ).wait;

      return mergeActivities(
        collections: collections,
        events: events,
        movements: movements,
        items: <String, InventoryItem>{
          for (final line in stock) line.item.id: line.item,
        },
      );
    });

/// Fusion pure, testable sans Supabase.
///
/// Du plus recent au plus ancien. A jour egal, l'ordre des sources est
/// garde : collecte, puis cheptel, puis stock.
@visibleForTesting
List<HomeActivity> mergeActivities({
  required List<EggCollection> collections,
  required List<LivestockEvent> events,
  required List<InventoryMovement> movements,
  required Map<String, InventoryItem> items,
}) {
  final all = <HomeActivity>[
    for (final collection in collections) CollectionActivity(collection),
    // Un arrivage annule ne compte plus nulle part (ADR-037).
    for (final event in events)
      if (!event.isCancelled) LivestockActivity(event),
    for (final movement in movements)
      StockActivity(movement, items[movement.itemId]),
  ];
  // `sort` n'est pas stable : l'index departage les egalites.
  final indexed = all.indexed.toList()
    ..sort((a, b) {
      final byDay = b.$2.day.compareTo(a.$2.day);
      return byDay != 0 ? byDay : a.$1.compareTo(b.$1);
    });
  return <HomeActivity>[
    for (final (_, activity) in indexed.take(homeActivityCount)) activity,
  ];
}
