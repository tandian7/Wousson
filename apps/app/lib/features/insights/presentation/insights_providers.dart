import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../livestock/domain/livestock_category.dart';
import '../domain/period.dart';
import '../domain/period_metrics.dart';

/// Periode choisie par l'utilisateur : une maille, et laquelle.
///
/// EN MEMOIRE, comme le reste (ADR-008). On repart a chaque lancement du
/// mois en cours, la maille a laquelle une ferme se pilote.
///
/// LA PERIODE NE SUIT PAS L'UTILISATEUR D'UN ECRAN A L'AUTRE. Le 6 decembre
/// choisi sur Ponte s'appliquait encore aux Ventes, qui annoncaient « Aucune
/// vente » pour le mois. Changer d'ecran revient au mois en cours, sauf
/// quand l'ecran quitte la transmet lui-meme ([carry]).
class SelectedPeriod extends Notifier<PeriodFocus> {
  String? _screen;
  bool _carried = false;

  @override
  PeriodFocus build() => PeriodFocus.current(PeriodGrain.month);

  void select(PeriodFocus focus) {
    if (focus.start.isAfter(DateTime.now())) return;
    state = focus;
  }

  /// Le reglage par defaut : le mois en cours.
  void reset() => state = PeriodFocus.current(PeriodGrain.month);

  /// Choisit [focus] pour l'ecran qu'on s'apprete a ouvrir : la carte
  /// touchee et la liste qu'elle ouvre montrent les memes chiffres.
  void carry(PeriodFocus focus) {
    select(focus);
    _carried = true;
  }

  /// L'ecran affiche est desormais [path]. Le routeur l'appelle a chaque
  /// navigation ; une requete ou un retour sur le meme ecran n'y change rien.
  void enterScreen(String path) {
    if (path == _screen) return;
    _screen = path;
    if (_carried) {
      _carried = false;
      return;
    }
    if (!state.isDefault()) reset();
  }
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
