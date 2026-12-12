import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../livestock/presentation/livestock_providers.dart';
import '../domain/egg_collection.dart';

/// Collectes recentes d'une ferme.
final recentCollectionsProvider =
    FutureProvider.family<List<EggCollection>, String>((ref, farmId) {
      return ref.watch(collectionsRepositoryProvider).recent(farmId);
    });

/// Ferme et mois, pour relire une periode revolue.
@immutable
class FarmMonth {
  FarmMonth(this.farmId, DateTime month)
    : month = DateTime(month.year, month.month);

  final String farmId;

  /// Toujours ramene au premier du mois : deux dates du meme mois doivent
  /// designer la meme requete, sinon le cache la refait chaque jour.
  final DateTime month;

  FarmMonth shifted(int months) =>
      FarmMonth(farmId, DateTime(month.year, month.month + months));

  @override
  bool operator ==(Object other) =>
      other is FarmMonth &&
      other.farmId == farmId &&
      other.month.year == month.year &&
      other.month.month == month.month;

  @override
  int get hashCode => Object.hash(farmId, month.year, month.month);
}

/// Collectes d'un mois donne.
final monthlyCollectionsProvider =
    FutureProvider.family<List<EggCollection>, FarmMonth>((ref, query) {
      // Depend des collectes recentes : une saisie du jour doit apparaitre
      // dans le mois courant sans qu'on ait a rafraichir a la main.
      ref.watch(recentCollectionsProvider(query.farmId));

      return ref
          .watch(collectionsRepositoryProvider)
          .forMonth(query.farmId, query.month);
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
/// laisser compter pour rien.
///
/// `autoDispose`, comme [todayCollectionProvider] : relue a chaque ouverture
/// d'ecran, jamais reprise d'une visite precedente (ADR-030).
final collectionOnDayProvider = FutureProvider.autoDispose
    .family<EggCollection?, CollectionDay>((ref, query) {
      // Depend des collectes recentes pour se recalculer apres une saisie :
      // sans cela, l'ecran continuerait d'inviter a saisir un jour deja
      // enregistre.
      ref.watch(recentCollectionsProvider(query.farmId));

      return ref
          .watch(collectionsRepositoryProvider)
          .collectionOn(query.farmId, query.day);
    });

/// Pondeuses comptees au taux de ponte de ce jour-la, lues sur le serveur.
///
/// UNE SEULE DEFINITION. Le formulaire calculait son taux sur l'effectif
/// d'aujourd'hui : un rattrapage du 9 se divisait par les pondeuses du 12,
/// et Ponte affichait un autre chiffre pour la meme collecte.
final layersOnDayProvider = FutureProvider.autoDispose
    .family<int, CollectionDay>((ref, query) {
      // Une mise en ponte ou une mortalite saisie entre-temps invalide
      // l'effectif : le taux suit sans rouvrir la feuille.
      ref.watch(farmPopulationProvider(query.farmId));

      return ref
          .watch(collectionsRepositoryProvider)
          .layersOn(query.farmId, query.day);
    });

/// Collecte du jour courant. Raccourci pour les ecrans qui ne proposent pas
/// de choisir une date, l'Activite du gestionnaire, notamment.
///
/// `autoDispose` : la carte du jour de Ponte relit Supabase a chaque
/// ouverture (ADR-030).
final todayCollectionProvider = FutureProvider.autoDispose
    .family<EggCollection?, String>((ref, farmId) {
      return ref.watch(
        collectionOnDayProvider(CollectionDay(farmId, DateTime.now())).future,
      );
    });
