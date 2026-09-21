import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/features/documents/domain/business_document.dart';
import 'package:wousson/features/documents/domain/document_assembly.dart';
import 'package:wousson/features/documents/domain/legal_identity.dart';
import 'package:wousson/features/finance/domain/finance.dart';
import 'package:wousson/features/inventory/domain/inventory.dart';

/// Composition des pieces.
///
/// CE QUE CES TESTS FIGENT : une piece ne s'invente rien. Elle porte le
/// numero que le serveur a pose, les montants que la base a retenus, et
/// elle refuse d'exister quand l'ecriture n'a pas encore ete confirmee.
/// Une facture de brouillon serait une facture sans numero, donc un trou
/// dans la suite -- et une suite trouee se fait rejeter en bloc.
void main() {
  const orgId = 'org-1';
  const farmId = 'farm-1';

  const issuer = LegalIdentity(
    organizationId: orgId,
    displayName: 'Ferme de Kindia',
    legalName: 'Ferme Avicole Kindia SARL',
    legalForm: 'SARL',
    taxId: '123456789',
    tradeRegister: 'GN.KND.2026.B.00123',
    address: 'Route de Mamou, Kindia',
  );

  Sale sale({
    String? number = 'FA-2026-000012',
    String? customer = 'Marche Madina',
    FinancialStatus status = FinancialStatus.confirmed,
  }) => Sale(
    id: 'sale-1',
    organizationId: orgId,
    farmId: farmId,
    type: SaleType.eggs,
    quantity: 120,
    unit: 'alveole',
    unitPrice: 32000,
    currency: 'GNF',
    occurredOn: DateTime(2026, 2, 11),
    operationId: 'op-1',
    status: status,
    customerName: customer,
    documentNumber: number,
  );

  Payment payment({String? number = 'RC-2026-000003'}) => Payment(
    id: 'pay-1',
    organizationId: orgId,
    saleId: 'sale-1',
    amount: 2000000,
    currency: 'GNF',
    method: PaymentMethod.mobileMoney,
    paidOn: DateTime(2026, 2, 12),
    operationId: 'op-2',
    externalReference: 'OM-8891',
    receiptNumber: number,
  );

  const item = InventoryItem(
    id: 'item-1',
    organizationId: orgId,
    farmId: farmId,
    name: 'Aliment ponte',
    category: InventoryCategory.feed,
    unit: 'kg',
  );

  InventoryMovement movement({
    required InventoryMovementType type,
    String? number = 'BE-2026-000004',
    double? unitCost,
  }) => InventoryMovement(
    id: 'mov-1',
    organizationId: orgId,
    farmId: farmId,
    itemId: 'item-1',
    type: type,
    quantity: 500,
    occurredOn: DateTime(2026, 2, 1),
    operationId: 'op-3',
    unitCost: unitCost,
    currency: unitCost == null ? null : 'GNF',
    voucherNumber: number,
  );

  group('Facture', () {
    test('elle porte le numéro pose par le serveur', () {
      final document = invoiceFor(
        sale: sale(),
        issuer: issuer,
        farmName: 'Ferme A',
      );

      expect(document.kind, DocumentKind.invoice);
      expect(document.number, 'FA-2026-000012');
      expect(document.issuedOn, DateTime(2026, 2, 11));
    });

    test('le total vient de la vente, il n’est pas recalcule autrement', () {
      final vente = sale();
      final document = invoiceFor(
        sale: vente,
        issuer: issuer,
        farmName: 'Ferme A',
      );

      expect(document.total, vente.totalAmount);
      expect(document.lines.single.quantity, 120);
      expect(document.lines.single.unitPrice, 32000);
      expect(document.currency, 'GNF');
    });

    // UNE VENTE COMPTANT N'A PAS DE NOM. Inventer « Client » ferait croire
    // a un tiers identifie ; « Client comptant » dit ce qui s est passe.
    test('une vente sans client nomme le dit sans inventer de nom', () {
      final document = invoiceFor(
        sale: sale(customer: null),
        issuer: issuer,
        farmName: 'Ferme A',
      );

      expect(document.counterpartyName, 'Client comptant');
    });

    test('un brouillon n’a pas de facture, et le refus se lit', () {
      expect(
        () => invoiceFor(
          sale: sale(number: null, status: FinancialStatus.draft),
          issuer: issuer,
          farmName: 'Ferme A',
        ),
        throwsA(isA<DocumentNotIssued>()),
      );
    });

    // L'ETAT NET DE LA TRANSACTION : ce qui est deja regle, ce qui reste
    // du. Sans le solde, la facture ne dirait que ce qui a ete vendu, pas
    // ou en est le client.
    test('le solde figure quand la balance est connue', () {
      final document = invoiceFor(
        sale: sale(),
        issuer: issuer,
        farmName: 'Ferme A',
        balance: SaleBalance(
          saleId: 'sale-1',
          totalAmount: 3840000,
          paidAmount: 2000000,
          currency: 'GNF',
          occurredOn: DateTime(2026, 2, 11),
        ),
      );

      final labels = document.fields.map((f) => f.label).toList();
      expect(labels, containsAll(<String>['Montant réglé', 'Reste dû']));
      expect(
        document.fields.firstWhere((f) => f.label == 'Montant réglé').value,
        '2 000 000 GNF',
      );
      expect(
        document.fields.firstWhere((f) => f.label == 'Reste dû').value,
        '1 840 000 GNF',
      );
    });

    test('une vente entièrement réglée le dit en toutes lettres', () {
      final document = invoiceFor(
        sale: sale(),
        issuer: issuer,
        farmName: 'Ferme A',
        balance: SaleBalance(
          saleId: 'sale-1',
          totalAmount: 3840000,
          paidAmount: 3840000,
          currency: 'GNF',
          occurredOn: DateTime(2026, 2, 11),
        ),
      );

      final reste = document.fields.firstWhere((f) => f.label == 'Reste dû');
      expect(reste.value, 'Solde, plus rien du');
    });

    test('sans balance connue, la facture ne prétend rien du solde', () {
      final document = invoiceFor(
        sale: sale(),
        issuer: issuer,
        farmName: 'Ferme A',
      );

      final labels = document.fields.map((f) => f.label).toList();
      expect(labels, isNot(contains('Reste dû')));
    });
  });

  group('Reçu', () {
    test('il renvoie à la facture qu’il règle', () {
      final document = receiptFor(
        payment: payment(),
        sale: sale(),
        issuer: issuer,
        farmName: 'Ferme A',
      );

      expect(document.kind, DocumentKind.receipt);
      expect(document.number, 'RC-2026-000003');
      expect(document.lines.single.designation, contains('FA-2026-000012'));
      expect(document.total, 2000000);
    });

    test('le mode de règlement et sa référence figurent sur la pièce', () {
      final document = receiptFor(
        payment: payment(),
        sale: sale(),
        issuer: issuer,
        farmName: 'Ferme A',
      );

      final labels = document.fields.map((f) => f.label).toList();
      expect(labels, contains('Mode de règlement'));
      expect(labels, contains('Référence'));
      expect(
        document.fields.firstWhere((f) => f.label == 'Référence').value,
        'OM-8891',
      );
    });

    // UN RECU QUI TAIT LE RESTE DU laisse croire au client que sa dette est
    // soldee. C'est la source de litige la plus banale sur un marche.
    test('le reste du après règlement est annonce', () {
      final document = receiptFor(
        payment: payment(),
        sale: sale(),
        issuer: issuer,
        farmName: 'Ferme A',
        outstandingAfter: 1840000,
      );

      final reste = document.fields.firstWhere((f) => f.label == 'Reste dû');
      expect(reste.value, '1 840 000 GNF');
    });

    test('une vente soldee le dit en toutes lettres', () {
      final document = receiptFor(
        payment: payment(),
        sale: sale(),
        issuer: issuer,
        farmName: 'Ferme A',
        outstandingAfter: 0,
      );

      final reste = document.fields.firstWhere((f) => f.label == 'Reste dû');
      expect(reste.value, 'Solde, plus rien du');
    });
  });

  group('Bon d’entrée et bon de sortie', () {
    // LE SENS VIENT DU TYPE, jamais du signe de la quantite -- meme regle
    // que dans la base, ou la quantite est toujours positive.
    test('un achat produit un bon d’entrée', () {
      final document = voucherFor(
        movement: movement(type: InventoryMovementType.purchase),
        item: item,
        issuer: issuer,
        farmName: 'Ferme A',
      );

      expect(document.kind, DocumentKind.entryVoucher);
    });

    test('une consommation produit un bon de sortie', () {
      final document = voucherFor(
        movement: movement(
          type: InventoryMovementType.consumption,
          number: 'BS-2026-000009',
        ),
        item: item,
        issuer: issuer,
        farmName: 'Ferme A',
      );

      expect(document.kind, DocumentKind.exitVoucher);
      expect(document.number, 'BS-2026-000009');
    });

    test('sans coût’unitaire, le bon ne montre aucun montant', () {
      final document = voucherFor(
        movement: movement(type: InventoryMovementType.consumption),
        item: item,
        issuer: issuer,
        farmName: 'Ferme A',
      );

      expect(document.total, isNull);
      expect(document.totalLabel, isNull);
      expect(document.lines.single.unitPrice, isNull);
    });

    test('avec un coût’unitaire, la valeur du mouvement apparaît', () {
      final document = voucherFor(
        movement: movement(
          type: InventoryMovementType.purchase,
          unitCost: 8500,
        ),
        item: item,
        issuer: issuer,
        farmName: 'Ferme A',
      );

      expect(document.total, 500 * 8500);
      expect(document.totalLabel, 'Valeur du mouvement');
      expect(document.currency, 'GNF');
    });

    test('un mouvement antérieur à la numérotation n’a pas de bon', () {
      expect(
        () => voucherFor(
          movement: movement(
            type: InventoryMovementType.purchase,
            number: null,
          ),
          item: item,
          issuer: issuer,
          farmName: 'Ferme A',
        ),
        throwsA(isA<DocumentNotIssued>()),
      );
    });
  });

  group('La nature se lit dans le numéro', () {
    test('chaque préfixe désigne sa pièce', () {
      expect(DocumentKind.fromNumber('FA-2026-000001'), DocumentKind.invoice);
      expect(DocumentKind.fromNumber('RC-2026-000001'), DocumentKind.receipt);
      expect(
        DocumentKind.fromNumber('BE-2026-000001'),
        DocumentKind.entryVoucher,
      );
      expect(
        DocumentKind.fromNumber('BS-2026-000001'),
        DocumentKind.exitVoucher,
      );
    });

    test('un numéro d’une autre forme est refusé, pas devine', () {
      expect(
        () => DocumentKind.fromNumber('XX-2026-000001'),
        throwsA(isA<ArgumentError>()),
      );
    });
  });
}
