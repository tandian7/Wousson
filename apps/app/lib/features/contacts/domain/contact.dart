import 'package:flutter/foundation.dart';

/// Un client ou un fournisseur de l'organisation (ADR-049).
@immutable
class Contact {
  const Contact({
    required this.id,
    required this.organizationId,
    required this.name,
    required this.isCustomer,
    required this.isSupplier,
    this.phone,
    this.locality,
    this.notes,
    this.archivedAt,
  });

  factory Contact.fromRow(Map<String, dynamic> row) => Contact(
    id: row['id'] as String,
    organizationId: row['organization_id'] as String,
    name: row['name'] as String,
    phone: row['phone'] as String?,
    locality: row['locality'] as String?,
    notes: row['notes'] as String?,
    isCustomer: row['is_customer'] as bool? ?? true,
    isSupplier: row['is_supplier'] as bool? ?? false,
    archivedAt: switch (row['archived_at']) {
      final String s => DateTime.parse(s),
      _ => null,
    },
  );

  final String id;
  final String organizationId;
  final String name;
  final String? phone;
  final String? locality;
  final String? notes;
  final bool isCustomer;
  final bool isSupplier;
  final DateTime? archivedAt;

  bool get isArchived => archivedAt != null;

  /// Recherche par les premières lettres d'un mot du nom, ou par les
  /// chiffres du téléphone. Sans accents ni majuscules.
  bool matches(String query) {
    final q = foldForSearch(query);
    if (q.isEmpty) return true;
    final folded = foldForSearch(name);
    if (folded.startsWith(q) || folded.contains(' $q')) return true;
    final digits = query.replaceAll(RegExp(r'\D'), '');
    return digits.length >= 3 && (phone ?? '').contains(digits);
  }
}

const Map<String, String> _accents = <String, String>{
  'à': 'a', 'á': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a', 'å': 'a', //
  'ç': 'c', 'è': 'e', 'é': 'e', 'ê': 'e', 'ë': 'e', //
  'ì': 'i', 'í': 'i', 'î': 'i', 'ï': 'i', 'ñ': 'n', //
  'ò': 'o', 'ó': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o', //
  'ù': 'u', 'ú': 'u', 'û': 'u', 'ü': 'u', 'ý': 'y', 'ÿ': 'y', //
  'œ': 'oe', 'æ': 'ae', 'ß': 'ss',
};

/// Minuscules, sans accents, espaces réduits.
String foldForSearch(String input) {
  final buffer = StringBuffer();
  for (final rune in input.toLowerCase().runes) {
    final char = String.fromCharCode(rune);
    buffer.write(_accents[char] ?? char);
  }
  return buffer.toString().trim().replaceAll(RegExp(r'\s+'), ' ');
}

final RegExp _e164 = RegExp(r'^\+[1-9][0-9]{6,14}$');

/// Numéro au format international, ou `null` s'il ne peut pas l'être.
///
/// Un numéro local reçoit [dialCode] et perd son zéro de tête. La base
/// applique la même règle par une contrainte : l'écran prévient avant.
String? normalizePhone(String input, {String? dialCode}) {
  var digits = input.trim().replaceAll(RegExp(r'[\s.\-()/]'), '');
  if (digits.isEmpty) return null;
  if (digits.startsWith('00')) digits = '+${digits.substring(2)}';
  if (!digits.startsWith('+')) {
    if (dialCode == null) return null;
    digits = '+$dialCode${digits.replaceFirst(RegExp('^0+'), '')}';
  }
  return _e164.hasMatch(digits) ? digits : null;
}

/// Vrai si le champ est vide, ou s'il donne un numéro international.
bool isPhoneInputValid(String input, {String? dialCode}) =>
    input.trim().isEmpty || normalizePhone(input, dialCode: dialCode) != null;

/// Indicatif d'un pays (code ISO à deux lettres), sans le `+`.
///
/// Une liste courte : un pays absent oblige seulement à taper l'indicatif.
String? dialCodeFor(String? countryCode) => _dialCodes[countryCode];

