import '../../../core/i18n/l10n.dart';
import '../../../shared/utils/french_number.dart';

/// Poussin ou pondeuse. Miroir de l'enum PostgreSQL `livestock_category`.
///
/// La poulette compte en poussin jusqu'a sa mise en ponte (ADR-021).
enum LivestockCategory {
  chick('chick'),
  layer('layer');

  const LivestockCategory(this.wireName);

  final String wireName;

  /// « Poussins », « Pondeuses ».
  String labelIn(AppLocalizations l) => switch (this) {
    LivestockCategory.chick => l.catChicks,
    LivestockCategory.layer => l.catLayers,
  };

  String oneIn(AppLocalizations l) => switch (this) {
    LivestockCategory.chick => l.catChickOne,
    LivestockCategory.layer => l.catLayerOne,
  };

  String manyIn(AppLocalizations l) => switch (this) {
    LivestockCategory.chick => l.catChickMany,
    LivestockCategory.layer => l.catLayerMany,
  };

  /// « 1 poussin », « 3 183 poussins », « 0 chicks ».
  ///
  /// Le singulier ne couvre pas les memes nombres : zero est singulier en
  /// francais, pluriel en anglais.
  String countIn(int n, AppLocalizations l) {
    final singular = l.localeName.startsWith('en')
        ? n.abs() == 1
        : n.abs() <= 1;
    return '${formatInteger(n)} ${singular ? oneIn(l) : manyIn(l)}';
  }

  static LivestockCategory fromWire(String value) => values.firstWhere(
    (category) => category.wireName == value,
    orElse: () =>
        throw ArgumentError.value(value, 'value', 'catégorie inconnue'),
  );

  /// `null` pour une depense commune a la ferme.
  static LivestockCategory? tryFromWire(String? value) =>
      value == null ? null : fromWire(value);
}
