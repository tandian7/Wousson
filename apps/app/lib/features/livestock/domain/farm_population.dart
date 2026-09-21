import 'package:flutter/foundation.dart';

import 'livestock_category.dart';

/// Effectif d'une ferme, par categorie.
///
/// JAMAIS STOCKE. `docs/architecture/ADR-003` en fait une regle : l'effectif
/// est une lecture des evenements, pas un compteur qu'on incremente. Un
/// compteur derive silencieusement ; une somme, non.
///
/// La somme est faite par PostgreSQL, dans la vue `farm_populations`, qui
/// rend une ligne par categorie. La refaire dans l'application donnerait
/// deux implementations d'une meme regle, qui divergeraient un jour.
///
/// DEUX CHIFFRES, ET UN TOTAL QUI N'EST QUE LEUR SOMME. Il n'y a pas de
/// `currentCount` : un ecran qui lirait « l'effectif » sans dire lequel
/// diviserait des oeufs par des poussins (ADR-021).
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

  /// Les lignes de `farm_populations` d'une ferme : une par categorie
  /// presente, aucune si la ferme n'a jamais eu d'evenement.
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

  /// Pondeuses presentes. Le seul denominateur du taux de ponte.
  final int layers;

  /// Poussins presents, poulettes comprises jusqu'a leur mise en ponte.
  final int chicks;

  final DateTime? lastEventOn;

  /// Eclosion des pondeuses, portee par leur arrivage initial. C'est leur
  /// age qui interprete un taux de ponte.
  final DateTime? hatchDate;

  /// Eclosion de la bande de poussins.
  final DateTime? chickHatchDate;

  /// La categorie a-t-elle deja connu un evenement ? La vue ne rend une
  /// ligne que dans ce cas, meme a effectif nul : une bande entierement
  /// mise en ponte garde sa ligne, et sa carte le mois de la bascule.
  final bool hasLayerHistory;
  final bool hasChickHistory;

  /// Les categories a montrer, pondeuses d'abord. Une ferme qui n'a
  /// jamais eu de poussins ne voit que ses pondeuses ; une poussiniere ne
  /// voit que ses poussins.
  List<LivestockCategory> get shownCategories => <LivestockCategory>[
    if (hasLayerHistory || !hasChickHistory) LivestockCategory.layer,
    if (hasChickHistory) LivestockCategory.chick,
  ];

  /// Toutes categories. Les deux cotes d'une mise en ponte s'annulent : il
  /// ne bouge pas quand un poussin devient pondeuse.
  int get total => layers + chicks;

  int countOf(LivestockCategory category) => switch (category) {
    LivestockCategory.layer => layers,
    LivestockCategory.chick => chicks,
  };

  /// La ferme eleve-t-elle des poussins en ce moment ?
  ///
  /// C'est ce qui fait apparaitre le choix de categorie a la saisie : une
  /// ferme qui n'a que des pondeuses ne paie pas un choix de plus a chaque
  /// mortalite (ADR-021).
  bool get hasChicks => chicks > 0;

  /// Age des pondeuses en semaines a la date donnee.
  ///
  /// Un taux de ponte ne s'interprete qu'a un age donne : 60 % a 25
  /// semaines est faible, a 75 semaines c'est normal. Retourne `null`
  /// quand l'eclosion est inconnue -- on ne devine pas un age.
  int? ageInWeeksAt(DateTime date) => _weeks(hatchDate, date);

  /// Age de la bande de poussins en semaines.
  int? chickAgeInWeeksAt(DateTime date) => _weeks(chickHatchDate, date);

  /// Taux de ponte du jour, en pourcentage.
  ///
  /// « oeufs produits / pondeuses presentes x 100 ». Les poussins ne sont
  /// jamais au denominateur. Retourne `null` sans pondeuse : afficher 0 %
  /// laisserait croire a une catastrophe alors qu'aucune bete n'est censee
  /// pondre.
  double? layingRate(int eggs) => layers <= 0 ? null : eggs / layers * 100;

  static int? _weeks(DateTime? origin, DateTime date) {
    if (origin == null) return null;

    final days = date.difference(origin).inDays;
    return days < 0 ? null : days ~/ 7;
  }

  static DateTime? _date(Object? value) =>
      value == null ? null : DateTime.parse(value as String);
}
