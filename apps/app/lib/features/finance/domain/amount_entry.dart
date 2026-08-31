import 'package:flutter/foundation.dart';

/// Le champ que l'utilisateur vient de modifier.
enum AmountField { quantity, unitPrice, total }

/// La regle de trois d'une vente : quantite, prix unitaire, montant total.
///
/// DEUX SUFFISENT, LE TROISIEME SE DEDUIT. Sur un marche, le gestionnaire
/// annonce « douze alveoles pour 240 000 » -- le prix unitaire, il ne l'a
/// jamais calcule. L'exiger l'obligeait a diviser de tete, et une division
/// de tete arrondie fausse le total de la vente comme de la creance.
///
/// HORS DU WIDGET, ET C'EST LA REGLE. `CLAUDE.md` interdit la logique
/// metier dans les widgets. Ce qui suit se teste sans faire tourner
/// d'interface.
///
/// LE TOTAL N'EST PAS CE QU'ON CROIT. `sales.total_amount` est une colonne
/// GENEREE en base : PostgreSQL recalcule toujours `quantite x prix
/// unitaire`, et `unit_price` est un `numeric(14, 2)`. Un total tape a la
/// main ne survit donc pas intact -- il DEDUIT un prix unitaire, qui
/// reproduit un total parfois different de quelques centimes. C'est
/// [storedTotal] qui dit la verite, et c'est lui qu'il faut montrer.
@immutable
class AmountEntry {
  const AmountEntry({
    required this.quantity,
    required this.unitPrice,
    required this.total,
  });

  /// Aucun des trois champs renseigne.
  const AmountEntry.empty() : quantity = null, unitPrice = null, total = null;

  /// `null` distingue « pas encore saisi » de « zero ».
  final double? quantity;
  final double? unitPrice;
  final double? total;

  /// Le total que PostgreSQL stockera, prix unitaire arrondi compris.
  ///
  /// `null` tant que la quantite ou le prix manque : on n'invente pas un
  /// zero, qui laisserait croire a une vente gratuite.
  double? get storedTotal {
    final q = quantity;
    final p = unitPrice;
    if (q == null || p == null) return null;
    return q * round2(p);
  }

  /// Le total saisi differe-t-il de celui qui sera enregistre ?
  ///
  /// LA COMPARAISON SE FAIT EN CENTIMES ENTIERS, et ce n'est pas un detail.
  /// `3 x 33333,33` vaut 99999,990000000005 en virgule flottante ; l'ecart
  /// avec 100 000 mesure alors 0,00999... et passe sous un seuil de 0,01.
  /// L'ecart reel existe pourtant, et c'est lui qu'on veut signaler.
  ///
  /// `numeric(_, 2)` compte en centiemes : on compte comme lui.
  bool get hasDrift => _cents(total) != _cents(storedTotal);

  static int? _cents(double? value) =>
      value == null ? null : (value * 100).round();

  /// Ecart entre le total saisi et le total enregistre. Zero s'il n'y en a
  /// pas, ou si l'un des deux manque.
  double get drift {
    final typed = total;
    final stored = storedTotal;
    if (typed == null || stored == null) return 0;
    return typed - stored;
  }

  /// Recalcule le champ manquant apres modification de [edited].
  ///
  /// LE CHAMP MODIFIE N'EST JAMAIS REECRIT. Reecrire sous les doigts de
  /// l'utilisateur rend la saisie impossible : taper « 1 » puis « 2 » pour
  /// faire douze verrait le premier chiffre remplace avant le second.
  ///
  /// Les trois cas de `docs/finance-billing.md`, dans l'ordre ou ils se
  /// presentent reellement :
  ///
  ///   quantite + prix unitaire  -> total
  ///   quantite + total          -> prix unitaire
  ///   prix unitaire + total     -> quantite
  ///
  /// Quand le total est modifie et que quantite ET prix sont connus, c'est
  /// le PRIX qui plie. La quantite est un fait compte sur le terrain ; le
  /// prix est une negociation. Recalculer la quantite depuis un montant
  /// inventerait des alveoles qui n'ont pas ete comptees.
  AmountEntry derive(AmountField edited) {
    switch (edited) {
      case AmountField.quantity:
      case AmountField.unitPrice:
        final q = quantity;
        final p = unitPrice;
        if (q == null || p == null || q <= 0 || p <= 0) return this;
        return AmountEntry(quantity: q, unitPrice: p, total: round2(q * p));

      case AmountField.total:
        final t = total;
        if (t == null || t <= 0) return this;

        final q = quantity;
        if (q != null && q > 0) {
          return AmountEntry(quantity: q, unitPrice: round2(t / q), total: t);
        }

        final p = unitPrice;
        if (p != null && p > 0) {
          return AmountEntry(quantity: round2(t / p), unitPrice: p, total: t);
        }

        return this;
    }
  }

  /// Arrondi au centieme, celui de `numeric(_, 2)`.
  static double round2(double value) => (value * 100).round() / 100;

  @override
  bool operator ==(Object other) =>
      other is AmountEntry &&
      other.quantity == quantity &&
      other.unitPrice == unitPrice &&
      other.total == total;

  @override
  int get hashCode => Object.hash(quantity, unitPrice, total);

  @override
  String toString() =>
      'AmountEntry(quantity: $quantity, unitPrice: $unitPrice, total: $total)';
}
