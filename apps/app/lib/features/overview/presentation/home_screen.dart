import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/i18n/l10n.dart';
import '../../../shared/utils/french_number.dart';
import '../../../shared/widgets/wousson_card.dart';
import '../../../shared/widgets/wousson_loader.dart';
import '../../farms/presentation/current_farm_guard.dart';
import '../../finance/presentation/finance_indicators.dart';
import '../../finance/presentation/finance_providers.dart';
import '../../insights/domain/period.dart';
import '../../insights/presentation/insights_providers.dart';
import '../../insights/presentation/metric_widgets.dart';
import '../../livestock/presentation/livestock_providers.dart';
import '../../notifications/presentation/notifications_providers.dart';
import '../../production/presentation/collection_providers.dart';

/// Accueil du responsable : est-ce que tout va bien ? (ADR-032)
///
/// Chaque chiffre vient d'une fonction d'agregat existante et ouvre son
/// detail. Une source qui echoue le dit sur sa carte, sans vider les
/// autres : un zero a la place d'une lecture ratee serait un faux chiffre.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return CurrentFarmGuard(
      builder: (context, farmId) => _HomeBody(farmId: farmId),
    );
  }
}

/// Les sept derniers jours : le dernier jour collecte, et sa tendance.
InsightsQuery _week(String farmId) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  return InsightsQuery(
    farmId,
    PeriodWindow(
      grain: PeriodGrain.day,
      from: PeriodGrain.day.shift(today, -6),
      to: today,
    ),
  );
}

class _HomeBody extends ConsumerWidget {
  const _HomeBody({required this.farmId});

  final String farmId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return RefreshIndicator(
      onRefresh: () async {
        ref
          ..invalidate(productionMetricsProvider(_week(farmId)))
          ..invalidate(todayCollectionProvider(farmId))
          ..invalidate(farmPopulationProvider(farmId))
          ..invalidate(
            financeMetricsProvider(FinanceIndicators.queryFor(farmId)),
          )
          ..invalidate(
            productionCostProvider(FinanceIndicators.queryFor(farmId)),
          )
          ..invalidate(receivablesProvider(farmId))
          ..invalidate(notificationsProvider);
        await ref.read(productionMetricsProvider(_week(farmId)).future);
      },
      child: ListView(
        padding: const EdgeInsets.all(WoussonSpacing.lg),
        children: <Widget>[
          _LayingHero(farmId: farmId),
          const SizedBox(height: WoussonSpacing.md),
          _Figures(farmId: farmId),
          const SizedBox(height: WoussonSpacing.lg),
          Text(
            context.l10n.homeMoneyThisMonth,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: WoussonSpacing.sm),
          FinanceIndicators(farmId: farmId),
          const SizedBox(height: WoussonSpacing.md),
          const _ToWatch(),
        ],
      ),
    );
  }
}

/// Le taux de ponte du dernier jour collecte, et les sept jours qui y
/// menent.
///
/// LE DERNIER JOUR COLLECTE, PAS AUJOURD'HUI. Le matin, la collecte du jour
/// n'est pas encore faite : afficher « non calcule » jusqu'au soir
/// cacherait le chiffre d'hier, qui est celui qu'on veut lire.
class _LayingHero extends ConsumerWidget {
  const _LayingHero({required this.farmId});

  final String farmId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final week = ref.watch(productionMetricsProvider(_week(farmId)));
    final layers = ref.watch(farmPopulationProvider(farmId)).value?.layers;

    final caption = theme.textTheme.bodySmall?.copyWith(
      color: WoussonColors.neutralInk,
    );

