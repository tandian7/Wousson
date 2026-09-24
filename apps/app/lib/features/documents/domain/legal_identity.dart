import 'package:flutter/foundation.dart';

import '../../../core/i18n/l10n.dart';

/// L'identite legale de l'exploitation, telle qu'elle doit figurer en tete
/// de chaque piece qu'elle emet.
///
/// ELLE N'EST PAS SAISIE DANS L'APPLICATION. `organizations_update` est
/// reservee a l'equipe Wousson : ces champs engagent toutes les pieces deja
/// imprimees, et un NIF corrige apres coup rendrait faux ce qui est sorti
/// avant. Le client la lit, la console plateforme l'ecrit.
@immutable
class LegalIdentity {
  const LegalIdentity({
    required this.organizationId,
    required this.displayName,
    this.legalName,
    this.legalForm,
    this.taxId,
    this.tradeRegister,
    this.taxRegime,
    this.address,
    this.phone,
    this.contactEmail,
  });

  factory LegalIdentity.fromRow(Map<String, dynamic> row) => LegalIdentity(
    organizationId: row['id'] as String,
    displayName: row['name'] as String,
    legalName: _clean(row['legal_name']),
    legalForm: _clean(row['legal_form']),
    taxId: _clean(row['tax_id']),
    tradeRegister: _clean(row['trade_register']),
    taxRegime: _clean(row['tax_regime']),
    address: _clean(row['address']),
    phone: _clean(row['phone']),
    contactEmail: _clean(row['contact_email']),
  );

  /// Les colonnes lues sur `organizations`. Une seule liste, pour que la
  /// requete et la lecture ne divergent pas.
  static const String columns =
      'id, name, legal_name, legal_form, tax_id, trade_register, '
      'tax_regime, address, phone, contact_email';

  final String organizationId;

  /// Nom d'usage, celui que l'application affiche partout ailleurs.
  final String displayName;

  final String? legalName;
  final String? legalForm;
  final String? taxId;
  final String? tradeRegister;
  final String? taxRegime;
  final String? address;
  final String? phone;
  final String? contactEmail;

  /// Ce qui figure en tete du document : la raison sociale si elle est
  /// connue, le nom d'usage sinon.
  String get headerName => legalName ?? displayName;

  /// Ce qui s'imprime a la place d'une mention obligatoire absente
  /// (ADR-029). L'emplacement reste visible : on voit ce qui manque.
  static const String placeholder = 'Xxxxx';

  /// Ce qui manque pour qu'une piece soit opposable.
  ///
  /// QUATRE MENTIONS, PAS UNE DE PLUS. La piece s'emet quand meme
  /// (ADR-029) ; on les nomme une par une pour que l'ecran dise quoi
  /// demander a Wousson.
  List<String> missingIn(AppLocalizations l) => <String>[
    if (legalName == null) l.docMissingLegalName,
    if (taxId == null) l.docMissingTaxId,
    if (tradeRegister == null) l.docMissingTradeRegister,
    if (address == null) l.docMissingAddress,
  ];

  bool get isComplete =>
      legalName != null &&
      taxId != null &&
      tradeRegister != null &&
      address != null;

  static String? _clean(Object? value) {
    if (value is! String) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
}
