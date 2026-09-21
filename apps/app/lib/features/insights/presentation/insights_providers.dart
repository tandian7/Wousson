import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../livestock/domain/livestock_category.dart';
import '../domain/period.dart';
import '../domain/period_metrics.dart';

/// Maille choisie par l'utilisateur : jour, semaine, mois, annee.
///
/// EN MEMOIRE, comme le reste (ADR-008). Le choix se reprend a chaque
/// lancement, et c'est sans consequence : on repart du mois, qui est la
/// maille a laquelle une ferme se pilote.
class SelectedGrain extends Notifier<PeriodGrain> {
  @override
  PeriodGrain build() => PeriodGrain.month;

  void select(PeriodGrain grain) => state = grain;
}

final selectedGrainProvider = NotifierProvider<SelectedGrain, PeriodGrain>(
  SelectedGrain.new,
);

/// Fenetre courante, derivee de la maille choisie.
///
/// La fenetre dépend de la maille : trente jours en maille jour, cinq ans
/// en maille annee. Une fenetre unique donnerait soit un graphique
/// illisible, soit une seule barre.
final periodWindowProvider = Provider<PeriodWindow>((ref) {
  return PeriodWindow.recent(ref.watch(selectedGrainProvider));
});

/// Argument des providers d'indicateurs : une ferme et une fenetre.
///
/// `family` prend un seul parametre. Les passer separement obligerait a
/// deux `family` imbriquees, et un ecran finirait par lire la production
/// d'une fenetre et le cheptel d'une autre.
class InsightsQuery {
  const InsightsQuery(this.farmId, this.window, {this.category});

  final String farmId;
  final PeriodWindow window;

  /// Cheptel et aliment seulement. Sans elle, le total de la ferme.
  final LivestockCategory? category;

  @override
  bool operator ==(Object other) =>
      other is InsightsQuery &&
      other.farmId == farmId &&
      other.window == window &&
      other.category == category;

  @override
  int get hashCode => Object.hash(farmId, window, category);
}

final productionMetricsProvider =
    FutureProvider.family<List<ProductionMetrics>, InsightsQuery>((ref, query) {
      return ref
          .watch(insightsRepositoryProvider)
          .production(query.farmId, query.window);
    });

final livestockMetricsProvider =
    FutureProvider.family<List<LivestockMetrics>, InsightsQuery>((ref, query) {
      return ref
          .watch(insightsRepositoryProvider)
          .livestock(query.farmId, query.window, category: query.category);
    });

final feedMetricsProvider =
    FutureProvider.family<List<FeedMetrics>, InsightsQuery>((ref, query) {
      return ref
          .watch(insightsRepositoryProvider)
          .feed(query.farmId, query.window, category: query.category);
    });

final financeMetricsProvider =
    FutureProvider.family<List<FinanceMetrics>, InsightsQuery>((ref, query) {
      return ref
          .watch(insightsRepositoryProvider)
          .finance(query.farmId, query.window);
    });

final productionCostProvider =
    FutureProvider.family<List<ProductionCostMetrics>, InsightsQuery>((
      ref,
      query,
    ) {
      return ref
          .watch(insightsRepositoryProvider)
          .productionCost(query.farmId, query.window);
    });
