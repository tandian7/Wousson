import 'package:flutter/foundation.dart';
import '../../../shared/utils/french_number.dart';

/// Un mois arrete par le responsable, pour une ferme.
///
/// Miroir de la table `period_closures` (ADR-016). Une ligne existe quand
/// le mois est clos ; son absence vaut mois ouvert. C'est pour cela qu'on
/// ne modelise pas un statut : il n'y a rien a stocker pour un mois qui
/// n'a pas ete arrete.
@immutable
class PeriodClosure {
  const PeriodClosure({
    required this.farmId,
    required this.month,
    required this.closedAt,
    this.closedBy,
    this.note,
  });

  factory PeriodClosure.fromRow(Map<String, dynamic> row) => PeriodClosure(
    farmId: row['farm_id'] as String,
    month: DateTime.parse(row['period_month'] as String),
    closedAt: DateTime.parse(row['closed_at'] as String),
    closedBy: row['closed_by'] as String?,
    note: row['note'] as String?,
  );

  final String farmId;

  /// Premier jour du mois clos.
  final DateTime month;

  final DateTime closedAt;
  final String? closedBy;
  final String? note;
}

/// Ce que l'ecran doit savoir avant de proposer une saisie ou une
/// correction : quels mois de cette ferme sont fermes.
///
/// LE VERROU RESTE SERVEUR. Ce calendrier ne l'applique pas, il l'annonce
/// plus tot, un bouton qui mene a un refus est une promesse trahie. Un
/// client qui l'ignorerait se heurterait au declencheur, et c'est la que
/// la regle tient.
@immutable
class ClosureCalendar {
  const ClosureCalendar(this._byMonth);

  factory ClosureCalendar.of(Iterable<PeriodClosure> closures) =>
      ClosureCalendar(<DateTime, PeriodClosure>{
        for (final closure in closures) monthOf(closure.month): closure,
      });

  /// Rien de clos. Sert d'etat de depart tant que la lecture n'a pas
  /// abouti : on ne bloque pas une saisie sur une information manquante,
  /// le serveur tranchera.
  static const ClosureCalendar open = ClosureCalendar(
    <DateTime, PeriodClosure>{},
  );

  final Map<DateTime, PeriodClosure> _byMonth;

  /// Premier jour du mois qui contient [day].
  static DateTime monthOf(DateTime day) => DateTime(day.year, day.month);

  bool isClosed(DateTime day) => _byMonth.containsKey(monthOf(day));

  PeriodClosure? closureFor(DateTime day) => _byMonth[monthOf(day)];

  /// Mois clos, du plus recent au plus ancien.
  List<PeriodClosure> get all =>
      _byMonth.values.toList(growable: false)
        ..sort((a, b) => b.month.compareTo(a.month));

  /// Un mois se cloture UNE FOIS REVOLU. Le serveur pose la meme borne ;
  /// l'ecran l'annonce pour ne pas proposer un bouton qui refuserait.
  ///
  /// Sans elle, un responsable qui cloture le 2 du mois tue son mois en
  /// cours, et il n'y a pas de reouverture.
  static bool isElapsed(DateTime month, {DateTime? now}) {
    final reference = now ?? DateTime.now();
    return monthOf(month).isBefore(monthOf(reference));
  }

  /// Ce mois peut-il etre arrete maintenant ?
  ///
  /// La regle d'ORDRE, aucun mois anterieur porteur de donnees ne doit
  /// rester ouvert, n'est pas verifiee ici : elle demande de connaitre
  /// les ecritures de la ferme, que cet objet ne porte pas. Le serveur la
  /// tient, et son refus nomme le mois a clore en premier.
  bool canClose(DateTime month, {DateTime? now}) =>
      isElapsed(month, now: now) && !isClosed(month);
}

/// « juillet 2026 ».
String formatMonth(DateTime month) =>
    '${_monthNames[month.month - 1]} '
    '${month.year}';

/// « 3 octobre 2026 », « 3 October 2026 ». L'anglais d'Afrique de l'Ouest
/// met le jour avant le mois, comme le français.
String formatLongDate(DateTime date) =>
    '${date.day} ${_monthNames[date.month - 1]} ${date.year}';

/// « septembre », « September ». [month] va de 1 a 12.
String formatMonthName(int month) => _monthNames[month - 1];

List<String> get _monthNames => englishNumbers ? _monthsEnglish : _moisFrancais;

const List<String> _monthsEnglish = <String>[
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

const List<String> _moisFrancais = <String>[
  'janvier',
  'février',
  'mars',
  'avril',
  'mai',
  'juin',
  'juillet',
  'août',
  'septembre',
  'octobre',
  'novembre',
  'décembre',
];
