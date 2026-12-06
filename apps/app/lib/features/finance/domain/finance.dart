import 'package:flutter/foundation.dart';

import '../../../core/i18n/l10n.dart';
import '../../livestock/domain/livestock_category.dart';
import '../../livestock/domain/livestock_event.dart' show asDate;
import 'period_closure.dart' show ClosureCalendar;

/// Etat d'une ecriture financiere.
///
/// Miroir de l'enum PostgreSQL `financial_status`.
///
/// SEUL `confirmed` COMPTE dans les totaux, les marges et le cout par
/// alveole. Un brouillon qui entrerait dans une marge donnerait un resultat
/// qui change quand quelqu'un ouvre un formulaire.
///
/// LE STATUT NE FIGE PLUS (ADR-016). C'est la cloture du mois qui fige, et
/// elle vit dans [ClosureCalendar] : ces deux conditions se combinent a
/// l'ecran, elles ne se remplacent pas.
enum FinancialStatus {
  draft('draft'),
  confirmed('confirmed'),
  cancelled('cancelled'),
  reversed('reversed');

  const FinancialStatus(this.wireName);

  final String wireName;

  String labelIn(AppLocalizations l) => switch (this) {
    FinancialStatus.draft => l.finStatusDraft,
    FinancialStatus.confirmed => l.finStatusConfirmed,
    FinancialStatus.cancelled => l.finStatusCancelled,
    FinancialStatus.reversed => l.finStatusReversed,
  };

  /// Une contre-passee reste immuable, et c'est la seule.
  ///
  /// Sa contrepartie la designe par `reverses_expense_id` /
  /// `reverses_sale_id` : en changer le montant laisserait les deux moities
  /// d'une correction se contredire. Les policies `*_update` portent
  /// exactement cette condition.
  bool get isEditable => this != FinancialStatus.reversed;

  /// Entre dans les totaux, les marges et le cout par alveole.
  bool get countsInTotals => this == FinancialStatus.confirmed;

  static FinancialStatus fromWire(String value) => values.firstWhere(
    (s) => s.wireName == value,
    orElse: () => throw ArgumentError.value(value, 'value', 'statut inconnu'),
  );
}

/// Nature d'une depense.
enum ExpenseCategory {
  feed('feed'),
  health('health'),
  energy('energy'),
  staff('staff'),
  transport('transport'),
  maintenance('maintenance'),
  other('other');

  const ExpenseCategory(this.wireName);

  final String wireName;

  String labelIn(AppLocalizations l) => switch (this) {
    ExpenseCategory.feed => l.finExpFeed,
    ExpenseCategory.health => l.finExpHealth,
    ExpenseCategory.energy => l.finExpEnergy,
    ExpenseCategory.staff => l.finExpStaff,
    ExpenseCategory.transport => l.finExpTransport,
    ExpenseCategory.maintenance => l.finExpMaintenance,
    ExpenseCategory.other => l.finExpOther,
  };

  static ExpenseCategory fromWire(String value) => values.firstWhere(
    (c) => c.wireName == value,
    orElse: () =>
        throw ArgumentError.value(value, 'value', 'catégorie inconnue'),
  );
}

/// Ce qu'on vend.
enum SaleType {
  eggs('eggs', 'alveole'),
  cullHens('cull_hens', 'poule'),
  manure('manure', 'sac'),
  other('other', 'unite');

  const SaleType(this.wireName, this.defaultUnit);

  final String wireName;

  String labelIn(AppLocalizations l) => switch (this) {
    SaleType.eggs => l.finSaleEggs,
    SaleType.cullHens => l.finSaleCullHens,
    SaleType.manure => l.finSaleManure,
    SaleType.other => l.finSaleOther,
  };

  /// Unite proposee par defaut. L'oeuf se vend a l'alveole de 30, la poule
  /// de reforme a la piece : proposer la bonne evite une saisie a corriger.
  final String defaultUnit;

  static SaleType fromWire(String value) => values.firstWhere(
    (t) => t.wireName == value,
    orElse: () => throw ArgumentError.value(value, 'value', 'type inconnu'),
  );
}

/// Moyen de reglement.
///
/// LES OPERATEURS SONT NOMMES, et « mobile money » ne suffisait pas. Un
/// exploitant qui rapproche ses comptes en fin de mois veut savoir si
/// l'argent est chez Orange ou chez MTN : les deux comptes ne se lisent
/// pas au meme endroit, et un ecart ne se retrouve pas sans le savoir.
///
/// `mobileMoney` RESTE, pour un operateur qu'on n'a pas encore distingue.
/// Sans lui, encaisser chez un nouveau venu demanderait une migration.
enum PaymentMethod {
  cash('cash'),
  orangeMoney('orange_money'),
  mtnMoney('mtn_money'),
  wave('wave'),
  mobileMoney('mobile_money'),
  bankTransfer('bank_transfer'),
  other('other');

