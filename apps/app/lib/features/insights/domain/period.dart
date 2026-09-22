import 'package:flutter/foundation.dart';

import '../../../core/i18n/l10n.dart';

/// Maille d'agregation : jour, semaine, mois, annee.
///
/// Miroir de l'enum PostgreSQL `period_grain`. Voir ADR-010.
/// TROIS MAILLES, PAS QUATRE. La semaine a ete retiree du selecteur : elle
/// donnait des libelles de barres illisibles, douze « 14/03 » a la
/// suite, impossibles a distinguer d'une maille jour, et personne ne
/// pilote une ferme a la semaine. On compte la journee, on arbitre au mois,
/// on compare a l'annee.
///
/// `period_grain` garde `'week'` cote PostgreSQL. Retirer une valeur d'un
/// enum PostgreSQL est une operation lourde, et celle-ci ne gene personne :
/// l'application ne l'envoie simplement plus. Le jour ou la semaine
/// reviendrait, il suffirait de rajouter la ligne ci-dessous.
enum PeriodGrain {
  day('day'),
  month('month'),
  year('year');

  const PeriodGrain(this.wireName);

  /// Nom attendu par PostgreSQL. Une divergence ferait echouer l'appel.
  final String wireName;

  /// Libelle du selecteur : « Jour », « Mois »...
  String labelIn(AppLocalizations l) => switch (this) {
    PeriodGrain.day => l.periodDay,
    PeriodGrain.month => l.periodMonth,
    PeriodGrain.year => l.periodYear,
  };

  /// Libelle de la periode en cours : « Aujourd hui », « Ce mois-ci »...
  String currentLabelIn(AppLocalizations l) => switch (this) {
    PeriodGrain.day => l.periodToday,
    PeriodGrain.month => l.periodThisMonth,
    PeriodGrain.year => l.periodThisYear,
  };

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
    PeriodGrain.month => 12,
    PeriodGrain.year => 5,
  };

  /// Debut de la fenetre par defaut, comptee depuis [reference].
  DateTime defaultFrom(DateTime reference) {
    final span = defaultSpan - 1;
    return switch (this) {
      PeriodGrain.day => reference.subtract(Duration(days: span)),
      PeriodGrain.month => DateTime(reference.year, reference.month - span, 1),
      PeriodGrain.year => DateTime(reference.year - span, 1, 1),
    };
  }
}

/// Fenetre demandee : une maille et deux bornes, toutes deux incluses.
///
/// La convention de bornes est celle des fonctions PostgreSQL (ADR-010) :
/// `from` et `to` sont incluses, et portent sur la DATE METIER,
/// `collection_date`, `occurred_on`, `incurred_on`, jamais sur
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
