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

/// Une unite proposee au choix.
enum MeasurementUnit {
  /// Trente oeufs. L'unite de vente reelle d'une ferme de pondeuses.
  tray('alveole', 'Alvéole', 'Alvéoles'),

  piece('unite', 'Unité', 'Unités'),
  hen('poule', 'Poule', 'Poules'),
  bag('sac', 'Sac', 'Sacs'),
  kilogram('kg', 'Kilogramme (kg)', 'kg'),
  tonne('tonne', 'Tonne', 'Tonnes'),
  litre('litre', 'Litre', 'Litres'),
  dose('dose', 'Dose', 'Doses');

  const MeasurementUnit(this.wireName, this.label, this.plural);

  /// Valeur ecrite en base. Volontairement en minuscules et sans accent :
  /// c'est une cle, pas un libelle.
  final String wireName;

  /// Libelle du selecteur.
  final String label;

  /// Forme employee apres un nombre : « 12 alveoles ».
  final String plural;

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
  static String describe(double quantity, String unit) {
    final rounded = quantity == quantity.roundToDouble()
        ? quantity.toStringAsFixed(0)
        : quantity.toStringAsFixed(2);

    final known = fromWire(unit);
    if (known == null) return '$rounded $unit';

    // Minuscule apres un nombre : « 12 alveoles », jamais « 12 Alveoles ».
    // Les libelles portent la majuscule parce qu'ils ouvrent une ligne de
    // selecteur ; ici ils sont au milieu d'une phrase.
    return quantity > 1
        ? '$rounded ${known.plural.toLowerCase()}'
        : '$rounded ${known.label.toLowerCase()}';
  }

  /// Les valeurs a proposer, en incluant [current] s'il est inconnu.
  ///
  /// Un article cree avant cette liste peut porter « cartons ». Le retirer
  /// du selecteur obligerait a le remplacer par autre chose a la premiere
  /// modification -- donc a changer une donnee que personne ne voulait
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
  static String labelFor(String unit) => fromWire(unit)?.label ?? unit;
}