  const PaymentMethod(this.wireName);

  final String wireName;

  String labelIn(AppLocalizations l) => switch (this) {
    PaymentMethod.cash => l.finPayCash,
    PaymentMethod.orangeMoney => l.finPayOrangeMoney,
    PaymentMethod.mtnMoney => l.finPayMtnMoney,
    PaymentMethod.wave => l.finPayWave,
    PaymentMethod.mobileMoney => l.finPayMobileMoney,
    PaymentMethod.bankTransfer => l.finPayBankTransfer,
    PaymentMethod.other => l.finPayOther,
  };

  static PaymentMethod fromWire(String value) => values.firstWhere(
    (m) => m.wireName == value,
    orElse: () => throw ArgumentError.value(value, 'value', 'moyen inconnu'),
  );
}

/// Une depense.
@immutable
class Expense {
  const Expense({
    required this.id,
    required this.organizationId,
    required this.farmId,
    required this.category,
    required this.amount,
    required this.currency,
    required this.incurredOn,
    required this.operationId,
    this.status = FinancialStatus.draft,
    this.supplier,
    this.contactId,
    this.description,
    this.livestockCategory,
    this.attachmentCount = 0,
    this.inventoryMovementId,
    this.purchaseItemId,
    this.purchaseQuantity,
    this.packageCount,
    this.packageSize,
    this.packageUnit,
    this.packageContainer,
    this.cancellationReason,
  }) : assert(amount > 0, 'une dépense porte un montant strictement positif');

  factory Expense.fromRow(Map<String, dynamic> row) => Expense(
    id: row['id'] as String,
    organizationId: row['organization_id'] as String,
    farmId: row['farm_id'] as String,
    category: ExpenseCategory.fromWire(row['category'] as String),
    amount: _num(row['amount']) ?? 0,
    currency: row['currency'] as String,
    incurredOn: DateTime.parse(row['incurred_on'] as String),
    operationId: row['operation_id'] as String,
    status: FinancialStatus.fromWire(row['status'] as String),
    supplier: row['supplier'] as String?,
    contactId: row['contact_id'] as String?,
    description: row['description'] as String?,
    livestockCategory: LivestockCategory.tryFromWire(
      row['livestock_category'] as String?,
    ),
    attachmentCount: _attachmentCount(row['attachments']),
    inventoryMovementId: row['inventory_movement_id'] as String?,
    purchaseItemId: row['purchase_item_id'] as String?,
    purchaseQuantity: _num(row['purchase_quantity']),
    packageCount: _num(row['package_count']),
    packageSize: _num(row['package_size']),
    packageUnit: row['package_unit'] as String?,
    packageContainer: row['package_container'] as String?,
    cancellationReason: row['cancellation_reason'] as String?,
  );

  final String id;
  final String organizationId;
  final String farmId;

  /// Nature de la depense : aliment, sante, energie.
  final ExpenseCategory category;

  /// Poussins, pondeuses, ou `null` pour une depense commune, jamais
  /// repartie.
  final LivestockCategory? livestockCategory;

  /// Jamais un montant nu : la devise l'accompagne toujours.
  final double amount;
  final String currency;

  final FinancialStatus status;

  /// Journee de la depense, distincte de l'horodatage de saisie. C'est elle
  /// qui decide de la periode a laquelle la depense appartient.
  final DateTime incurredOn;

  final String operationId;
  final String? supplier;

  /// Fiche du fournisseur (ADR-049). [supplier] garde le nom écrit.
  final String? contactId;
  final String? description;

  /// Nombre de justificatifs joints, lu par jointure imbriquee.
  final int attachmentCount;

  /// Entree de stock produite par cet achat d'aliment (ADR-036). Posee,
  /// la depense se corrige et s'annule par ses fonctions, jamais
  /// directement, et ne se retablit pas.
  final String? inventoryMovementId;

  final String? purchaseItemId;

  /// Quantite recue, dans l'unite de l'article.
  final double? purchaseQuantity;
  final double? packageCount;
  final double? packageSize;
  final String? packageUnit;
  final String? packageContainer;

  final String? cancellationReason;

  bool get isStockPurchase => inventoryMovementId != null;

  bool get isEditable => status.isEditable;

  Map<String, Object?> toPayload() => <String, Object?>{
    'organization_id': organizationId,
    'farm_id': farmId,
    'category': category.wireName,
    'amount': amount,
    'currency': currency,
    'status': status.wireName,
    'incurred_on': asDate(incurredOn),
    'operation_id': operationId,
    if (supplier != null) 'supplier': supplier,
    if (contactId != null) 'contact_id': contactId,
    if (description != null) 'description': description,
    if (livestockCategory != null)
      'livestock_category': livestockCategory!.wireName,
  };
}

