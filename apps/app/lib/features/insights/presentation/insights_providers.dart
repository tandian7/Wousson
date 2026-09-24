import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../livestock/domain/livestock_category.dart';
import '../domain/period.dart';
import '../domain/period_metrics.dart';

/// Periode choisie par l'utilisateur : une maille, et laquelle.
///
/// EN MEMOIRE, comme le reste (ADR-008). On repart a chaque lancement du
/// mois en cours, la maille a laquelle une ferme se pilote.
class SelectedPeriod extends Notifier<PeriodFocus> {
  @override
  PeriodFocus build() => PeriodFocus.current(PeriodGrain.month);

  void select(PeriodFocus focus) {
    if (focus.start.isAfter(DateTime.now())) return;
    state = focus;
  }

  /// Le reglage par defaut : le mois en cours.
  void reset() => state = PeriodFocus.current(PeriodGrain.month);
}

final selectedPeriodProvider = NotifierProvider<SelectedPeriod, PeriodFocus>(
  SelectedPeriod.new,
);

final selectedGrainProvider = Provider<PeriodGrain>(
  (ref) => ref.watch(selectedPeriodProvider).grain,
);

/// Fenetre des graphiques : trente jours, douze mois ou cinq ans, dont la
/// periode choisie est la derniere barre.
final periodWindowProvider = Provider<PeriodWindow>((ref) {
  return PeriodWindow.endingAt(ref.watch(selectedPeriodProvider));
});

/// Le graphique de Ponte : l'interieur de la periode choisie.
final chartWindowProvider = Provider<PeriodWindow>((ref) {
  return PeriodWindow.inside(ref.watch(selectedPeriodProvider));
});

/// La seule periode choisie : celle des listes et de leurs totaux.
final focusedWindowProvider = Provider<PeriodWindow>((ref) {
  return PeriodWindow.single(ref.watch(selectedPeriodProvider));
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

  /// Cheptel et aliment seulement ; sans elle, le total.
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

/// Production par periode : chiffres et graphique de Ponte.
///
/// `autoDispose` : rien ne survit a la fermeture de l'ecran. Chaque
/// ouverture relit Supabase, et un effacement fait sur un autre telephone
/// y apparait sans rafraichissement (ADR-030).
final productionMetricsProvider = FutureProvider.autoDispose
    .family<List<ProductionMetrics>, InsightsQuery>((ref, query) {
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
