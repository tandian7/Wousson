import 'package:flutter/foundation.dart';

import '../../../core/i18n/l10n.dart';
import '../../livestock/domain/livestock_category.dart';
import '../../livestock/domain/livestock_event.dart' show asDate;

/// Nature d'un article de stock.
///
/// Miroir de l'enum PostgreSQL `inventory_category`.
enum InventoryCategory {
  feed('feed'),
  health('health'),
  energy('energy'),
  equipment('equipment'),
  packaging('packaging'),
  other('other');

  const InventoryCategory(this.wireName);

  final String wireName;

  String labelIn(AppLocalizations l) => switch (this) {
    InventoryCategory.feed => l.invCatFeed,
    InventoryCategory.health => l.invCatHealth,
    InventoryCategory.energy => l.invCatEnergy,
    InventoryCategory.equipment => l.invCatEquipment,
    InventoryCategory.packaging => l.invCatPackaging,
    InventoryCategory.other => l.invCatOther,
  };

  static InventoryCategory fromWire(String value) => values.firstWhere(
    (c) => c.wireName == value,
    orElse: () =>
        throw ArgumentError.value(value, 'value', 'catégorie inconnue'),
  );
}

/// Sens d'un mouvement de stock.
///
/// LE SENS VIT DANS LE TYPE, jamais dans le signe de la quantite, qui est
/// toujours positive. « Moins trois sacs » n'aurait aucun sens, et une
/// saisie negative passerait inapercue.
///
/// Le calcul du niveau, lui, vit dans la vue `inventory_levels` : c'est elle
/// qui fait autorite. [isEntry] ne sert qu'a l'affichage d'une liste.
enum InventoryMovementType {
  purchase('purchase', true),
  adjustmentIn('adjustment_in', true),
  transferIn('transfer_in', true),
  consumption('consumption', false),
  loss('loss', false),
  adjustmentOut('adjustment_out', false),
  transferOut('transfer_out', false);

  const InventoryMovementType(this.wireName, this.isEntry);

  final String wireName;

  String labelIn(AppLocalizations l) => switch (this) {
    InventoryMovementType.purchase => l.invMvPurchase,
    InventoryMovementType.adjustmentIn => l.invMvAdjustmentIn,
    InventoryMovementType.transferIn => l.invMvTransferIn,
    InventoryMovementType.consumption => l.invMvConsumption,
    InventoryMovementType.loss => l.invMvLoss,
    InventoryMovementType.adjustmentOut => l.invMvAdjustmentOut,
    InventoryMovementType.transferOut => l.invMvTransferOut,
  };

  /// Le mouvement fait-il entrer de la marchandise ? Affichage seulement.
  final bool isEntry;

  static InventoryMovementType fromWire(String value) => values.firstWhere(
    (t) => t.wireName == value,
    orElse: () => throw ArgumentError.value(value, 'value', 'type inconnu'),
  );
}

/// Un article tenu en stock.
@immutable
class InventoryItem {
  const InventoryItem({
    required this.id,
    required this.organizationId,
    required this.farmId,
    required this.name,
    required this.category,
    required this.unit,
    this.reorderThreshold,
    this.dailyRationPerHen,
    this.livestockCategory,
    this.isActive = true,
  });

  factory InventoryItem.fromRow(Map<String, dynamic> row) => InventoryItem(
    id: row['id'] as String,
    organizationId: row['organization_id'] as String,
    farmId: row['farm_id'] as String,
    name: row['name'] as String,
    category: InventoryCategory.fromWire(row['category'] as String),
    unit: row['unit'] as String,
    reorderThreshold: _num(row['reorder_threshold']),
    dailyRationPerHen: _num(row['daily_ration_per_hen']),
    livestockCategory: LivestockCategory.tryFromWire(
      row['livestock_category'] as String?,
    ),
    isActive: row['is_active'] as bool? ?? true,
  );

  final String id;
  final String organizationId;
  final String farmId;
  final String name;
  final InventoryCategory category;

  /// Unite de tenue : kg, sac, litre. Libre, parce que les pratiques
  /// varient d'une exploitation a l'autre.
  final String unit;

  /// Seuil d'alerte. Null desactive l'alerte pour cet article.
  final double? reorderThreshold;

  /// Ration journaliere par poule, en unite de stock. Ne concerne que
  /// l'aliment, et sert a estimer l'autonomie restante.
  final double? dailyRationPerHen;

  /// Ce que nourrit l'aliment ; obligatoire sur l'aliment, interdit ailleurs.
  final LivestockCategory? livestockCategory;

  final bool isActive;

  Map<String, Object?> toPayload() => <String, Object?>{
    'organization_id': organizationId,
    'farm_id': farmId,
    'name': name,
    'category': category.wireName,
    'unit': unit,
    'is_active': isActive,
    if (reorderThreshold != null) 'reorder_threshold': reorderThreshold,
    if (dailyRationPerHen != null) 'daily_ration_per_hen': dailyRationPerHen,
    if (livestockCategory != null)
      'livestock_category': livestockCategory!.wireName,
  };
}

/// Niveau de stock d'un article, lu depuis la vue `inventory_levels`.
///
/// JAMAIS STOCKE. Comme l'effectif, c'est une somme de mouvements : un
/// compteur derive des qu'un mouvement est contre-passe.
@immutable
class InventoryLevel {
  const InventoryLevel({
    required this.itemId,
    required this.quantity,
    this.lastMovementOn,
  });