const Map<String, String> _dialCodes = <String, String>{
  // Afrique de l'Ouest et du Centre
  'GN': '224', 'SN': '221', 'ML': '223', 'CI': '225', 'BF': '226', //
  'NE': '227', 'TG': '228', 'BJ': '229', 'GW': '245', 'SL': '232', //
  'LR': '231', 'GH': '233', 'NG': '234', 'MR': '222', 'GM': '220', //
  'CV': '238', 'CM': '237', 'TD': '235', 'CF': '236', 'GA': '241', //
  'CG': '242', 'CD': '243', 'GQ': '240',
  // Reste de l'Afrique
  'MA': '212', 'DZ': '213', 'TN': '216', 'EG': '20', 'KE': '254', //
  'TZ': '255', 'UG': '256', 'RW': '250', 'ET': '251', 'ZA': '27', //
  'MG': '261', 'AO': '244', 'MZ': '258', 'ZM': '260', 'ZW': '263',
  // Europe et Amériques
  'FR': '33', 'BE': '32', 'CH': '41', 'LU': '352', 'DE': '49', //
  'ES': '34', 'IT': '39', 'PT': '351', 'GB': '44', 'NL': '31', //
  'US': '1', 'CA': '1', 'BR': '55', 'HT': '509',
  // Asie
  'IN': '91', 'CN': '86', 'TR': '90', 'AE': '971', 'LB': '961',
};

/// Ce qu'une fiche client dit d'une ferme, calculé par `contact_summary`.
@immutable
class ContactFarmSummary {
  const ContactFarmSummary({
    required this.farmId,
    required this.farmName,
    required this.currency,
    required this.totalBought,
    required this.outstanding,
    this.lastSaleOn,
    this.eggTrays,
    this.eggAmount,
  });

  factory ContactFarmSummary.fromRow(Map<String, dynamic> row) =>
      ContactFarmSummary(
        farmId: row['farm_id'] as String,
        farmName: row['farm_name'] as String,
        currency: row['currency'] as String,
        totalBought: (row['total_bought'] as num?)?.toDouble() ?? 0,
        outstanding: (row['outstanding'] as num?)?.toDouble() ?? 0,
        lastSaleOn: switch (row['last_sale_on']) {
          final String s => DateTime.parse(s),
          _ => null,
        },
        eggTrays: (row['egg_trays'] as num?)?.toDouble(),
        eggAmount: (row['egg_amount'] as num?)?.toDouble(),
      );

  final String farmId;
  final String farmName;
  final String currency;
  final double totalBought;
  final double outstanding;
  final DateTime? lastSaleOn;
  final double? eggTrays;
  final double? eggAmount;

  /// Prix moyen de l'alvéole, ou `null` sans vente d'œufs.
  double? get averageTrayPrice => switch ((eggTrays, eggAmount)) {
    (final t?, final a?) when t > 0 => a / t,
    _ => null,
  };
}

/// Prix de l'aliment chez un fournisseur, calculé par `supplier_feed_prices`.
@immutable
class SupplierFeedPrice {
  const SupplierFeedPrice({
    required this.itemName,
    required this.unit,
    required this.currency,
    required this.averagePrice,
    required this.lastPrice,
    this.lastBoughtOn,
  });

  factory SupplierFeedPrice.fromRow(Map<String, dynamic> row) =>
      SupplierFeedPrice(
        itemName: row['item_name'] as String,
        unit: row['unit'] as String,
        currency: row['currency'] as String,
        averagePrice: (row['average_price'] as num?)?.toDouble() ?? 0,
        lastPrice: (row['last_price'] as num?)?.toDouble() ?? 0,
        lastBoughtOn: switch (row['last_bought_on']) {
          final String s => DateTime.parse(s),
          _ => null,
        },
      );

  final String itemName;
  final String unit;
  final String currency;
  final double averagePrice;
  final double lastPrice;
  final DateTime? lastBoughtOn;
}

/// Un nom écrit sur des ventes encore sans fiche.
@immutable
class UnlinkedCustomerName {
  const UnlinkedCustomerName({
    required this.name,
    required this.saleCount,
    required this.outstanding,
  });

  factory UnlinkedCustomerName.fromRow(Map<String, dynamic> row) =>
      UnlinkedCustomerName(
        name: row['name'] as String,
        saleCount: (row['sale_count'] as num).toInt(),
        outstanding: (row['outstanding'] as num?)?.toDouble() ?? 0,
      );

  final String name;
  final int saleCount;
  final double outstanding;
}
