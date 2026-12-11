import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/models/measurement_unit.dart';
import '../../finance/domain/finance.dart';
import 'csv_writer.dart';

/// Les écritures d'une période, une ligne chacune (ADR-051).
///
/// Les brouillons ne sont pas des écritures : ils restent dehors. Une
/// écriture annulée reste, marquée : sinon la numérotation des pièces
/// aurait un trou inexpliqué.
List<List<String>> ledgerRows({
  required AppLocalizations l,
  required List<Sale> sales,
  required List<Payment> payments,
  required List<Expense> expenses,
  required Map<String, String> farmNames,
  List<Sale> earlierSales = const <Sale>[],
}) {
  final salesById = <String, Sale>{
    for (final s in <Sale>[...earlierSales, ...sales]) s.id: s,
  };
  final rows = <({DateTime on, int order, List<String> cells})>[];

  for (final s in sales) {
    if (s.status == FinancialStatus.draft) continue;
    rows.add((
      on: s.occurredOn,
      order: 0,
      cells: <String>[
        l.expKindSale,
        CsvWriter.date(s.occurredOn),
        farmNames[s.farmId] ?? '',
        s.type.labelIn(l),
        s.notes ?? '',
        s.customerName ?? '',
        CsvWriter.quantity(s.quantity),
        MeasurementUnit.labelFor(s.unit, l),
        CsvWriter.amount(s.unitPrice, s.currency),
        CsvWriter.amount(s.totalAmount, s.currency),
        s.currency,
        s.status.labelIn(l),
        s.documentNumber ?? '',
        '',
      ],
    ));
  }

  for (final p in payments) {
    if (p.status == FinancialStatus.draft) continue;
    final sale = salesById[p.saleId];
    rows.add((
      on: p.paidOn,
      order: 1,
      cells: <String>[
        l.expKindPayment,
        CsvWriter.date(p.paidOn),
        sale == null ? '' : farmNames[sale.farmId] ?? '',
        sale?.type.labelIn(l) ?? '',
        p.externalReference ?? '',
        sale?.customerName ?? '',
        '',
        '',
        '',
        CsvWriter.amount(p.amount, p.currency),
        p.currency,
        p.status.labelIn(l),
        p.receiptNumber ?? '',
        p.method.labelIn(l),
      ],
    ));
  }

  for (final e in expenses) {
    if (e.status == FinancialStatus.draft) continue;
    rows.add((
      on: e.incurredOn,
      order: 2,
      cells: <String>[
        l.expKindExpense,
        CsvWriter.date(e.incurredOn),
        farmNames[e.farmId] ?? '',
        e.category.labelIn(l),
        e.description ?? '',
        e.supplier ?? '',
        e.purchaseQuantity == null
            ? ''
            : CsvWriter.quantity(e.purchaseQuantity!),
        e.packageUnit ?? '',
        '',
        CsvWriter.amount(e.amount, e.currency),
        e.currency,
        e.status.labelIn(l),
        '',
        '',
      ],
    ));
  }

  rows.sort((a, b) {
    final byDate = a.on.compareTo(b.on);
    return byDate != 0 ? byDate : a.order.compareTo(b.order);
  });

  return <List<String>>[
    <String>[
      l.expColType,
      l.expColDate,
      l.expColFarm,
      l.expColCategory,
      l.expColDescription,
      l.expColParty,
      l.expColQuantity,
      l.expColUnit,
      l.expColUnitPrice,
      l.expColAmount,
      l.expColCurrency,
      l.expColStatus,
      l.expColDocument,
      l.expColMethod,
    ],
    for (final r in rows) r.cells,
  ];
}
