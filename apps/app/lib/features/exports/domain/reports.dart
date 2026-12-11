import '../../../l10n/generated/app_localizations.dart';
import '../../contacts/domain/contact.dart' show foldForSearch;
import '../../documents/domain/legal_identity.dart';
import '../../finance/domain/finance.dart';
import '../../insights/domain/period_metrics.dart';
import '../../livestock/domain/livestock_category.dart';
import 'report_document.dart';

typedef AmountFormat = String Function(double amount, String currency);

/// Le bilan d'un mois (ADR-051), avec les chiffres de l'écran Bilan.
///
/// Les totaux viennent de PostgreSQL (ADR-010). Seul le détail par poste se
/// somme ici, sur les dépenses confirmées, comme à l'écran.
ReportDocument monthlyReport({
  required AppLocalizations l,
  required LegalIdentity issuer,
  required String farmName,
  required String monthLabel,
  required String monthKey,
  required String dateLine,
  required bool closed,
  required List<FinanceMetrics> finance,
  required List<ProductionCostMetrics> costs,
  required List<Expense> expenses,
  required AmountFormat amount,
  required String Function(double) trays,
}) {
  final counted = expenses.where((e) => e.status.countsInTotals).toList();
  final sections = <ReportSection>[];

  for (final row in finance) {
    final cost = costs.where((c) => c.currency == row.currency).firstOrNull;
    sections.add(
      ReportFacts(
        finance.length > 1
            ? '${l.expMonthFigures} (${row.currency})'
            : l.expMonthFigures,
        <(String, String)>[
          (l.finSales, amount(row.sales, row.currency)),
          (l.finCharges, amount(row.sales - row.margin, row.currency)),
          (l.finMargin, amount(row.margin, row.currency)),
          (l.finCollected, amount(row.collected, row.currency)),
          (
            l.finCostPerTray,
            cost?.costPerTray == null
                ? l.expNotAvailable
                : amount(cost!.costPerTray!, row.currency),
          ),
          (
            l.finTraysProduced,
            cost == null ? l.expNotAvailable : trays(cost.traysProduced),
          ),
        ],
      ),
    );
  }

  if (counted.isNotEmpty) {
    final currency = counted.first.currency;
    final byCategory = <ExpenseCategory, double>{};
    for (final e in counted) {
      byCategory.update(
        e.category,
        (t) => t + e.amount,
        ifAbsent: () => e.amount,
      );
    }
    final ordered = byCategory.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final total = counted.fold<double>(0, (t, e) => t + e.amount);

    sections.add(
      ReportTable(
        l.finExpensesByItem,
        headers: <String>[l.expColCategory, l.expColAmount],
        rows: <List<String>>[
          for (final entry in ordered)
            <String>[entry.key.labelIn(l), amount(entry.value, currency)],
        ],
        total: <String>[l.expTotal, amount(total, currency)],
      ),
    );

    if (counted.any((e) => e.livestockCategory != null)) {
      double sumOf(LivestockCategory? c) => counted
          .where((e) => e.livestockCategory == c)
          .fold(0, (t, e) => t + e.amount);
      sections.add(
        ReportFacts(l.finExpensesByAttachment, <(String, String)>[
          (
            LivestockCategory.layer.labelIn(l),
            amount(sumOf(LivestockCategory.layer), currency),
          ),
          (
            LivestockCategory.chick.labelIn(l),
            amount(sumOf(LivestockCategory.chick), currency),
          ),
          (l.finShared, amount(sumOf(null), currency)),
        ]),
      );
    }
  }

  return ReportDocument(
    issuer: issuer,
    heading: l.expMonthlyReportHeading,
    dateLine: dateLine,
    title: '$farmName, $monthLabel',
    notice: closed ? null : l.expProvisional,
    sections: sections,
    fileName: '${l.expMonthlyReportFile}-${slug(farmName)}-$monthKey.pdf',
  );
}

/// Une vente du client qui n'est pas soldée, pour le relevé.
typedef StatementLine = ({
  DateTime occurredOn,
  String farmName,
  double total,
  double paid,
  String currency,
});

/// Le relevé de compte d'un client (ADR-051) : ventes non soldées, réglé,
/// reste dû, puis le total à la date du relevé.
ReportDocument customerStatement({
  required AppLocalizations l,
  required LegalIdentity issuer,
  required String customerName,
  required String? customerPhone,
  required List<StatementLine> lines,
  required String dateLine,
  required String dayKey,
  required String Function(DateTime) day,
  required AmountFormat amount,
}) {
  final ordered = <StatementLine>[...lines]
    ..sort((a, b) => a.occurredOn.compareTo(b.occurredOn));
  final currency = ordered.isEmpty ? '' : ordered.first.currency;
  double sum(double Function(StatementLine) f) =>
      ordered.fold(0, (t, line) => t + f(line));

  return ReportDocument(
    issuer: issuer,
    heading: l.expStatementHeading,
    dateLine: dateLine,
    title: customerPhone == null
        ? customerName
        : '$customerName, $customerPhone',
    sections: <ReportSection>[
      ReportTable(
        l.expStatementSales,
        headers: <String>[
          l.expColDate,
          l.expColFarm,
          l.expColAmount,
          l.finPaid,
          l.finRemaining,
        ],
        rows: <List<String>>[
          for (final line in ordered)
            <String>[
              day(line.occurredOn),
              line.farmName,
              amount(line.total, line.currency),
              amount(line.paid, line.currency),
              amount(line.total - line.paid, line.currency),
            ],
        ],
        total: <String>[
          l.expTotal,
          '',
          amount(sum((x) => x.total), currency),
          amount(sum((x) => x.paid), currency),
          amount(sum((x) => x.total - x.paid), currency),
        ],
      ),
    ],
    fileName: '${l.expStatementFile}-${slug(customerName)}-$dayKey.pdf',
  );
}

/// Un nom de fichier sans accents ni espaces : « Boutique Kaba » donne
/// « boutique-kaba ».
String slug(String value) {
  final folded = foldForSearch(value).replaceAll(RegExp('[^a-z0-9]+'), '-');
  final trimmed = folded.replaceAll(RegExp(r'^-+|-+$'), '');
  return trimmed.isEmpty ? 'wousson' : trimmed;
}