    return WoussonCard(
      selected: true,
      onTap: () => context.go('/production'),
      padding: const EdgeInsets.all(WoussonSpacing.lg),
      child: week.when(
        loading: () => const WoussonLoader.inline(),
        error: (_, _) => Text(
          context.l10n.homeUnreadable,
          style: caption?.copyWith(color: WoussonColors.redAccent),
        ),
        data: (rows) {
          final collected = rows.where((row) => row.collectionDays > 0);
          if (collected.isEmpty) {
            return Text(context.l10n.homeNoLayingYet, style: caption);
          }

          final last = collected.last;
          final isToday = identical(last, rows.last);
          final day = isToday
              ? context.l10n.periodToday.toLowerCase()
              : shortPeriodLabel(last.period, PeriodGrain.day);
          final rate = last.layingRatePercent;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                context.l10n.homeLayingRateOn(day),
                style: theme.textTheme.titleSmall?.copyWith(
                  color: WoussonColors.neutralInk,
                ),
              ),
              const SizedBox(height: WoussonSpacing.xs),
              Text(
                rate == null
                    ? context.l10n.metricNotComputed
                    : '${formatDecimal(rate, 1)} %',
                style: theme.textTheme.displaySmall?.copyWith(
                  color: WoussonColors.bluePrimary,
                ),
              ),
              if (isToday && layers != null) ...<Widget>[
                const SizedBox(height: WoussonSpacing.xs),
                Text(
                  context.l10n.homeLayingDetail(
                    formatInteger(last.totalEggs),
                    formatInteger(layers),
                  ),
                  style: caption,
                ),
              ],
              const SizedBox(height: WoussonSpacing.md),
              // Les jours sans collecte restent a zero : un trou dans la
              // semaine doit se voir.
              PeriodBars(
                height: 56,
                values: rows.map((row) => row.layingRatePercent ?? 0).toList(),
                labels: rows
                    .map((row) => shortPeriodLabel(row.period, PeriodGrain.day))
                    .toList(),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Les œufs du jour et le cheptel, cote a cote.
class _Figures extends ConsumerWidget {
  const _Figures({required this.farmId});

  final String farmId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final today = ref.watch(todayCollectionProvider(farmId));
    final population = ref.watch(farmPopulationProvider(farmId));

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Expanded(
            child: _Tile(
              label: l.homeEggsToday,
              onTap: () => context.go('/production'),
              value: today.whenData(
                (collection) => collection == null
                    ? (value: null, caption: l.homeCollectionMissing)
                    : (
                        value: formatInteger(collection.totalEggs),
                        caption: l.homeTraysAndUnits(
                          formatInteger(collection.trays),
                          formatInteger(collection.units),
                        ),
                      ),
              ),
            ),
          ),
          const SizedBox(width: WoussonSpacing.md),
          Expanded(
            child: _Tile(
              label: l.navLivestock,
              onTap: () => context.go('/livestock'),
              value: population.whenData(
                (p) => (
                  value: formatInteger(p.layers + p.chicks),
                  caption: l.homeLayersAndChicks(
                    formatInteger(p.layers),
                    formatInteger(p.chicks),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

typedef _TileValue = ({String? value, String caption});

/// Un chiffre, sa ligne d'explication, et la porte vers son detail.
class _Tile extends StatelessWidget {
  const _Tile({required this.label, required this.value, required this.onTap});

  final String label;
  final AsyncValue<_TileValue> value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final secondary = theme.textTheme.bodySmall?.copyWith(
      color: WoussonColors.blueLight,
    );

    return WoussonCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: WoussonColors.blueLight,
            ),
          ),
          const SizedBox(height: WoussonSpacing.xs),
          value.when(
            loading: () => const WoussonLoader.inline(),
            error: (_, _) => Text(
              context.l10n.homeUnreadable,
              style: secondary?.copyWith(color: WoussonColors.redAccent),
            ),
            data: (data) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                // Un montant retrecit plutot que de se couper : une ellipse
                // ferait lire un autre chiffre.
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    data.value ?? context.l10n.metricNotComputed,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: data.value == null
                          ? WoussonColors.blueLight
                          : WoussonColors.bluePrimary,
                    ),
                  ),
                ),
                const SizedBox(height: WoussonSpacing.xs),
                Text(data.caption, style: secondary),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Les alertes non lues, trois au plus. La cloche garde la liste entiere.
class _ToWatch extends ConsumerWidget {
  const _ToWatch();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final notifications = ref.watch(notificationsProvider);

    return WoussonCard(
      title: context.l10n.homeToWatch,
      trailing: TextButton(
        onPressed: () => context.go('/notifications'),
        child: Text(context.l10n.homeSeeAlerts),
      ),
      child: notifications.when(
        loading: () => const WoussonLoader.inline(),
        error: (_, _) => Text(
          context.l10n.homeUnreadable,
          style: theme.textTheme.bodySmall?.copyWith(
            color: WoussonColors.redAccent,
          ),
        ),
        data: (all) {
          final unread = all.where((n) => n.isUnread).take(3).toList();
          if (unread.isEmpty) {
            return Text(
              context.l10n.homeNothingToWatch,
              style: theme.textTheme.bodySmall?.copyWith(
                color: WoussonColors.blueLight,
              ),
            );
          }
          return Column(
            children: <Widget>[
              for (final notification in unread)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    notification.kind.icon,
                    color: WoussonColors.redAccent,
                  ),
                  title: Text(
                    notification.title,
                    style: theme.textTheme.titleSmall,
                  ),
                  subtitle: Text(
                    notification.body,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onTap: () => context.go('/notifications'),
                ),
            ],
          );
        },
      ),
    );
  }
}
