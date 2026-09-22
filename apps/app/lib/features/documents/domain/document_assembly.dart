import '../../../core/i18n/l10n.dart';
import '../../finance/domain/finance.dart';
import '../../inventory/domain/inventory.dart';
import 'business_document.dart';
import 'document_format.dart';
import 'legal_identity.dart';

/// Composition des pieces, a partir d'ecritures deja enregistrees.
///
/// FONCTIONS PURES, SANS RESEAU. Une piece se compose entierement a partir
/// de ce que l'ecran a deja en main ; ce qui manque, l'identite legale, le
/// nom de la ferme, lui est passe. C'est ce qui rend la mise en page
/// verifiable par un test sans base de donnees.
///
/// AUCUN RECALCUL. Le numero vient du serveur, les montants viennent des
/// ecritures. Une piece qui recalculerait son total finirait par afficher
/// autre chose que ce que la base a retenu, et c'est l'imprime que le client
/// garde.

/// Leve quand on demande la piece d'une ecriture qui n'en a pas encore.
class DocumentNotIssued implements Exception {
  const DocumentNotIssued(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Facture d'une vente confirmee.
///
/// [balance] porte l'etat net de la transaction, ce qui est deja regle et
/// ce qui reste du. Sans lui, la piece ne montre que ce qui a ete vendu ; un
/// client credite au moment de l'impression n'a pas a decouvrir sa dette
/// autrement que sur la facture elle-meme.
BusinessDocument invoiceFor({
  required Sale sale,
  required LegalIdentity issuer,
  required String farmName,
  SaleBalance? balance,
}) {
  final number = sale.documentNumber;
  if (number == null) {
    throw DocumentNotIssued(currentL10n.docDraftSale);
  }

  return BusinessDocument(
    kind: DocumentKind.invoice,
    number: number,
    issuedOn: sale.occurredOn,
    issuer: issuer,
    farmName: farmName,
    counterpartyLabel: currentL10n.docCustomer,
    // UNE VENTE COMPTANT N'A PAS DE NOM, et on ne lui en invente pas un.
    // « Client comptant » dit exactement ce qui s est passe.
    counterpartyName: sale.customerName ?? currentL10n.docCashCustomer,
    counterpartyPhone: sale.customerPhone,
    lines: <DocumentLine>[
      DocumentLine(
        designation: sale.type.labelIn(currentL10n),
        quantity: sale.quantity,
        unit: sale.unit,
        unitPrice: sale.unitPrice,
        total: sale.totalAmount,
      ),
    ],
    currency: sale.currency,
    total: sale.totalAmount,
    totalLabel: currentL10n.docTotal,
    fields: <DocumentField>[
      if (balance != null) ...<DocumentField>[
        DocumentField(
          currentL10n.docAmountPaid,
          formatDocumentAmount(balance.paidAmount, sale.currency),
        ),
        DocumentField(
          currentL10n.docAmountDue,
          balance.isSettled
              ? currentL10n.docSettled
              : formatDocumentAmount(balance.outstanding, sale.currency),
        ),
      ],
      if (sale.notes != null)
        DocumentField(currentL10n.docObservation, sale.notes!),
    ],
  );
}

/// Recu d'un encaissement.
///
/// [outstandingAfter] est le reste du apres ce reglement, quand il est
/// connu. Un recu qui n'annonce pas le reste laisse croire au client que sa
/// dette est soldee.
BusinessDocument receiptFor({
  required Payment payment,
  required Sale sale,
  required LegalIdentity issuer,
  required String farmName,
  double? outstandingAfter,
}) {
  final number = payment.receiptNumber;
  if (number == null) {
    throw DocumentNotIssued(currentL10n.docNoReceiptNumber);
  }

  return BusinessDocument(
    kind: DocumentKind.receipt,
    number: number,
    issuedOn: payment.paidOn,
    issuer: issuer,
    farmName: farmName,
    counterpartyLabel: currentL10n.docReceivedFrom,
    counterpartyName: sale.customerName ?? currentL10n.docCashCustomer,
    counterpartyPhone: sale.customerPhone,
    lines: <DocumentLine>[
      DocumentLine(
        designation: sale.documentNumber == null
            ? currentL10n.docPaymentForSaleOf(
                formatDocumentDate(sale.occurredOn),
              )
            : currentL10n.docPaymentForInvoice(sale.documentNumber!),
        total: payment.amount,
      ),
    ],
    currency: payment.currency,
    total: payment.amount,
    totalLabel: currentL10n.docAmountReceived,
    fields: <DocumentField>[
      DocumentField(
        currentL10n.docPaymentMethod,
        payment.method.labelIn(currentL10n),
      ),
      if (payment.externalReference != null)
        DocumentField(currentL10n.docReference, payment.externalReference!),
      if (outstandingAfter != null)
        DocumentField(
          currentL10n.docAmountDue,
          outstandingAfter <= 0
              ? currentL10n.docSettled
              : formatDocumentAmount(outstandingAfter, payment.currency),
        ),
    ],
  );
}

/// Bon d'entree ou de sortie d'un mouvement de stock.
///
/// Le sens vient du type du mouvement, jamais du signe de la quantite,
/// meme regle que dans la base.
BusinessDocument voucherFor({
  required InventoryMovement movement,
  required InventoryItem item,
  required LegalIdentity issuer,
  required String farmName,
  String? authorName,
}) {
  final number = movement.voucherNumber;
  if (number == null) {
    throw DocumentNotIssued(currentL10n.docVoucherBeforeNumbering);
  }

  final cost = movement.unitCost;
  final value = cost == null ? null : cost * movement.quantity;

  return BusinessDocument(
    kind: movement.type.isEntry
        ? DocumentKind.entryVoucher
        : DocumentKind.exitVoucher,
    number: number,
    issuedOn: movement.occurredOn,
    issuer: issuer,
    farmName: farmName,
    lines: <DocumentLine>[
      DocumentLine(
        designation: item.name,
        quantity: movement.quantity,
        unit: item.unit,
        unitPrice: cost,
        total: value,
      ),
    ],
    currency: movement.currency,
    total: value,
    totalLabel: value == null ? null : currentL10n.docMovementValue,
    fields: <DocumentField>[
      DocumentField(currentL10n.docNature, movement.type.labelIn(currentL10n)),
      if (movement.isReversal)
        DocumentField(
          currentL10n.docCorrection,
          currentL10n.docCancelledEarlier,
        ),
      if (authorName != null)
        DocumentField(currentL10n.docEnteredBy, authorName),
      if (movement.notes != null)
        DocumentField(currentL10n.docReason, movement.notes!),
    ],
  );
}
