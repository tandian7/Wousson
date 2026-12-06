import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:wousson/features/documents/application/document_pdf.dart';
import 'package:wousson/features/documents/domain/business_document.dart';
import 'package:wousson/features/documents/domain/document_format.dart';
import 'package:wousson/features/documents/domain/legal_identity.dart';

/// Le rendu PDF.
///
/// CE QUE CES TESTS FIGENT : les quatre pieces se composent sans lever, y
/// compris les cas maigres, pas de client, pas de prix, aucune mention
/// complementaire. Une piece qui echoue au moment de l'impression echoue
/// devant le client, comptoir ouvert.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const issuer = LegalIdentity(
    organizationId: 'org-1',
    displayName: 'Ferme de Kindia',
    legalName: 'Ferme Avicole Kindia SARL',
    legalForm: 'SARL',
    taxId: '123456789',
    tradeRegister: 'GN.KND.2026.B.00123',
    taxRegime: 'Régime réel simplifie',
    address: 'Route de Mamou, Kindia',
    phone: '+224620000000',
    contactEmail: 'contact@ferme-kindia.gn',
  );

  BusinessDocument document({
    required DocumentKind kind,
    String? counterparty = 'Marche Madina',
    String? currency = 'GNF',
    double? total = 3840000,
    List<DocumentField> fields = const <DocumentField>[],
  }) => BusinessDocument(
    kind: kind,
    number: '${kind.prefix}-2026-000012',
    issuedOn: DateTime(2026, 2, 11),
    issuer: issuer,
    farmName: 'Ferme A',
    counterpartyLabel: 'Client',
    counterpartyName: counterparty,
    lines: <DocumentLine>[
      DocumentLine(
        designation: 'Œufs',
        quantity: 120,
        unit: 'alveole',
        unitPrice: currency == null ? null : 32000,
        total: total,
      ),
    ],
    currency: currency,
    total: total,
    totalLabel: 'Total',
    fields: fields,
  );

  /// Un PDF commence par `%PDF`. C'est la verification la plus simple qui
  /// distingue un fichier reel d'un tableau d'octets vide.
  void expectPdf(List<int> bytes) {
    expect(bytes.length, greaterThan(1000));
    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
  }

  for (final kind in DocumentKind.values) {
    test('${kind.name} : le fichier est un PDF valide', () async {
      final bytes = await buildDocumentPdf(document(kind: kind));
      expectPdf(bytes);
    });

    // La piece sort dans la langue de celui qui l'emet (ADR-022) : ses
    // textes viennent de l'autre catalogue, et le rendu ne doit pas casser.
    test('${kind.name} : la piece se construit aussi en anglais', () async {
      Intl.defaultLocale = 'en';
      addTearDown(() => Intl.defaultLocale = null);
      final bytes = await buildDocumentPdf(document(kind: kind));
      expectPdf(bytes);
    });
  }

  test('une pièce sans destinataire ni montant se rend quand même', () async {
    final bytes = await buildDocumentPdf(
      document(
        kind: DocumentKind.exitVoucher,
        counterparty: null,
        currency: null,
        total: null,
      ),
    );

    expectPdf(bytes);
  });

  // LE NOM DU CLIENT EST DU TEXTE LIBRE, et il porte des accents : « Conde »
  // s'ecrit Condé. Le reste du produit ecrit sans accent par convention ;
  // cette donnee-la doit en avoir, sans quoi le test ne teste rien.
  test('un nom de client accentué sort quand même', () async {
    final bytes = await buildDocumentPdf(
      document(kind: DocumentKind.invoice, counterparty: 'Aïssatou Condé'),
    );

    expectPdf(bytes);
  });

  test('les mentions complementaires ne cassent pas la mise en page', () async {
    final bytes = await buildDocumentPdf(
      document(
        kind: DocumentKind.receipt,
        fields: const <DocumentField>[
          DocumentField('Mode de règlement', 'Mobile money'),
          DocumentField('Référence', 'OM-8891'),
          DocumentField('Reste dû', '1 840 000 GNF'),
        ],
      ),
    );

    expectPdf(bytes);
  });

  // ADR-029 : la piece sort meme sans NIF, RCCM ni adresse.
  group('Émetteur incomplet', () {
    const bare = LegalIdentity(
      organizationId: 'org-2',
      displayName: 'Ferme de Dubréka',
    );

    test('les mentions obligatoires absentes s’impriment « Xxxxx »', () {
      final lines = issuerLines(bare);
      expect(lines, contains('Xxxxx'));
      expect(lines, contains('NIF : Xxxxx'));
      expect(lines, contains('RCCM : Xxxxx'));
    });

    test('une mention facultative absente disparaît', () {
      expect(issuerLines(bare), hasLength(3));
    });

    for (final kind in DocumentKind.values) {
      test('${kind.name} : la pièce se rend quand même', () async {
        final bytes = await buildDocumentPdf(
          BusinessDocument(
            kind: kind,
            number: '${kind.prefix}-2026-000013',
            issuedOn: DateTime(2026, 9, 24),
            issuer: bare,
            farmName: 'Ferme B',
            lines: const <DocumentLine>[DocumentLine(designation: 'Œufs')],
          ),
        );
        expectPdf(bytes);
      });
    }
  });

  // « Œufs » est la ligne de presque chaque facture. Une police sans ce
  // glyphe l'imprime « ufs », sans erreur : seul l'avertissement du moteur
  // le trahit.
  test('chaque caractère français a son glyphe', () async {
    final warnings = <String>[];
    await runZoned(
      () => buildDocumentPdf(
        document(
          kind: DocumentKind.invoice,
          counterparty: 'Aïssatou Condé, l’Œillet',
          fields: const <DocumentField>[
            DocumentField('Reste dû', '« 1 840 000 GNF »'),
          ],
        ),
      ),
      zoneSpecification: ZoneSpecification(
        print: (self, parent, zone, line) => warnings.add(line),
      ),
    );

    expect(warnings.where((w) => w.contains('Unable to find a font')), isEmpty);
  });

  group('Mise en forme', () {
    test('les montants se groupent par trois, sans décimale', () {
      expect(formatDocumentAmount(3840000, 'GNF'), '3 840 000 GNF');
      expect(formatDocumentAmount(500, 'GNF'), '500 GNF');
    });

    // Le signe ne doit pas casser le groupement : « -1 200 », et non
    // « - 1200 » ni « -1 200 » decale d'un cran.
    test('un montant négatif garde son groupement', () {
      expect(formatDocumentAmount(-1200, 'GNF'), '-1 200 GNF');
    });

    test('une quantité entière ne traîne pas de décimale', () {
      expect(formatDocumentQuantity(120), '120');
      expect(formatDocumentQuantity(12.5), '12,5');
    });

    test('la date se lit jour, mois, année', () {
      expect(formatDocumentDate(DateTime(2026, 9, 3)), '03/09/2026');
    });
  });
}
