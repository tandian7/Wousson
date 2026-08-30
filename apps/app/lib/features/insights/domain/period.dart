import 'package:flutter/foundation.dart';

/// Maille d'agregation : jour, semaine, mois, annee.
///
/// Miroir de l'enum PostgreSQL `period_grain`. Voir ADR-010.
enum PeriodGrain {
  day('day', 'Jour', 'Aujourd hui'),
  week('week', 'Semaine', 'Cette semaine'),
  month('month', 'Mois', 'Ce mois-ci'),
  year('year', 'Annee', 'Cette annee');

  const PeriodGrain(this.wireName, this.label, this.currentLabel);

  /// Nom attendu par PostgreSQL. Une divergence ferait echouer l'appel.
  final String wireName;

  /// Libelle du selecteur : « Jour », « Semaine »...
  final String label;

  /// Libelle de la periode en cours : « Aujourd hui », « Cette semaine »...
  final String currentLabel;

  static PeriodGrain fromWire(String value) => values.firstWhere(
    (grain) => grain.wireName == value,
    orElse: () => throw ArgumentError.value(value, 'value', 'maille inconnue'),
  );

  /// Fenetre par defaut, en nombre de periodes remontees.
  ///
  /// Choisi pour que chaque maille raconte quelque chose : trente jours
  /// montrent la regularite d'une ponte, douze mois montrent une saison.
  /// Une fenetre unique en jours donnerait soit un graphique illisible en
  /// maille jour, soit une seule barre en maille annee.
  int get defaultSpan => switch (this) {
    PeriodGrain.day => 30,
    PeriodGrain.week => 12,
    PeriodGrain.month => 12,
    PeriodGrain.year => 5,
  };

  /// Debut de la fenetre par defaut, comptee depuis [reference].
  DateTime defaultFrom(DateTime reference) {
    final span = defaultSpan - 1;
    return switch (this) {
      PeriodGrain.day => reference.subtract(Duration(days: span)),
      PeriodGrain.week => reference.subtract(Duration(days: span * 7)),
      PeriodGrain.month => DateTime(reference.year, reference.month - span, 1),
      PeriodGrain.year => DateTime(reference.year - span, 1, 1),
    };
  }
}

/// Fenetre demandee : une maille et deux bornes, toutes deux incluses.
///
/// La convention de bornes est celle des fonctions PostgreSQL (ADR-010) :
/// `from` et `to` sont incluses, et portent sur la DATE METIER --
/// `collection_date`, `occurred_on`, `incurred_on` -- jamais sur
/// l'horodatage d'enregistrement. Une saisie faite lundi pour la journee de
/// dimanche appartient a dimanche.
@immutable
class PeriodWindow {
  const PeriodWindow({
    required this.grain,
    required this.from,
    required this.to,
  });

  /// Fenetre par defaut de cette maille, se terminant aujourd'hui.
  factory PeriodWindow.recent(PeriodGrain grain, {DateTime? now}) {
    final reference = now ?? DateTime.now();
    final today = DateTime(reference.year, reference.month, reference.day);

    return PeriodWindow(
      grain: grain,
      from: grain.defaultFrom(today),
      to: today,
    );
  }

  final PeriodGrain grain;
  final DateTime from;
  final DateTime to;

  @override
  bool operator ==(Object other) =>
      other is PeriodWindow &&
      other.grain == grain &&
      other.from == from &&
      other.to == to;

  @override
  int get hashCode => Object.hash(grain, from, to);
}