/// Filtre de la liste des depenses.
enum ExpenseScope {
  all('all'),
  chicks('chick'),
  layers('layer'),
  shared('shared');

  const ExpenseScope(this.wireName);

  /// Argument `p_scope` de `expense_totals`.
  final String wireName;

  String labelIn(AppLocalizations l) => switch (this) {
    ExpenseScope.all => l.finScopeAll,
    ExpenseScope.chicks => l.finScopeChicks,
    ExpenseScope.layers => l.finScopeLayers,
    ExpenseScope.shared => l.finScopeShared,
  };

  bool admits(Expense expense) => switch (this) {
    ExpenseScope.all => true,
    ExpenseScope.chicks => expense.livestockCategory == LivestockCategory.chick,
    ExpenseScope.layers => expense.livestockCategory == LivestockCategory.layer,
    ExpenseScope.shared => expense.livestockCategory == null,
  };
}

/// Une vente.
///
/// LE CLIENT EST SAISI A LA VOLEE, pas choisi dans une liste : il n'y a pas
/// de referentiel clients, et c'est une decision produit. Un acheteur de
/// marche ne revient pas forcement, et l'obliger a exister avant la vente
/// ajouterait un ecran au geste le plus frequent du gestionnaire.
@immutable
class Sale {
  const Sale({
    required this.id,
    required this.organizationId,
    required this.farmId,
    required this.type,
    required this.quantity,
    required this.unit,
    required this.unitPrice,
    required this.currency,
    required this.occurredOn,
    required this.operationId,
    this.status = FinancialStatus.draft,
    this.customerName,
    this.customerPhone,
    this.contactId,
    this.notes,
    this.documentNumber,
    this.culledCount,
  }) : assert(quantity > 0, 'une vente porte une quantité positive'),
       assert(unitPrice >= 0, 'un prix unitaire n’est jamais négatif');

  factory Sale.fromRow(Map<String, dynamic> row) => Sale(
    id: row['id'] as String,
    organizationId: row['organization_id'] as String,
    farmId: row['farm_id'] as String,
    type: SaleType.fromWire(row['sale_type'] as String),
    quantity: _num(row['quantity']) ?? 0,
    unit: row['unit'] as String,
    unitPrice: _num(row['unit_price']) ?? 0,
    currency: row['currency'] as String,
    occurredOn: DateTime.parse(row['occurred_on'] as String),
    operationId: row['operation_id'] as String,
    status: FinancialStatus.fromWire(row['status'] as String),
    customerName: row['customer_name'] as String?,
    customerPhone: row['customer_phone'] as String?,
    contactId: row['contact_id'] as String?,
    notes: row['notes'] as String?,
    documentNumber: row['document_number'] as String?,
    culledCount: (row['culled_count'] as num?)?.toInt(),
  );

  final String id;
  final String organizationId;
  final String farmId;
  final SaleType type;
  final double quantity;
  final String unit;
  final double unitPrice;
  final String currency;
  final FinancialStatus status;
  final DateTime occurredOn;
  final String operationId;

  /// Saisis au moment de la vente. Facultatifs : une vente comptant a un
  /// passant n'a pas de nom, et l'exiger ferait inventer des « Client ».
  final String? customerName;
  final String? customerPhone;

  /// Fiche du client (ADR-049). Nom et téléphone ci-dessus en sont la copie.
  final String? contactId;

  final String? notes;

  /// Numero de facture, pose par le serveur a la confirmation. Nul tant que
  /// la vente est un brouillon : numeroter un brouillon abandonne laisserait
  /// un trou dans la suite.
  final String? documentNumber;

  /// Pondeuses sorties du cheptel par une vente de reforme (ADR-044). Le
  /// serveur ecrit la reforme dans la meme transaction ; nul pour les
  /// autres ventes, et pour les reformes anterieures au lien.
  final int? culledCount;

  /// Miroir de la colonne generee cote serveur : `quantity * unit_price`.
  /// Recalcule ici pour l'affichage immediat, avant l'envoi.
  double get totalAmount => quantity * unitPrice;

  bool get isEditable => status.isEditable;

  Map<String, Object?> toPayload() => <String, Object?>{
    'organization_id': organizationId,
    'farm_id': farmId,
    'sale_type': type.wireName,
    'quantity': quantity,
    'unit': unit,
    'unit_price': unitPrice,
    'currency': currency,
    'status': status.wireName,
    'occurred_on': asDate(occurredOn),
    'operation_id': operationId,
    if (customerName != null) 'customer_name': customerName,
    if (customerPhone != null) 'customer_phone': customerPhone,
    if (contactId != null) 'contact_id': contactId,
    if (notes != null) 'notes': notes,
    if (culledCount != null) 'culled_count': culledCount,
  };
}

