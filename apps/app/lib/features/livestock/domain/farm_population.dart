import 'package:flutter/foundation.dart';

/// Effectif d'une ferme.
///
/// JAMAIS STOCKE. `docs/architecture/ADR-003` en fait une regle : l'effectif
/// est une lecture des evenements, pas un compteur qu'on incremente. Un
/// compteur derive silencieusement ; une somme, non.
///
/// La somme est faite par PostgreSQL, dans la vue `farm_populations`. La
/// refaire dans l'application donnerait deux implementations d'une meme
/// regle, qui divergeraient un jour.
@immutable
class FarmPopulation {
  const FarmPopulation({
    required this.farmId,
    required this.currentCount,
    this.lastEventOn,
    this.hatchDate,
  });

  factory FarmPopulation.fromRow(Map<String, dynamic> row) => FarmPopulation(
    farmId: row['farm_id'] as String,
    currentCount: (row['current_count'] as num?)?.toInt() ?? 0,
    lastEventOn: row['last_event_on'] == null
        ? null
        : DateTime.parse(row['last_event_on'] as String),
    hatchDate: row['hatch_date'] == null
        ? null
        : DateTime.parse(row['hatch_date'] as String),
  );

  final String farmId;

  /// Effectif courant. Peut etre nul si le cheptel est entierement sorti.
  final int currentCount;

  final DateTime? lastEventOn;

  /// Eclosion du cheptel, portee par l'arrivage initial.
  final DateTime? hatchDate;

  /// Age du cheptel en semaines a la date donnee.
  ///
  /// Un taux de ponte ne s'interprete qu'a un age donne : 60 % a 25
  /// semaines est faible, a 75 semaines c'est normal. Retourne `null`
  /// quand l'eclosion est inconnue -- on ne devine pas un age.
  int? ageInWeeksAt(DateTime date) {
    final origin = hatchDate;
    if (origin == null) return null;

    final days = date.difference(origin).inDays;
    return days < 0 ? null : days ~/ 7;
  }

  /// Taux de ponte du jour, en pourcentage.
  ///
  /// « oeufs produits / poules presentes x 100 », regle fondatrice de
  /// CLAUDE.md. Retourne `null` sans effectif : diviser par zero donnerait
  /// un infini, et afficher 0 % laisserait croire a une catastrophe alors
  /// qu'il n'y a simplement aucune poule.
  double? layingRate(int eggs) =>
      currentCount <= 0 ? null : eggs / currentCount * 100;
}
