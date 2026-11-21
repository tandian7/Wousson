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

  /// Correction, perte, transfert : la base exige une justification.
  bool get needsJustification =>
      this != InventoryMovementType.purchase &&
      this != InventoryMovementType.consumption;

  static InventoryMovementType fromWire(String value) => values.firstWhere(
    (t) => t.wireName == value,
    orElse: () => throw ArgumentError.value(value, 'value', 'type inconnu'),
  );
}

/// A qui l'aliment consomme a ete donne (ADR-036).
///
/// Une analyse, pas un stock : la ferme n'a qu'un stock physique. Nulle sur
/// une sortie, la destination est celle de l'article.
enum StockDestination {
  layer('layer'),
  chick('chick'),
  shared('shared');

  const StockDestination(this.wireName);

  final String wireName;

  String labelIn(AppLocalizations l) => switch (this) {
    StockDestination.layer => LivestockCategory.layer.manyIn(l),
    StockDestination.chick => LivestockCategory.chick.manyIn(l),
    StockDestination.shared => l.finExpShared,
  };

  static StockDestination? tryFromWire(String? value) =>
      values.where((d) => d.wireName == value).firstOrNull;

  static StockDestination fromCategory(LivestockCategory? category) =>
      switch (category) {
        LivestockCategory.layer => StockDestination.layer,
        LivestockCategory.chick => StockDestination.chick,
        null => StockDestination.shared,
      };
}

/// Ce qu'il est advenu d'un mouvement depuis sa saisie.
enum MovementStatus { normal, corrected, cancelled }

/// L'achat d'ou vient une entree, tel que Depenses le tient.
///
/// DEPENSES FAIT FOI. Le montant et le cout unitaire affiches ici sont ceux
/// de la depense aujourd'hui, pas une copie prise a la reception.
@immutable
class LinkedPurchase {
  const LinkedPurchase({
    required this.expenseId,
    required this.amount,
    required this.currency,
    required this.receivedQuantity,
    required this.packageCount,
    required this.packageUnit,
    this.packageSize,
    this.packageContainer,
    this.supplier,
    this.cancelled = false,
  });

  static LinkedPurchase? tryFromRow(Object? row) {
    if (row is! Map<String, dynamic>) return null;
    final received = _num(row['purchase_quantity']);
    final count = _num(row['package_count']);
    final unit = row['package_unit'] as String?;
    if (received == null || count == null || unit == null) return null;

    return LinkedPurchase(
      expenseId: row['id'] as String,
      amount: _num(row['amount']) ?? 0,
      currency: row['currency'] as String,
      receivedQuantity: received,
      packageCount: count,
      packageUnit: unit,
      packageSize: _num(row['package_size']),
      packageContainer: PackageContainer.tryFromWire(
        row['package_container'] as String?,
      ),
      supplier: row['supplier'] as String?,
      cancelled: row['status'] == 'cancelled',
    );
  }

  final String expenseId;
  final double amount;
  final String currency;
  final double receivedQuantity;
  final double packageCount;
  final double? packageSize;
  final String packageUnit;
  final PackageContainer? packageContainer;
  final String? supplier;
  final bool cancelled;

  double get unitCost => feedUnitCost(amount, receivedQuantity);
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
    this.correctsMovementId,
    this.expenseId,
    this.isOpening = false,
    this.destination,
    this.notes,
    this.voucherNumber,
    this.purchase,
    this.status = MovementStatus.normal,
    this.automatic = false,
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
        correctsMovementId: row['corrects_movement_id'] as String?,
        expenseId: row['expense_id'] as String?,
        isOpening: row['is_opening'] as bool? ?? false,
        destination: StockDestination.tryFromWire(
          row['destination'] as String?,
        ),
        notes: row['notes'] as String?,
        voucherNumber: row['voucher_number'] as String?,
        purchase: LinkedPurchase.tryFromRow(row['expense']),
        automatic: row['source'] == 'auto_feed_ratio',
      );

  /// Sortie deduite par le serveur a l'enregistrement de la collecte
  /// (ADR-047) : la ration du jour, pas une saisie.
  final bool automatic;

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

  /// Cout unitaire a l'entree. Affiche, il n'entre dans aucun calcul : le
  /// cout par alveole lit les depenses confirmees (ADR-036). Nul : inconnu.
  ///
  /// `docs/finance-billing.md` : jamais un montant nu, toujours avec sa
  /// devise. Les deux vont ensemble ou aucun des deux n'est pose.
  final double? unitCost;
  final String? currency;

  final String? reversesMovementId;
  final String? correctsMovementId;

  /// Depense d'aliment a l'origine du mouvement. Pose : origine « Depense ».
  final String? expenseId;

  /// Stock initial : un seul par article, avant tout autre mouvement.
  final bool isOpening;

  /// A qui l'aliment a ete donne. Nulle : la categorie de l'article.
  final StockDestination? destination;

  final String? notes;

  /// Bon d'entree (BE) ou de sortie (BS), pose par le serveur a l'ecriture.
  /// Nul sur les mouvements anterieurs a la numerotation.
  final String? voucherNumber;

  /// L'achat d'ou vient l'entree, lu avec elle. Nul hors d'une depense.
  final LinkedPurchase? purchase;

  /// Lu a part : il depend des mouvements qui designent celui-ci.
  final MovementStatus status;

  /// Ce mouvement annule-t-il un autre ?
  bool get isReversal => reversesMovementId != null;

  bool get isCorrection => correctsMovementId != null;

  bool get fromExpense => expenseId != null;

  /// Une saisie d'origine, ni correction ni annulation : la seule qui se
  /// corrige ou s'annule, et seulement hors d'une depense.
  bool get isAdjustable =>
      !fromExpense &&
      !isReversal &&
      !isCorrection &&
      status != MovementStatus.cancelled;

  String reasonIn(AppLocalizations l) =>
      isOpening ? l.invMvOpening : type.labelIn(l);

  InventoryMovement withStatus(MovementStatus value) => InventoryMovement(
    id: id,
    organizationId: organizationId,
    farmId: farmId,
    itemId: itemId,
    type: type,
    quantity: quantity,
    occurredOn: occurredOn,
    operationId: operationId,
    createdAt: createdAt,
    createdBy: createdBy,
    unitCost: unitCost,
    currency: currency,
    reversesMovementId: reversesMovementId,
    correctsMovementId: correctsMovementId,
    expenseId: expenseId,
    isOpening: isOpening,
    destination: destination,
    notes: notes,
    voucherNumber: voucherNumber,
    purchase: purchase,
    status: value,
    automatic: automatic,
  );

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
    if (isOpening) 'is_opening': true,
    if (destination != null) 'destination': destination!.wireName,
    if (notes != null) 'notes': notes,
  };
}

