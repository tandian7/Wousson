/// Categorie d'un animal : poussin ou pondeuse.
///
/// Miroir de l'enum PostgreSQL `livestock_category`. Les `wireName`
/// correspondent exactement.
///
/// DEUX CATEGORIES, PAS TROIS. La phase poulette compte en poussin jusqu'a
/// sa mise en ponte : elle mange sans pondre, comme lui. Voir ADR-021.
enum LivestockCategory {
  chick('chick', 'Poussins', 'poussin', 'poussins'),
  layer('layer', 'Pondeuses', 'pondeuse', 'pondeuses');

  const LivestockCategory(this.wireName, this.label, this.one, this.many);

  final String wireName;

  /// Titre d'une carte ou d'un filtre.
  final String label;

  final String one;
  final String many;

  /// « 1 poussin », « 450 pondeuses ».
  String count(int n) => '$n ${n.abs() <= 1 ? one : many}';

  static LivestockCategory fromWire(String value) => values.firstWhere(
    (category) => category.wireName == value,
    orElse: () =>
        throw ArgumentError.value(value, 'value', 'catégorie inconnue'),
  );

  /// `null` accepte : une depense sans categorie est commune a la ferme.
  static LivestockCategory? tryFromWire(String? value) =>
      value == null ? null : fromWire(value);
}
