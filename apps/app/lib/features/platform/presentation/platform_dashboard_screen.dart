import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/i18n/l10n.dart';
import '../../../shared/utils/french_number.dart';
import '../../../shared/widgets/wousson_card.dart';
import '../../../shared/widgets/wousson_error_state.dart';
import '../../../shared/widgets/wousson_list_row.dart';
import '../../../shared/widgets/wousson_loader.dart';
import '../../insights/presentation/metric_widgets.dart';
import '../domain/platform_dashboard.dart';
import 'organizations_screen.dart' show platformRepositoryProvider;

final platformDashboardProvider = FutureProvider<PlatformDashboard?>((
  ref,
) async {
  final context = await ref.watch(userContextProvider.future);
  if (!context.isPlatformAdmin) return null;
  return ref.watch(platformRepositoryProvider).dashboard();
});

/// Tableau de bord de l'équipe Wousson (ADR-040).
///
/// Tout vient d'un seul appel à `platform_dashboard()`. L'écran n'additionne
/// rien : un total recalculé ici pourrait contredire celui du serveur.
class PlatformDashboardScreen extends ConsumerWidget {
  const PlatformDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashboard = ref.watch(platformDashboardProvider);

    return dashboard.when(
      loading: () => WoussonLoader(message: context.l10n.dashLoading),
      error: (error, _) => WoussonErrorState(
        title: context.l10n.dashUnavailableTitle,
        description: context.l10n.platListUnavailable,
        details: '$error',
        onRetry: () => ref.invalidate(platformDashboardProvider),
      ),
      data: (data) {
        if (data == null) return const SizedBox.shrink();

        return RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(platformDashboardProvider);
            await ref.read(platformDashboardProvider.future);
          },
          child: ListView(
            padding: const EdgeInsets.all(WoussonSpacing.lg),
            children: <Widget>[
              _CustomersCard(data.customers),
              const SizedBox(height: WoussonSpacing.lg),
              _SubscriptionsCard(data.subscriptions),
              const SizedBox(height: WoussonSpacing.lg),
              if (data.revenue.isEmpty)
                WoussonCard(
                  title: context.l10n.dashRevenueTitle,
                  child: _Note(context.l10n.dashNoRevenue),
                )
              else
                for (final line in data.revenue) ...<Widget>[
                  _RevenueCard(revenue: line, months: data.months),
                  if (line != data.revenue.last)
                    const SizedBox(height: WoussonSpacing.lg),
                ],
              if (data.refunds > 0) ...<Widget>[
                const SizedBox(height: WoussonSpacing.sm),
                _Note(context.l10n.dashRefunds(data.refunds)),
              ],
              const SizedBox(height: WoussonSpacing.lg),
              WoussonCard(
                title: context.l10n.dashSignups,
                child: PeriodBars(
                  values: <double>[
                    for (final month in data.months) month.signups.toDouble(),
                  ],
                  labels: _monthLabels(context, data.months),
                ),
              ),
              const SizedBox(height: WoussonSpacing.lg),
              _UsageCard(data.usage),
              if (data.recentPayments.isNotEmpty) ...<Widget>[
                const SizedBox(height: WoussonSpacing.lg),
                _RecentPaymentsCard(data.recentPayments),
              ],
            ],
          ),
        );
      },
    );
  }
}

List<String> _monthLabels(BuildContext context, List<DashboardMonth> months) {
  final format = DateFormat.MMM(
    Localizations.localeOf(context).toLanguageTag(),
  );
  return <String>[for (final month in months) format.format(month.month)];
}

class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: Theme.of(
        context,
      ).textTheme.bodySmall?.copyWith(color: WoussonColors.textMuted),
    );
  }
}

class _CustomersCard extends StatelessWidget {
  const _CustomersCard(this.counts);

  final CustomerCounts counts;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;