/// Contenant d'un achat : 10 sacs de 50 kg, 3 bidons de 20 L.
enum PackageContainer {
  bag('bag'),
  can('can');

  const PackageContainer(this.wireName);

  final String wireName;

  static PackageContainer? tryFromWire(String? value) =>
      values.where((c) => c.wireName == value).firstOrNull;
}

/// Comment un achat a ete livre : 10 sacs de 50 kg, ou 1,5 tonne en vrac.
@immutable
class FeedPackaging {
  const FeedPackaging({
    required this.count,
    required this.unit,
    this.size,
    this.container,
  }) : assert(
         (size == null) == (container == null),
         'un contenant a une contenance, et inversement',
       );

  /// Nombre de contenants, ou quantite en vrac.
  final double count;

  /// Unite de [size] pour un contenant, de [count] en vrac.
  final String unit;
  final double? size;
  final PackageContainer? container;

  double? receivedIn(String itemUnit) => receivedQuantity(
    itemUnit: itemUnit,
    count: count,
    unit: unit,
    size: size,
  );

  Map<String, Object?> toParams() => <String, Object?>{
    'p_package_count': count,
    'p_package_unit': unit,
    'p_package_size': size,
    'p_package_container': container?.wireName,
  };
}

/// Meme vocabulaire que `app.canonical_unit` : le serveur convertit, ceci
/// ne sert qu'a l'apercu.
String canonicalUnit(String unit) {
  final u = unit.trim().toLowerCase();
  return switch (u) {
    'kilo' || 'kilos' || 'kgs' || 'kilogramme' || 'kilogrammes' => 'kg',
    't' || 'tonnes' => 'tonne',
    'l' || 'litres' => 'litre',
    'sacs' => 'sac',
    'unites' || 'unité' || 'unités' => 'unite',
    _ => u,
  };
}

/// Facteur de [from] vers [to]. Nul si la conversion n'a pas de sens : un
/// kilo ne devient jamais un litre.
double? unitFactor(String from, String to) {
  final a = canonicalUnit(from);
  final b = canonicalUnit(to);
  if (a == b) return 1;
  if (a == 'tonne' && b == 'kg') return 1000;
  if (a == 'kg' && b == 'tonne') return 0.001;
  return null;
}

/// Ce qu'un achat fait entrer, dans l'unite de l'article. Nul si la
/// conversion est impossible ou la saisie incomplete.
double? receivedQuantity({
  required String itemUnit,
  required double count,
  required String unit,
  double? size,
}) {
  final factor = unitFactor(unit, itemUnit);
  if (factor == null || count <= 0 || (size != null && size <= 0)) return null;
  final quantity = (count * (size ?? 1) * factor * 1000).round() / 1000;
  return quantity > 0 ? quantity : null;
}

/// Montant divise par la quantite recue, a quatre decimales comme en base.
double feedUnitCost(double amount, double quantity) =>
    (amount / quantity * 10000).round() / 10000;

/// PostgreSQL rend les `numeric` sous forme de chaine pour ne pas perdre de
/// precision. Les lire comme des nombres directement donnerait `null` en
/// silence, donc un stock vide sans erreur.
double? _num(Object? value) => switch (value) {
  null => null,
  final num n => n.toDouble(),
  final String s => double.tryParse(s),
  _ => null,
};
