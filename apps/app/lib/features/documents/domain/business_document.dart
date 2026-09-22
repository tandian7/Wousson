import 'package:flutter/foundation.dart';

import '../../../core/i18n/l10n.dart';
import 'legal_identity.dart';

/// Nature d'une piece.
///
/// Le prefixe n'est pas decoratif : c'est celui que le serveur pose dans le
/// numero, et l'ecran s'en sert pour reconnaitre une piece sans relire sa
/// provenance. `app.next_document_number` en est la seule source.
enum DocumentKind {
  invoice('FA'),
  receipt('RC'),
  entryVoucher('BE'),
  exitVoucher('BS');

  const DocumentKind(this.prefix);

  /// Deux lettres, celles que porte le numero.
  final String prefix;

  /// Nom court, pour un bouton ou un menu : « Facture », « Invoice ».
  String labelIn(AppLocalizations l) => switch (this) {
    DocumentKind.invoice => l.docInvoice,
    DocumentKind.receipt => l.docReceipt,
    DocumentKind.entryVoucher => l.docEntryVoucher,
    DocumentKind.exitVoucher => l.docExitVoucher,
  };

  /// Titre imprime en tete de la piece, dans la langue de celui qui l'emet.
  String headingIn(AppLocalizations l) => switch (this) {
    DocumentKind.invoice => l.docInvoiceHeading,
    DocumentKind.receipt => l.docReceiptHeading,
    DocumentKind.entryVoucher => l.docEntryHeading,
    DocumentKind.exitVoucher => l.docExitHeading,
  };

  /// Retrouve la nature depuis un numero emis.
  static DocumentKind fromNumber(String number) => values.firstWhere(
    (k) => number.startsWith('${k.prefix}-'),
    orElse: () =>
        throw ArgumentError.value(number, 'number', 'numéro de pièce inconnu'),
  );
}

/// Une ligne du corps du document.
///
/// `quantity` et `unitPrice` sont facultatifs : un bon de sortie decrit une
/// quantite sans prix, un recu un montant sans quantite. Une ligne qui n'a
/// pas de prix n'en invente pas un a zero.
@immutable
class DocumentLine {
  const DocumentLine({
    required this.designation,
    this.quantity,
    this.unit,
    this.unitPrice,
    this.total,
  });

  final String designation;
  final double? quantity;
  final String? unit;
  final double? unitPrice;
  final double? total;
}

/// Une mention de l'en-tete ou du pied : « Client », « Mode de reglement »,
/// « Ferme ». Un couple, pour que l'ordre d'impression soit celui de la
/// composition et non celui d'une table de hachage.
@immutable
class DocumentField {
  const DocumentField(this.label, this.value);

  final String label;
  final String value;
}

/// Une piece prete a imprimer.
///
/// ELLE NE CALCULE RIEN. Le numero vient du serveur, les montants viennent
/// des ecritures deja enregistrees. Un document qui recalculerait son total
/// finirait par afficher autre chose que ce que la base a retenu, et c'est
/// la version imprimee que le client garde.
@immutable
class BusinessDocument {
  const BusinessDocument({
    required this.kind,
    required this.number,
    required this.issuedOn,
    required this.issuer,
    required this.farmName,
    required this.lines,
    this.counterpartyLabel,
    this.counterpartyName,
    this.counterpartyPhone,
    this.currency,
    this.total,
    this.totalLabel,
    this.fields = const <DocumentField>[],
    this.footnote,
  });

  final DocumentKind kind;

  /// Numero emis par le serveur, par exemple `FA-2026-000123`.
  final String number;

  final DateTime issuedOn;
  final LegalIdentity issuer;
  final String farmName;

  /// « Client », « Fournisseur », « Destinataire » selon la piece.
  final String? counterpartyLabel;
  final String? counterpartyName;
  final String? counterpartyPhone;

  final List<DocumentLine> lines;

  final String? currency;
  final double? total;

  /// « Total », « Montant recu », « Valeur du mouvement ».
  final String? totalLabel;

  final List<DocumentField> fields;
  final String? footnote;

  /// Nom de fichier propose au partage. Le numero suffit a l'identifier, et
  /// il ne contient que des caracteres sans danger pour un systeme de
  /// fichiers.
  String get fileName => '$number.pdf';
}
