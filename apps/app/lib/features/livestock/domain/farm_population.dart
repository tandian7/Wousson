import 'package:flutter/foundation.dart';

import 'livestock_category.dart';

/// Effectif d'une ferme, par categorie, lu dans la vue `farm_populations`.
///
/// Pas de `currentCount` : un ecran doit dire s'il compte des pondeuses ou
/// des poussins, sinon il divise des oeufs par des poussins.
@immutable
class FarmPopulation {
  const FarmPopulation({
    required this.farmId,
    this.layers = 0,
    this.chicks = 0,
    this.lastEventOn,
    this.hatchDate,
    this.chickHatchDate,
    this.hasLayerHistory = false,
    this.hasChickHistory = false,
  });

  /// Une ligne par categorie presente ; aucune pour une ferme sans evenement.
  factory FarmPopulation.fromRows(
    String farmId,
    Iterable<Map<String, dynamic>> rows,
  ) {
    var layers = 0;
    var chicks = 0;
    DateTime? lastEventOn;
    DateTime? hatchDate;
    DateTime? chickHatchDate;
    var hasLayerHistory = false;
    var hasChickHistory = false;

    for (final row in rows) {
      final count = (row['current_count'] as num?)?.toInt() ?? 0;
      final last = _date(row['last_event_on']);
      final hatch = _date(row['hatch_date']);

      switch (LivestockCategory.fromWire(row['category'] as String)) {
        case LivestockCategory.layer:
          layers = count;
          hatchDate = hatch;
          hasLayerHistory = true;
        case LivestockCategory.chick:
          chicks = count;
          chickHatchDate = hatch;
          hasChickHistory = true;
      }

      if (last != null && (lastEventOn == null || last.isAfter(lastEventOn))) {
        lastEventOn = last;
      }
    }

    return FarmPopulation(
      farmId: farmId,
      layers: layers,
      chicks: chicks,
      lastEventOn: lastEventOn,
      hatchDate: hatchDate,
      chickHatchDate: chickHatchDate,
      hasLayerHistory: hasLayerHistory,
      hasChickHistory: hasChickHistory,
    );
  }

  final String farmId;

  /// Le seul denominateur du taux de ponte.
  final int layers;

  /// Poulettes comprises, jusqu'a leur mise en ponte.
  final int chicks;

  final DateTime? lastEventOn;
  final DateTime? hatchDate;
  final DateTime? chickHatchDate;

  /// La categorie a-t-elle deja eu un evenement ? Vrai meme a effectif nul :
  /// une bande entierement mise en ponte garde sa carte.
  final bool hasLayerHistory;
  final bool hasChickHistory;

  /// Pondeuses d'abord ; une poussiniere ne voit que ses poussins.
  List<LivestockCategory> get shownCategories => <LivestockCategory>[
    if (hasLayerHistory || !hasChickHistory) LivestockCategory.layer,
    if (hasChickHistory) LivestockCategory.chick,
  ];

  /// Une mise en ponte ne le change pas.
  int get total => layers + chicks;

  int countOf(LivestockCategory category) => switch (category) {
    LivestockCategory.layer => layers,
    LivestockCategory.chick => chicks,
  };

  /// Fait apparaitre le choix de categorie a la saisie.
  bool get hasChicks => chicks > 0;

  /// `null` si l'eclosion est inconnue : on ne devine pas un age.
  int? ageInWeeksAt(DateTime date) => _weeks(hatchDate, date);

  int? chickAgeInWeeksAt(DateTime date) => _weeks(chickHatchDate, date);

  /// Oeufs / pondeuses x 100. `null` sans pondeuse, plutot qu'un 0 % alarmant.
  double? layingRate(int eggs) => layers <= 0 ? null : eggs / layers * 100;

  static int? _weeks(DateTime? origin, DateTime date) {
    if (origin == null) return null;

    final days = date.difference(origin).inDays;
    return days < 0 ? null : days ~/ 7;
  }

  static DateTime? _date(Object? value) =>
      value == null ? null : DateTime.parse(value as String);
}
