import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

import '../../livestock/domain/livestock_category.dart';
import '../../livestock/domain/livestock_event.dart' show asDate;
import '../domain/period.dart';
import '../domain/period_metrics.dart';

/// Suivi par periode : jour, semaine, mois, annee.
///
/// APPELLE LES FONCTIONS POSTGRESQL, ne recalcule rien. Voir
/// `docs/architecture/ADR-010-suivi-par-periode.md` : l'agregation vit
/// dans la base, la ou vivent les evenements. La refaire ici donnerait une
/// seconde implementation de chaque regle metier.
///
/// Ces fonctions sont en `security invoker` : elles lisent avec les droits
/// de l'appelant, donc RLS s'applique. Le `farm_id` transmis borne le
/// volume, il ne garde aucun secret -- une ferme hors perimetre renverrait
/// des periodes vides, pas les donnees du voisin.
class InsightsRepository {
  const InsightsRepository(this._client);

  final supabase.SupabaseClient _client;

  Future<List<ProductionMetrics>> production(
    String farmId,
    PeriodWindow window,
  ) async {
    final rows = await _call('production_by_period', farmId, window);
    return rows.map(ProductionMetrics.fromRow).toList(growable: false);
  }

  /// Sans [category], le total de la ferme -- comme avant l'ADR-021.
  Future<List<LivestockMetrics>> livestock(
    String farmId,
    PeriodWindow window, {
    LivestockCategory? category,
  }) async {
    final rows = await _call(
      'livestock_by_period',
      farmId,
      window,
      category: category,
    );
    return rows.map(LivestockMetrics.fromRow).toList(growable: false);
  }

  /// Avec [category], la consommation ne retient que l'aliment de cette
  /// categorie et les poules-jours que son effectif. Sans, un ratio qui
  /// melange 120 g de pondeuse et 45 g de poussin.
  Future<List<FeedMetrics>> feed(
    String farmId,
    PeriodWindow window, {
    LivestockCategory? category,
  }) async {
    final rows = await _call(
      'feed_by_period',
      farmId,
      window,
      category: category,
    );
    return rows.map(FeedMetrics.fromRow).toList(growable: false);
  }

  Future<List<FinanceMetrics>> finance(
    String farmId,
    PeriodWindow window,
  ) async {
    final rows = await _call('finance_by_period', farmId, window);
    return rows.map(FinanceMetrics.fromRow).toList(growable: false);
  }

  Future<List<ProductionCostMetrics>> productionCost(
    String farmId,
    PeriodWindow window,
  ) async {
    final rows = await _call('production_cost_by_period', farmId, window);
    return rows.map(ProductionCostMetrics.fromRow).toList(growable: false);
  }

  /// Les cinq fonctions partagent exactement la meme signature. Deux
  /// d'entre elles acceptent en plus une categorie facultative.
  ///
  /// Une seule construction d'appel : si les noms de parametres changent
  /// cote base, il n'y a qu'un endroit a corriger, et pas cinq dont l'un
  /// serait oublie.
  Future<List<Map<String, dynamic>>> _call(
    String function,
    String farmId,
    PeriodWindow window, {
    LivestockCategory? category,
  }) async {
    final rows = await _client.rpc<List<dynamic>>(
      function,
      params: <String, Object?>{
        'p_farm_id': farmId,
        'p_grain': window.grain.wireName,
        'p_from': asDate(window.from),
        'p_to': asDate(window.to),
        if (category != null) 'p_category': category.wireName,
      },
    );

    return rows.cast<Map<String, dynamic>>();
  }
}
