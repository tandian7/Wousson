import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/i18n/l10n.dart';
import '../../../shared/utils/french_number.dart';
import '../../../shared/widgets/wousson_card.dart';
import '../../../shared/widgets/wousson_loader.dart';
import '../../insights/domain/period.dart';
import '../../insights/presentation/insights_providers.dart';
import '../../insights/presentation/metric_widgets.dart';
import '../domain/farm_population.dart';
import '../domain/livestock_category.dart';

/// Effectif, age et mortalite du mois d'une categorie.
///
/// La mortalite est celle de la categorie : melangee, celle des poussins se
/// noierait dans des pondeuses qui ne meurent presque pas.
class CategoryCard extends ConsumerWidget {
  const CategoryCard({
    required this.farmId,
    required this.category,
    required this.population,
    super.key,
  });

  final String farmId;
  final LivestockCategory category;
  final FarmPopulation population;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final count = population.countOf(category);
    final now = DateTime.now();
    final age = switch (category) {
      LivestockCategory.layer => population.ageInWeeksAt(now),
      LivestockCategory.chick => population.chickAgeInWeeksAt(now),
    };

    final query = InsightsQuery(
      farmId,
      PeriodWindow.recent(PeriodGrain.month),
      category: category,
    );
    final metrics = ref.watch(livestockMetricsProvider(query));

    return WoussonCard(
      title: category.labelIn(context.l10n),
      subtitle: age == null ? null : context.l10n.lsAgeWeeks(age),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text(
                formatInteger(count),
                style: theme.textTheme.displaySmall?.copyWith(
                  color: WoussonColors.bluePrimary,
                ),
              ),
              const SizedBox(width: WoussonSpacing.sm),
              Padding(
                padding: const EdgeInsets.only(bottom: WoussonSpacing.sm),
                child: Text(
                  switch ((category, count <= 1)) {
                    (LivestockCategory.chick, true) =>
                      context.l10n.lsChickPresentOne,
                    (LivestockCategory.chick, false) =>
                      context.l10n.lsChickPresentMany,
                    (LivestockCategory.layer, true) =>
                      context.l10n.lsLayerPresentOne,
                    (LivestockCategory.layer, false) =>
                      context.l10n.lsLayerPresentMany,
                  },
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: WoussonColors.textMuted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: WoussonSpacing.md),
          metrics.when(
            loading: () => const WoussonLoader.inline(),
            error: (error, _) => Text(
              context.l10n.lsMortalityRateUnreadable,
              style: theme.textTheme.bodySmall?.copyWith(
                color: WoussonColors.textMuted,
              ),
            ),
            data: (rows) {
              // Le mois en cours est le dernier de la serie.
              final latest = rows.isEmpty ? null : rows.last;

              return MetricGrid(
                tiles: <Widget>[
                  MetricTile(
                    label: context.l10n.lsMortalityThisMonth,
                    // Un tiret, pas un zero, quand l'effectif est inconnu.
                    value: latest?.mortalityRatePercent == null
                        ? null
                        : formatDecimal(latest!.mortalityRatePercent!, 2),
                    unit: '%',
                    tone: WoussonColors.redAccent,
                  ),
                  MetricTile(
                    label: context.l10n.lsDeathsThisMonth,
                    value: latest == null
                        ? null
                        : formatInteger(latest.mortalities),
                    tone: WoussonColors.redAccent,
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
