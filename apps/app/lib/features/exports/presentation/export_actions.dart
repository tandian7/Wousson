import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:printing/printing.dart';

import '../../../app/providers.dart';
import '../../../core/errors/user_message.dart';
import '../../../core/i18n/l10n.dart';
import '../../../core/permissions/permissions.dart';
import '../../../shared/utils/french_number.dart' show formatTrays;
import '../../documents/presentation/document_providers.dart';
import '../../finance/presentation/finance_providers.dart';
import '../../insights/domain/period.dart';
import '../../insights/presentation/insights_providers.dart';
import '../../insights/presentation/metric_widgets.dart' show formatAmount;
import '../application/report_pdf.dart';
import '../domain/csv_writer.dart';
import '../domain/ledger_export.dart';
import '../domain/reports.dart';
import 'share_csv.dart';

enum _MonthExport { report, monthCsv, yearCsv }

/// « Exporter » sur l'écran Bilan : le bilan du mois en PDF, les écritures
/// du mois ou de l'année en CSV (ADR-051). Responsable seul.
class MonthExportMenu extends ConsumerStatefulWidget {
  const MonthExportMenu({required this.farmId, required this.month, super.key});

  final String farmId;
  final DateTime month;

  @override
  ConsumerState<MonthExportMenu> createState() => _MonthExportMenuState();
}

class _MonthExportMenuState extends ConsumerState<MonthExportMenu> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    if (!ref.watch(accessProvider).can(Permissions.exportsCreate)) {
      return const SizedBox.shrink();
    }
    if (_busy) {
      return const Padding(
        padding: EdgeInsets.all(12),
        child: SizedBox(
          width: 16,
          height: 16,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }
    final year = widget.month.year;
    return PopupMenuButton<_MonthExport>(
      tooltip: l.expExport,
      icon: const Icon(Icons.ios_share_outlined),
      onSelected: _export,
      itemBuilder: (context) => <PopupMenuEntry<_MonthExport>>[
        PopupMenuItem(
          value: _MonthExport.report,
          child: Text(l.expMonthlyReportPdf),
        ),
        PopupMenuItem(value: _MonthExport.monthCsv, child: Text(l.expMonthCsv)),
        PopupMenuItem(
          value: _MonthExport.yearCsv,
          child: Text(l.expYearCsv(year)),
        ),
      ],
    );
  }

  Future<void> _export(_MonthExport what) async {
    final l = context.l10n;
    setState(() => _busy = true);
    try {
      switch (what) {
        case _MonthExport.report:
          await _report();
        case _MonthExport.monthCsv:
          final m = widget.month;
          await _csv(
            DateTime(m.year, m.month),
            DateTime(m.year, m.month + 1, 0),
            DateFormat('yyyy-MM').format(m),
          );
        case _MonthExport.yearCsv:
          final y = widget.month.year;
          await _csv(DateTime(y), DateTime(y, 12, 31), '$y');
      }
    } on Object catch (error) {
      _say(describeFailure(error, action: l.expFailed).message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _report() async {
    final l = context.l10n;
    final m = widget.month;
    final insights = InsightsQuery(
      widget.farmId,
      PeriodWindow(
        grain: PeriodGrain.month,
        from: DateTime(m.year, m.month),
        to: DateTime(m.year, m.month + 1, 0),
      ),
    );

    final issuer = await ref.read(legalIdentityProvider.future);
    if (issuer == null) {
      _say(l.docNoIssuer);
      return;
    }
    final farmName = await ref.read(
      documentFarmNameProvider(widget.farmId).future,
    );
    final finance = await ref.read(financeMetricsProvider(insights).future);
    final costs = await ref.read(productionCostProvider(insights).future);
    final expenses = await ref.read(
      monthExpensesProvider(MonthQuery(widget.farmId, m)).future,
    );
    final calendar = await ref.read(
      periodClosuresProvider(widget.farmId).future,
    );

    final report = monthlyReport(
      l: l,
      issuer: issuer,
      farmName: farmName,
      monthLabel: DateFormat.yMMMM(l.localeName).format(m),
      monthKey: DateFormat('yyyy-MM').format(m),
      dateLine: l.docDateOn(
        DateFormat.yMd(l.localeName).format(DateTime.now()),
      ),
      closed: calendar.isClosed(m),
      finance: finance,
      costs: costs,
      expenses: expenses,
      amount: formatAmount,
      trays: formatTrays,
    );
    await Printing.sharePdf(
      bytes: await buildReportPdf(report),
      filename: report.fileName,
    );
  }

  Future<void> _csv(DateTime from, DateTime to, String key) async {
    final l = context.l10n;
    final ledger = await ref.read(exportsRepositoryProvider).ledger(from, to);
    final farms = await ref.read(accessibleFarmsProvider.future);
    final rows = ledgerRows(
      l: l,
      sales: ledger.sales,
      payments: ledger.payments,
      expenses: ledger.expenses,
      earlierSales: ledger.earlierSales,
      farmNames: <String, String>{for (final f in farms) f.id: f.name},
    );
    await shareCsv(CsvWriter.encode(rows), '${l.expLedgerFile}-$key.csv');
  }

  void _say(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 6)),
    );
  }
}

/// « Relevé de compte » sur la fiche d'un client qui doit (ADR-051).
class StatementButton extends ConsumerStatefulWidget {
  const StatementButton({
    required this.contactId,
    required this.customerName,
    this.customerPhone,
    super.key,
  });

  final String contactId;
  final String customerName;
  final String? customerPhone;

  @override
  ConsumerState<StatementButton> createState() => _StatementButtonState();
}

class _StatementButtonState extends ConsumerState<StatementButton> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    if (!ref.watch(accessProvider).can(Permissions.exportsCreate)) {
      return const SizedBox.shrink();
    }
    return TextButton.icon(
      onPressed: _busy ? null : _emit,
      icon: const Icon(Icons.description_outlined, size: 18),
      label: Text(_busy ? l.docPreparing : l.expStatement),
    );
  }

  Future<void> _emit() async {
    final l = context.l10n;
    setState(() => _busy = true);
    try {
      final issuer = await ref.read(legalIdentityProvider.future);
      if (issuer == null) {
        _say(l.docNoIssuer);
        return;
      }
      final rows = await ref
          .read(exportsRepositoryProvider)
          .unpaidSales(widget.contactId);
      final farms = await ref.read(accessibleFarmsProvider.future);
      final names = <String, String>{for (final f in farms) f.id: f.name};
      final day = DateFormat.yMd(l.localeName).format;
      final now = DateTime.now();

      final report = customerStatement(
        l: l,
        issuer: issuer,
        customerName: widget.customerName,
        customerPhone: widget.customerPhone,
        lines: <StatementLine>[
          for (final r in rows)
            (
              occurredOn: DateTime.parse(r['occurred_on'] as String),
              farmName: names[r['farm_id']] ?? '',
              total: (r['total_amount'] as num).toDouble(),
              paid: (r['paid_amount'] as num).toDouble(),
              currency: r['currency'] as String,
            ),
        ],
        dateLine: l.expStatementAsOf(day(now)),
        dayKey: DateFormat('yyyy-MM-dd').format(now),
        day: day,
        amount: formatAmount,
      );
      await Printing.sharePdf(
        bytes: await buildReportPdf(report),
        filename: report.fileName,
      );
    } on Object catch (error) {
      _say(describeFailure(error, action: l.expFailed).message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _say(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 6)),
    );
  }
}