    return WoussonCard(
      title: l.dashCustomers,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          MetricGrid(
            tiles: <Widget>[
              _tile(l.dashCustomersTotal, counts.total),
              _tile(l.dashNew30d, counts.new30d),
              _tile(l.dashActivated, counts.activated),
              _tile(l.dashPaying, counts.paying),
              _tile(l.dashActive7d, counts.active7d),
              _tile(l.dashActive30d, counts.active30d),
              _tile(l.dashFarms, counts.farms),
              _tile(l.dashMembers, counts.members),
            ],
          ),
          const SizedBox(height: WoussonSpacing.md),
          _Note(
            '${l.dashPrevious30d(counts.newPrevious30d)} '
            '${l.dashCustomersNote}',
          ),
        ],
      ),
    );
  }
}

class _SubscriptionsCard extends StatelessWidget {
  const _SubscriptionsCard(this.counts);

  final SubscriptionCounts counts;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;

    return WoussonCard(
      title: l.dashSubscriptions,
      child: MetricGrid(
        tiles: <Widget>[
          _tile(l.dashTrialing, counts.trialing),
          _tile(l.dashSubActive, counts.active),
          _tile(
            l.dashPastDue,
            counts.pastDue,
            tone: counts.pastDue > 0 ? WoussonColors.redAccent : null,
          ),
          _tile(l.dashLocked, counts.locked),
          _tile(l.dashTrialsEnding, counts.trialsEnding7d),
          _tile(l.dashCancelling, counts.cancelling),
          if (counts.none > 0) _tile(l.dashNoSubscription, counts.none),
        ],
      ),
    );
  }
}

class _RevenueCard extends StatelessWidget {
  const _RevenueCard({required this.revenue, required this.months});

  final CurrencyRevenue revenue;
  final List<DashboardMonth> months;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final currency = revenue.currency;
    MetricTile amount(String label, double value) => MetricTile(
      label: label,
      value: formatAmountValue(value, currency),
      unit: currency,
    );

    return WoussonCard(
      title: l.dashRevenueIn(currency),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          MetricGrid(
            tiles: <Widget>[
              amount(l.dashMrr, revenue.mrr),
              amount(l.dashThisMonth, revenue.thisMonth),
              amount(l.dashLastMonth, revenue.lastMonth),
              amount(l.dashTotalCollected, revenue.total),
            ],
          ),
          const SizedBox(height: WoussonSpacing.md),
          _Note(l.dashPaymentsCount(revenue.payments)),
          const SizedBox(height: WoussonSpacing.md),
          PeriodBars(
            values: <double>[
              for (final month in months) month.revenue[currency] ?? 0,
            ],
            labels: _monthLabels(context, months),
          ),
        ],
      ),
    );
  }
}

class _UsageCard extends StatelessWidget {
  const _UsageCard(this.usage);

  final UsageCounts usage;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;

    return WoussonCard(
      title: l.dashUsage,
      subtitle: l.dashUsageNote,
      child: MetricGrid(
        tiles: <Widget>[
          _tile(l.dashCollections, usage.collections),
          _tile(l.dashLivestockEvents, usage.livestockEvents),
          _tile(l.dashInventoryMovements, usage.inventoryMovements),
          _tile(l.dashSales, usage.sales),
          _tile(l.dashExpenses, usage.expenses),
        ],
      ),
    );
  }
}

class _RecentPaymentsCard extends StatelessWidget {
  const _RecentPaymentsCard(this.payments);

  final List<RecentPayment> payments;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final format = DateFormat.yMMMd(
      Localizations.localeOf(context).toLanguageTag(),
    );

    return WoussonCard(
      title: context.l10n.dashRecentPayments,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (final payment in payments)
            WoussonListRow(
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          payment.organization,
                          style: theme.textTheme.bodyLarge,
                        ),
                        if (payment.settledAt != null)
                          _Note(format.format(payment.settledAt!.toLocal())),
                      ],
                    ),
                  ),
                  const SizedBox(width: WoussonSpacing.md),
                  Text(
                    formatAmount(payment.amount, payment.currency),
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: WoussonColors.bluePrimary,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

MetricTile _tile(String label, int value, {Color? tone}) =>
    MetricTile(label: label, value: formatInteger(value), tone: tone);