/// Un encaissement.
@immutable
class Payment {
  const Payment({
    required this.id,
    required this.organizationId,
    required this.saleId,
    required this.amount,
    required this.currency,
    required this.method,
    required this.paidOn,
    required this.operationId,
    this.status = FinancialStatus.confirmed,
    this.externalReference,
    this.receiptNumber,
  }) : assert(amount > 0, 'un règlement porte un montant positif');

  factory Payment.fromRow(Map<String, dynamic> row) => Payment(
    id: row['id'] as String,
    organizationId: row['organization_id'] as String,
    saleId: row['sale_id'] as String,
    amount: _num(row['amount']) ?? 0,
    currency: row['currency'] as String,
    method: PaymentMethod.fromWire(row['method'] as String),
    paidOn: DateTime.parse(row['paid_on'] as String),
    operationId: row['operation_id'] as String,
    status: FinancialStatus.fromWire(row['status'] as String),
    externalReference: row['external_reference'] as String?,
    receiptNumber: row['receipt_number'] as String?,
  );

  final String id;
  final String organizationId;
  final String saleId;
  final double amount;
  final String currency;
  final PaymentMethod method;
  final FinancialStatus status;
  final DateTime paidOn;
  final String operationId;

  /// Numero de transaction mobile money, bordereau. C'est ce qui permet de
  /// retrouver un reglement conteste.
  final String? externalReference;

  /// Numero du recu, pose par le serveur a la confirmation. Nul sur les
  /// encaissements anterieurs a la numerotation.
  final String? receiptNumber;

  Map<String, Object?> toPayload() => <String, Object?>{
    'organization_id': organizationId,
    'sale_id': saleId,
    'amount': amount,
    'currency': currency,
    'method': method.wireName,
    'status': status.wireName,
    'paid_on': asDate(paidOn),
    'operation_id': operationId,
    if (externalReference != null) 'external_reference': externalReference,
  };
}

/// Reste du sur une vente, lu depuis la vue `sale_balances`.
///
/// LE STATUT « PAYE / CREDIT » N'EST PAS UNE COLONNE, et c'est deliberé. Un
/// statut stocke mentirait des le premier reglement partiel : il faudrait le
/// mettre a jour a chaque encaissement, et il derive au premier oubli.
///
/// La creance est une soustraction : total confirme moins reglements
/// confirmes. Elle ne peut pas se tromper.
@immutable
class SaleBalance {
  const SaleBalance({
    required this.saleId,
    required this.totalAmount,
    required this.paidAmount,
    required this.currency,
    required this.occurredOn,
    this.customerName,
  });

  factory SaleBalance.fromRow(Map<String, dynamic> row) => SaleBalance(
    saleId: row['sale_id'] as String? ?? row['id'] as String,
    totalAmount: _num(row['total_amount']) ?? 0,
    paidAmount: _num(row['paid_amount']) ?? 0,
    currency: row['currency'] as String,
    occurredOn: DateTime.parse(row['occurred_on'] as String),
    customerName: row['customer_name'] as String?,
  );

  final String saleId;
  final double totalAmount;
  final double paidAmount;
  final String currency;
  final DateTime occurredOn;
  final String? customerName;

  /// Reste du.
  double get outstanding => totalAmount - paidAmount;

  /// Entierement reglee.
  bool get isSettled => outstanding <= 0;

  /// Reglee en partie seulement. Ni « payee », ni « impayee » : c'est le
  /// cas le plus frequent sur un marche, et le confondre avec l'un des deux
  /// fausserait la relance.
  bool get isPartial => paidAmount > 0 && outstanding > 0;
}

double? _num(Object? value) => switch (value) {
  null => null,
  final num n => n.toDouble(),
  // PostgreSQL rend les `numeric` sous forme de chaine pour ne pas perdre
  // de precision. Les lire comme des nombres donnerait `null` en silence,
  // donc un montant a zero sans erreur, sur une ligne financiere.
  final String s => double.tryParse(s),
  _ => null,
};

int _attachmentCount(Object? value) => value is List ? value.length : 0;

/// Un total dans une devise. Une ferme peut tenir ses comptes dans
/// plusieurs : on ne les additionne jamais entre elles.
@immutable
class CurrencyTotal {
  const CurrencyTotal(this.currency, this.amount);

  factory CurrencyTotal.fromRow(Map<String, dynamic> row) =>
      CurrencyTotal(row['currency'] as String, _num(row['amount']) ?? 0);

  final String currency;
  final double amount;
}
