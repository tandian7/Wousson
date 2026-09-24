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

  /// Premier jour de la periode qui contient [day].
  DateTime startOf(DateTime day) => switch (this) {
    PeriodGrain.day => DateTime(day.year, day.month, day.day),
    PeriodGrain.month => DateTime(day.year, day.month),
    PeriodGrain.year => DateTime(day.year),
  };

  /// Dernier jour de la periode qui commence a [start].
  ///
  /// Le « jour 0 du mois suivant » donne le dernier jour du mois, fevrier
  /// bissextile compris.
  DateTime endOf(DateTime start) => switch (this) {
    PeriodGrain.day => start,
    PeriodGrain.month => DateTime(start.year, start.month + 1, 0),
    PeriodGrain.year => DateTime(start.year, 12, 31),
  };

  /// La periode decalee de [by] crans. Construit par `DateTime(...)`
  /// plutot que par une `Duration` : un changement d'heure ne decale pas
  /// un jour.
  DateTime shift(DateTime start, int by) => switch (this) {
    PeriodGrain.day => DateTime(start.year, start.month, start.day + by),
    PeriodGrain.month => DateTime(start.year, start.month + by),
    PeriodGrain.year => DateTime(start.year + by),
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

  /// La seule periode [focus], arretee a aujourd'hui si elle est en cours.
  ///
  /// C'est la fenetre des listes et des totaux : la carte « Ventes » et la
  /// liste qu'elle ouvre lisent la meme.
  factory PeriodWindow.single(PeriodFocus focus, {DateTime? now}) {
    final grain = focus.grain;
    return PeriodWindow(
      grain: grain,
      from: focus.start,
      to: _notAfterToday(grain.endOf(focus.start), now),
    );
  }

  /// La fenetre par defaut de la maille, dont [focus] est la derniere
  /// periode. C'est celle des graphiques.
  factory PeriodWindow.endingAt(PeriodFocus focus, {DateTime? now}) {
    final grain = focus.grain;
    return PeriodWindow(
      grain: grain,
      from: grain.defaultFrom(focus.start),
      to: _notAfterToday(grain.endOf(focus.start), now),
    );
  }

  /// Ce que le graphique montre de la periode [focus] : son interieur, a
  /// la maille plus fine. Un mois se lit jour par jour, une annee mois par
  /// mois. Un jour seul ne fait pas un graphique : on montre les trente
  /// jours qui y menent.
  factory PeriodWindow.inside(PeriodFocus focus, {DateTime? now}) {
    final start = focus.start;
    return switch (focus.grain) {
      PeriodGrain.day => PeriodWindow(
        grain: PeriodGrain.day,
        from: PeriodGrain.day.shift(start, -(PeriodGrain.day.defaultSpan - 1)),
        to: _notAfterToday(start, now),
      ),
      PeriodGrain.month => PeriodWindow(
        grain: PeriodGrain.day,
        from: start,
        to: _notAfterToday(PeriodGrain.month.endOf(start), now),
      ),
      PeriodGrain.year => PeriodWindow(
        grain: PeriodGrain.month,
        from: start,
        to: _notAfterToday(PeriodGrain.year.endOf(start), now),
      ),
    };
  }

  static DateTime _notAfterToday(DateTime day, DateTime? now) {
    final reference = now ?? DateTime.now();
    final today = DateTime(reference.year, reference.month, reference.day);
    return day.isAfter(today) ? today : day;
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

/// La periode que l'utilisateur regarde : une maille et son premier jour.
///
/// Partagee entre Finance, Ventes, Depenses, Marges et Production : la
/// carte touchee et la liste qu'elle ouvre montrent la meme periode.
@immutable
class PeriodFocus {
  PeriodFocus(this.grain, DateTime day) : start = grain.startOf(day);

  /// La periode en cours de cette maille.
  factory PeriodFocus.current(PeriodGrain grain, {DateTime? now}) =>
      PeriodFocus(grain, now ?? DateTime.now());

  final PeriodGrain grain;
  final DateTime start;

  PeriodFocus get previous => PeriodFocus(grain, grain.shift(start, -1));

  PeriodFocus get next => PeriodFocus(grain, grain.shift(start, 1));

  /// Vrai pour la periode qui contient aujourd'hui. On ne va pas au-dela :
  /// une periode future n'a rien a montrer (ADR-015).
  bool isCurrent({DateTime? now}) =>
      start == grain.startOf(now ?? DateTime.now());

  /// Le reglage d'ouverture : le mois en cours. Le filtre ne s'affiche
  /// actif qu'en dehors de lui.
  bool isDefault({DateTime? now}) =>
      grain == PeriodGrain.month && isCurrent(now: now);

  @override
  bool operator ==(Object other) =>
      other is PeriodFocus && other.grain == grain && other.start == start;

  @override
  int get hashCode => Object.hash(grain, start);
}
