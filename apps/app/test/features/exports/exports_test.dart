import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/features/documents/domain/legal_identity.dart';
import 'package:wousson/features/exports/application/report_pdf.dart';
import 'package:wousson/features/exports/domain/csv_writer.dart';
import 'package:wousson/features/exports/domain/ledger_export.dart';
import 'package:wousson/features/exports/domain/report_document.dart';
import 'package:wousson/features/exports/domain/reports.dart';
import 'package:wousson/features/finance/domain/finance.dart';
import 'package:wousson/features/insights/domain/period_metrics.dart';
import 'package:wousson/l10n/generated/app_localizations_fr.dart';

/// Les exports du responsable (ADR-051).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final l = AppLocalizationsFr();
  const issuer = LegalIdentity(
    organizationId: 'org',
    displayName: 'Ferme de Kindia',
  );
  String amount(double a, String c) => '${a.toStringAsFixed(0)} $c';

  group('écrivain CSV', () {
    test('le fichier commence par le BOM et garde les accents', () {
      final bytes = CsvWriter.encode(<List<String>>[
        <String>['Œufs', 'Condé'],
      ]);
      expect(bytes.take(3), <int>[0xEF, 0xBB, 0xBF]);
      expect(utf8.decode(bytes.skip(3).toList()), 'Œufs;Condé');
    });

    test(
      'point-virgule, guillemet et retour à la ligne restent dans leur cellule',
      () {
        expect(CsvWriter.cell('a;b'), '"a;b"');
        expect(CsvWriter.cell('le "gros" client'), '"le ""gros"" client"');
        expect(CsvWriter.cell('ligne 1\nligne 2'), '"ligne 1\nligne 2"');
      },
    );

    test('une formule est neutralisée, un montant négatif reste un nombre', () {
      expect(CsvWriter.cell('=HYPERLINK("x")'), '"\'=HYPERLINK(""x"")"');
      expect(CsvWriter.cell('@SUM(A1)'), "'@SUM(A1)");
      expect(CsvWriter.cell('-1200'), '-1200');
      expect(CsvWriter.cell('-12,50'), '-12,50');
    });

    test('virgule décimale, sans séparateur de milliers', () {
      expect(CsvWriter.amount(1840000, 'GNF'), '1840000');
      expect(CsvWriter.amount(12.5, 'EUR'), '12,50');
      expect(CsvWriter.quantity(2.5), '2,5');
      expect(CsvWriter.date(DateTime(2026, 2, 3)), '03/02/2026');
    });
  });

  group('écritures', () {
    Sale sale(String id, FinancialStatus status, {DateTime? on}) => Sale(
      id: id,
      organizationId: 'org',
      farmId: 'f1',
      type: SaleType.eggs,
      quantity: 10,
      unit: 'alveole',
      unitPrice: 32000,
      currency: 'GNF',
      occurredOn: on ?? DateTime(2026, 11, 5),
      operationId: id,
      status: status,
      customerName: 'Boutique Kaba',
      documentNumber: status == FinancialStatus.draft ? null : 'FA-$id',
    );

    final rows = ledgerRows(
      l: l,
      sales: <Sale>[
        sale('s1', FinancialStatus.confirmed),
        sale('s2', FinancialStatus.draft),
        sale('s3', FinancialStatus.cancelled),
      ],
      payments: <Payment>[
        Payment(
          id: 'p1',
          organizationId: 'org',
          saleId: 's0',
          amount: 100000,
          currency: 'GNF',
          method: PaymentMethod.orangeMoney,
          paidOn: DateTime(2026, 11, 2),
          operationId: 'p1',
        ),
      ],
      expenses: <Expense>[
        Expense(
          id: 'e1',
          organizationId: 'org',
          farmId: 'f1',
          category: ExpenseCategory.values.first,
          amount: 500000,
          currency: 'GNF',
          incurredOn: DateTime(2026, 11, 3),
          operationId: 'e1',
          status: FinancialStatus.confirmed,
          supplier: '=cmd',
        ),
      ],
      earlierSales: <Sale>[
        sale('s0', FinancialStatus.confirmed, on: DateTime(2026, 10, 1)),
      ],
      farmNames: const <String, String>{'f1': 'Ferme A'},
    );

    test('une ligne d’en-tête, puis une par écriture non brouillon', () {
      expect(rows.first.first, 'Type');
      expect(rows, hasLength(1 + 4));
      expect(rows.any((r) => r.contains('FA-s2')), isFalse);
    });

    test('l’écriture annulée reste, marquée', () {
      final annulee = rows.firstWhere((r) => r.contains('FA-s3'));
      expect(annulee, contains(FinancialStatus.cancelled.labelIn(l)));
    });

    test('du plus ancien au plus récent', () {
      expect(rows.skip(1).map((r) => r[1]).toList(), <String>[
        '02/11/2026',
        '03/11/2026',
        '05/11/2026',
        '05/11/2026',
      ]);
    });

    test('un encaissement nomme le client de sa vente plus ancienne', () {
      final encaissement = rows.firstWhere((r) => r.first == l.expKindPayment);
      expect(encaissement, containsAll(<String>['Boutique Kaba', 'Ferme A']));
      expect(encaissement.last, PaymentMethod.orangeMoney.labelIn(l));
    });

    test('la vente ancienne n’est pas une ligne de la période', () {
      expect(rows.where((r) => r.first == l.expKindSale), hasLength(2));
    });
  });

  group('bilan mensuel', () {
    ReportDocument bilan({required bool closed}) => monthlyReport(
      l: l,
      issuer: issuer,
      farmName: 'Ferme A',
      monthLabel: 'novembre 2026',
      monthKey: '2026-11',
      dateLine: 'Le 06/12/2026',
      closed: closed,
      finance: <FinanceMetrics>[
        FinanceMetrics(
          period: PeriodBounds(
            start: DateTime(2026, 11),
            end: DateTime(2026, 11, 30),
          ),
          currency: 'GNF',
          expenses: 500000,
          sales: 800000,
          collected: 600000,
          margin: 300000,
        ),
      ],
      costs: const <ProductionCostMetrics>[],
      expenses: const <Expense>[],
      amount: amount,
      trays: (t) => '$t',
    );

    test('un mois ouvert est dit provisoire, un mois clos ne l’est pas', () {
      expect(bilan(closed: false).notice, l.expProvisional);
      expect(bilan(closed: true).notice, isNull);
    });

    test('reprend ventes, charges et marge', () {
      final facts = (bilan(closed: true).sections.first as ReportFacts).facts;
      expect(facts, contains((l.finSales, '800000 GNF')));
      expect(facts, contains((l.finCharges, '500000 GNF')));
      expect(facts, contains((l.finMargin, '300000 GNF')));
      expect(facts, contains((l.finCostPerTray, l.expNotAvailable)));
    });

    test('le fichier porte la ferme et le mois', () {
      expect(bilan(closed: true).fileName, 'bilan-ferme-a-2026-11.pdf');
    });

    test('se rend en PDF', () async {
      final bytes = await buildReportPdf(bilan(closed: false));
      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    });
  });

  group('relevé de compte', () {
    final releve = customerStatement(
      l: l,
      issuer: issuer,
      customerName: 'Aïssatou Condé',
      customerPhone: '+224622000000',
      lines: <StatementLine>[
        (
          occurredOn: DateTime(2026, 11, 20),
          farmName: 'Ferme B',
          total: 40000,
          paid: 0,
          currency: 'GNF',
        ),
        (
          occurredOn: DateTime(2026, 10, 5),
          farmName: 'Ferme A',
          total: 300000,
          paid: 200000,
          currency: 'GNF',
        ),
      ],
      dateLine: 'Au 06/12/2026',
      dayKey: '2026-12-06',
      day: (d) => '${d.day}/${d.month}',
      amount: amount,
    );

    test('les ventes de la plus ancienne, et le total dû', () {
      final table = releve.sections.single as ReportTable;
      expect(table.rows.first.first, '5/10');
      expect(table.rows.first.last, '100000 GNF');
      expect(table.total!.last, '140000 GNF');
    });

    test('le nom de fichier se passe des accents', () {
      expect(releve.fileName, 'releve-aissatou-conde-2026-12-06.pdf');
    });

    test('se rend en PDF', () async {
      final bytes = await buildReportPdf(releve);
      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    });
  });
}
