import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../domain/egg_collection.dart';

/// Collectes recentes d'une ferme.
final recentCollectionsProvider =
    FutureProvider.family<List<EggCollection>, String>((ref, farmId) {
      return ref.watch(collectionsRepositoryProvider).recent(farmId);
    });

/// Ferme et journee, pour interroger une date precise.
///
/// L'ecran de collecte permet de rattraper une journee manquee : il ne peut
/// donc plus se contenter de demander « et aujourd'hui ? ».
@immutable
class CollectionDay {
  const CollectionDay(this.farmId, this.day);

  final String farmId;
  final DateTime day;

  @override
  bool operator ==(Object other) =>
      other is CollectionDay &&
      other.farmId == farmId &&
      other.day.year == day.year &&
      other.day.month == day.month &&
      other.day.day == day.day;

  @override
  int get hashCode => Object.hash(farmId, day.year, day.month, day.day);
}

/// Collecte deja enregistree ce jour-la pour cette ferme, s'il y en a une.
///
/// C'est ce qui permet a l'ecran de le dire AVANT la saisie plutot que de
/// laisser l'agent compter pour rien.
final collectionOnDayProvider =
    FutureProvider.family<EggCollection?, CollectionDay>((ref, query) {
      // Depend des collectes recentes pour se recalculer apres une saisie :
      // sans cela, l'ecran continuerait d'inviter a saisir un jour deja
      // enregistre.
      ref.watch(recentCollectionsProvider(query.farmId));

      return ref
          .watch(collectionsRepositoryProvider)
          .collectionOn(query.farmId, query.day);
    });

/// Collecte du jour courant. Raccourci pour les ecrans qui ne proposent pas
/// de choisir une date -- l'Activite du gestionnaire, notamment.
final todayCollectionProvider = FutureProvider.family<EggCollection?, String>((
  ref,
  farmId,
) {
  return ref.watch(
    collectionOnDayProvider(CollectionDay(farmId, DateTime.now())).future,
  );
});
