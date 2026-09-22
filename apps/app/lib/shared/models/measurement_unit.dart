/// Les unites de mesure du produit.
///
/// UNE QUANTITE N'EST PAS UNE UNITE. La confusion coutait cher : le champ
/// « Quantite (kg) » melangeait le nombre et ce qu'il compte, si bien que
/// personne ne pouvait vendre en sacs un article tenu en kilos sans
/// reecrire le libelle. Desormais le nombre se saisit, l'unite se choisit.
///
/// LISTE OUVERTE, PAS FERMEE. La colonne reste `text` en base
/// (`inventory_items.unit`, `sales.unit`) : les pratiques varient d'une
/// ferme a l'autre, et un enum PostgreSQL aurait fige un vocabulaire que
/// personne n'a valide sur le terrain. Cette liste est donc ce que
/// l'interface PROPOSE, pas ce que la base ACCEPTE.
///
/// Consequence pratique : une valeur venue de la base et absente d'ici doit
/// rester lisible et selectionnable. C'est le role de [optionsWith].
library;

import '../../core/i18n/l10n.dart';
import '../utils/french_number.dart';

/// Une unite proposee au choix.
enum MeasurementUnit {
  /// Trente oeufs. L'unite de vente reelle d'une ferme de pondeuses.
  tray('alveole'),

  piece('unite'),
  hen('poule'),
  bag('sac'),
  kilogram('kg'),
  tonne('tonne'),
  litre('litre'),
  dose('dose');

  const MeasurementUnit(this.wireName);

  /// Valeur ecrite en base. Volontairement en minuscules et sans accent :
  /// c'est une cle, pas un libelle.
  final String wireName;

  /// Libelle du selecteur, dans la langue de l'interface.
  String labelIn(AppLocalizations l) => switch (this) {
    MeasurementUnit.tray => l.unitTray,
    MeasurementUnit.piece => l.unitPiece,
    MeasurementUnit.hen => l.unitHen,
    MeasurementUnit.bag => l.unitBag,
    MeasurementUnit.kilogram => l.unitKilogram,
    MeasurementUnit.tonne => l.unitTonne,
    MeasurementUnit.litre => l.unitLitre,
    MeasurementUnit.dose => l.unitDose,
  };

  /// Forme employee apres un nombre : « 12 alveoles », « 12 trays ».
  String pluralIn(AppLocalizations l) => switch (this) {
    MeasurementUnit.tray => l.unitTrayPlural,
    MeasurementUnit.piece => l.unitPiecePlural,
    MeasurementUnit.hen => l.unitHenPlural,
    MeasurementUnit.bag => l.unitBagPlural,
    MeasurementUnit.kilogram => l.unitKilogramPlural,
    MeasurementUnit.tonne => l.unitTonnePlural,
    MeasurementUnit.litre => l.unitLitrePlural,
    MeasurementUnit.dose => l.unitDosePlural,
  };

  static MeasurementUnit? fromWire(String value) {
    final needle = value.trim().toLowerCase();
    for (final unit in values) {
      if (unit.wireName == needle) return unit;
    }
    return null;
  }

  /// « 12 alveoles », « 1 alveole », « 340 kg ».
  ///
  /// LE NOMBRE ET L'UNITE, ET RIEN D'AUTRE. Pas de conversion implicite :
  /// douze alveoles ne s'affichent jamais « 360 oeufs ». La ferme vend des
  /// alveoles, elle les compte en alveoles, et ajouter l'equivalent en
  /// oeufs oblige le lecteur a choisir lequel des deux nombres est le vrai.
  static String describe(double quantity, String unit, AppLocalizations l) {
    final rounded = formatQuantity(quantity);

    final known = fromWire(unit);
    if (known == null) return '$rounded $unit';

    // Minuscule apres un nombre : « 12 alveoles », jamais « 12 Alveoles ».
    // Les libelles portent la majuscule parce qu'ils ouvrent une ligne de
    // selecteur ; ici ils sont au milieu d'une phrase.
    //
    // LE PLURIEL DEPEND DE LA LANGUE : « 0 alveole » mais « 0 trays »,
    // « 1,5 alveoles » comme « 1.5 trays ».
    final plural = l.localeName.startsWith('en') ? quantity != 1 : quantity > 1;
    return plural
        ? '$rounded ${known.pluralIn(l).toLowerCase()}'
        : '$rounded ${known.labelIn(l).toLowerCase()}';
  }

  /// Les valeurs a proposer, en incluant [current] s'il est inconnu.
  ///
  /// Un article cree avant cette liste peut porter « cartons ». Le retirer
  /// du selecteur obligerait a le remplacer par autre chose a la premiere
  /// modification, donc a changer une donnee que personne ne voulait
  /// changer.
  static List<String> optionsWith(String? current) {
    final options = <String>[for (final unit in values) unit.wireName];
    final extra = current?.trim();

    if (extra != null && extra.isNotEmpty && !options.contains(extra)) {
      options.insert(0, extra);
    }
    return options;
  }

  /// Libelle a afficher pour une valeur brute, connue ou non.
  static String labelFor(String unit, AppLocalizations l) =>
      fromWire(unit)?.labelIn(l) ?? unit;
}
