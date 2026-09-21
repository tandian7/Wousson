import '../../../shared/utils/french_number.dart';

/// Poussin ou pondeuse. Miroir de l'enum PostgreSQL `livestock_category`.
///
/// La poulette compte en poussin jusqu'a sa mise en ponte (ADR-021).
enum LivestockCategory {
  chick('chick', 'Poussins', 'poussin', 'poussins'),
  layer('layer', 'Pondeuses', 'pondeuse', 'pondeuses');

  const LivestockCategory(this.wireName, this.label, this.one, this.many);

  final String wireName;
  final String label;
  final String one;
  final String many;

  /// « 1 poussin », « 3 183 poussins ».
  String count(int n) => '${formatInteger(n)} ${n.abs() <= 1 ? one : many}';

  static LivestockCategory fromWire(String value) => values.firstWhere(
    (category) => category.wireName == value,
    orElse: () =>
        throw ArgumentError.value(value, 'value', 'catégorie inconnue'),
  );

  /// `null` pour une depense commune a la ferme.
  static LivestockCategory? tryFromWire(String? value) =>
      value == null ? null : fromWire(value);
}
