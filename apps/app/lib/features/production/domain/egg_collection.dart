import 'package:flutter/foundation.dart';

import '../../livestock/domain/livestock_event.dart' show asDate;

export '../../livestock/domain/livestock_event.dart' show productionDay;

/// Une collecte d'oeufs.
///
/// UNE PAR FERME ET PAR JOUR (ADR-009). C'est une regle metier, pas un
/// dedoublonnage : si deux personnes enregistrent la collecte du meme jour,
/// ce ne sont pas deux exemplaires d'une meme saisie mais deux comptages
/// concurrents -- donc un desaccord, qui doit remonter a l'utilisateur au
/// lieu d'etre tranche en silence.
///
/// Aucune contrainte d'HEURE. L'agent ramasse quand il ramasse ; ce qui
/// compte est la journee de production, et qu'il n'y en ait qu'une.
@immutable
class EggCollection {
  const EggCollection({
    required this.id,
    required this.organizationId,
    required this.farmId,
    required this.collectionDate,
    required this.operationId,
    this.trays = 0,
    this.units = 0,
    this.broken = 0,
    this.dirty = 0,
    this.notes,
  }) : assert(
         trays >= 0 && units >= 0,
         'une collecte ne compte pas en negatif',
       );

  factory EggCollection.fromRow(Map<String, dynamic> row) => EggCollection(
    id: row['id'] as String,
    organizationId: row['organization_id'] as String,
    farmId: row['farm_id'] as String,
    collectionDate: DateTime.parse(row['collection_date'] as String),
    operationId: row['operation_id'] as String,
    trays: (row['trays'] as num?)?.toInt() ?? 0,
    units: (row['units'] as num?)?.toInt() ?? 0,
    broken: (row['broken'] as num?)?.toInt() ?? 0,
    dirty: (row['dirty'] as num?)?.toInt() ?? 0,
    notes: row['notes'] as String?,
  );

  final String id;
  final String organizationId;
  final String farmId;

  /// Journee de production, distincte de l'heure de saisie.
  ///
  /// C'est elle qui porte la regle « une par jour ». Une collecte faite a
  /// 22 h reste celle de son jour.
  final DateTime collectionDate;

  /// Cle d'idempotence, generee avant l'appel.
  ///
  /// Le reseau peut couper apres que le serveur a ecrit mais avant que la
  /// reponse arrive. Sans cette cle, un utilisateur qui reessaie creerait
  /// un doublon.
  final String operationId;

  /// Alveoles de trente oeufs.
  ///
  /// L'unite de terrain vient EN PREMIER, avant l'oeuf a l'unite :
  /// `CLAUDE.md` en fait une regle de saisie, parce que c'est ainsi que
  /// l'agent compte reellement dans le poulailler.
  final int trays;

  /// Oeufs restants, hors alveole complete.
  final int units;

  /// Oeufs casses et oeufs sales, comptes a part.
  ///
  /// Ils sont produits mais invendables au prix normal : les fondre dans le
  /// total fausserait la marge, les oublier fausserait le taux de ponte.
  final int broken;
  final int dirty;

  final String? notes;

  /// Total produit.
  ///
  /// Miroir exact de la colonne generee cote serveur : `trays * 30 + units`.
  /// Recalcule ici pour l'affichage immediat, avant meme l'envoi.
  int get totalEggs => trays * 30 + units;

  /// Oeufs vendables au prix normal.
  int get sellableEggs => totalEggs - broken - dirty;

  /// La saisie a-t-elle un sens ?
  ///
  /// Une collecte vide est une saisie erronee, pas une journee sans ponte :
  /// la contrainte `egg_collections_not_empty` la refuse cote serveur.
  bool get isEmpty => trays == 0 && units == 0;

  Map<String, Object?> toPayload() => <String, Object?>{
    'organization_id': organizationId,
    'farm_id': farmId,
    'collection_date': asDate(collectionDate),
    'trays': trays,
    'units': units,
    'broken': broken,
    'dirty': dirty,
    'operation_id': operationId,
    if (notes != null) 'notes': notes,
  };
}