  factory InventoryLevel.fromRow(Map<String, dynamic> row) => InventoryLevel(
    itemId: row['item_id'] as String,
    quantity: _num(row['current_quantity']) ?? 0,
    lastMovementOn: row['last_movement_on'] == null
        ? null
        : DateTime.parse(row['last_movement_on'] as String),
  );

  final String itemId;
  final double quantity;
  final DateTime? lastMovementOn;
}

/// Un article et son niveau, tels que l'ecran les affiche.
@immutable
class StockLine {
  const StockLine({required this.item, required this.level});

  final InventoryItem item;

  /// Null tant que le niveau n'est pas lu. On ne le remplace PAS par zero :
  /// un stock inconnu et un stock epuise appellent des reactions opposees.
  final InventoryLevel? level;

  double? get quantity => level?.quantity;

  /// Sous le seuil d'alerte ? Null si l'un des deux est inconnu.
  bool? get isBelowThreshold {
    final threshold = item.reorderThreshold;
    final current = quantity;
    if (threshold == null || current == null) return null;
    return current <= threshold;
  }

  /// Jours d'autonomie restants au rythme de la ration.
  ///
  /// `CLAUDE.md` : « consommation d'aliment deductible automatiquement d'un
  /// ratio ». C'est le chiffre qui dit a l'exploitant quand commander,
  /// « 340 kg » ne lui apprend rien, « onze jours » si.
  int? autonomyInDays(int hensPresent) {
    final ration = item.dailyRationPerHen;
    final current = quantity;
    if (ration == null || current == null || hensPresent <= 0) return null;

    final perDay = ration * hensPresent;
    if (perDay <= 0) return null;
    return (current / perDay).floor();
  }
}

/// Un mouvement de stock.
///
/// Immuable : `inventory_movements` n'a aucune policy de mise a jour ni de
/// suppression. Une erreur se contre-passe par un mouvement inverse portant
/// `reverses_movement_id`, qui laisse les deux traces (ADR-003).
@immutable
class InventoryMovement {
  const InventoryMovement({
    required this.id,
    required this.organizationId,
    required this.farmId,
    required this.itemId,
    required this.type,
    required this.quantity,
    required this.occurredOn,
    required this.operationId,
    this.createdAt,
    this.createdBy,
    this.unitCost,
    this.currency,
    this.reversesMovementId,
    this.notes,
    this.voucherNumber,
  }) : assert(quantity > 0, 'un mouvement porte une quantité positive');

  factory InventoryMovement.fromRow(Map<String, dynamic> row) =>
      InventoryMovement(
        id: row['id'] as String,
        organizationId: row['organization_id'] as String,
        farmId: row['farm_id'] as String,
        itemId: row['item_id'] as String,
        type: InventoryMovementType.fromWire(row['movement_type'] as String),
        quantity: _num(row['quantity']) ?? 0,
        occurredOn: DateTime.parse(row['occurred_on'] as String),
        operationId: row['operation_id'] as String,
        createdAt: row['created_at'] == null
            ? null
            : DateTime.parse(row['created_at'] as String).toLocal(),
        createdBy: row['created_by'] as String?,
        unitCost: _num(row['unit_cost']),
        currency: row['currency'] as String?,
        reversesMovementId: row['reverses_movement_id'] as String?,
        notes: row['notes'] as String?,
        voucherNumber: row['voucher_number'] as String?,
      );

  final String id;
  final String organizationId;
  final String farmId;
  final String itemId;
  final InventoryMovementType type;
  final double quantity;
  final DateTime occurredOn;
  final String operationId;

  /// Instant de la saisie, distinct de [occurredOn] qui est la date du
  /// fait. Un achat d'hier saisi ce matin porte les deux.
  final DateTime? createdAt;

  /// Auteur de la saisie. Nul sur les mouvements anterieurs a la migration
  /// qui a pose le defaut `auth.uid()` : l'inventer serait fabriquer une
  /// trace d'audit.
  final String? createdBy;

  /// Cout unitaire a l'entree. Alimente le cout de production reel.
  ///
  /// `docs/finance-billing.md` : jamais un montant nu, toujours avec sa
  /// devise. Les deux vont ensemble ou aucun des deux n'est pose.
  final double? unitCost;
  final String? currency;

  final String? reversesMovementId;
  final String? notes;

  /// Bon d'entree (BE) ou de sortie (BS), pose par le serveur a l'ecriture.
  /// Nul sur les mouvements anterieurs a la numerotation.
  final String? voucherNumber;

  /// Ce mouvement annule-t-il un autre ?
  bool get isReversal => reversesMovementId != null;

  Map<String, Object?> toPayload() => <String, Object?>{
    'organization_id': organizationId,
    'farm_id': farmId,
    'item_id': itemId,
    'movement_type': type.wireName,
    'quantity': quantity,
    'occurred_on': asDate(occurredOn),
    'operation_id': operationId,
    if (unitCost != null) 'unit_cost': unitCost,
    if (currency != null) 'currency': currency,
    if (reversesMovementId != null) 'reverses_movement_id': reversesMovementId,
    if (notes != null) 'notes': notes,
  };
}

/// PostgreSQL rend les `numeric` sous forme de chaine pour ne pas perdre de
/// precision. Les lire comme des nombres directement donnerait `null` en
/// silence, donc un stock vide sans erreur.
double? _num(Object? value) => switch (value) {
  null => null,
  final num n => n.toDouble(),
  final String s => double.tryParse(s),
  _ => null,
};
