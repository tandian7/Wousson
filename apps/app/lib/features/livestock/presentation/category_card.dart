import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/permissions/permissions.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_card.dart';
import '../../../shared/widgets/wousson_loader.dart';
import '../../insights/domain/period.dart';
import '../../insights/presentation/insights_providers.dart';
import '../../insights/presentation/metric_widgets.dart';
import '../domain/farm_population.dart';
import '../domain/livestock_category.dart';
import 'laying_start_sheet.dart';

/// Une categorie du cheptel : combien, quel age, combien sont morts ce mois.
///
/// UNE CARTE PAR CATEGORIE, PAS UN SELECTEUR. L'eleveur veut ses deux
/// chiffres d'un coup d'oeil, pas basculer entre deux vues (ADR-021).
///
/// LA MORTALITE EST CELLE DE LA CATEGORIE. Melanger poussins et pondeuses
/// noierait la mortalite des premieres semaines, la plus forte, dans un
/// effectif de pondeuses qui ne meurt presque pas. Elle se rapporte a
/// l'effectif de debut de mois plus les entrees : c'est PostgreSQL qui la
/// calcule (`livestock_by_period`).
///
/// LE MOIS EN COURS, ET NON LA MAILLE CHOISIE AILLEURS. La carte repond a
/// « ou en est la ferme », pas « compare-moi deux periodes » : le selecteur
/// de maille vit sur Finances et Production.
class CategoryCard extends ConsumerWidget {
  const CategoryCard({
    required this.farmId,
    required this.category,
    required this.population,
    this.withActions = true,
    super.key,
  });

  final String farmId;
  final LivestockCategory category;
  final FarmPopulation population;

  /// L'ecran Mortalites montre la carte pour lire, pas pour agir.
  final bool withActions;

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

    final canStartLaying =
        withActions &&
        category == LivestockCategory.chick &&
        count > 0 &&
        ref.watch(accessProvider).can(Permissions.livestockLayingStartCreate);

    return WoussonCard(
      title: category.label,
      // L'age n'est pas decoratif : un taux de ponte ne s'interprete qu'a
      // un age donne, et une bande de poussins se met en ponte a un age.
      subtitle: age == null ? null : '$age semaines',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text(
                '$count',
                style: theme.textTheme.displaySmall?.copyWith(
                  color: WoussonColors.bluePrimary,
                ),
              ),
              const SizedBox(width: WoussonSpacing.sm),
              Padding(
                padding: const EdgeInsets.only(bottom: WoussonSpacing.sm),
                child: Text(
                  switch ((category, count <= 1)) {
                    (LivestockCategory.chick, true) => 'poussin présent',
                    (LivestockCategory.chick, false) => 'poussins présents',
                    (LivestockCategory.layer, true) => 'pondeuse présente',
                    (LivestockCategory.layer, false) => 'pondeuses présentes',
                  },
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: WoussonColors.blueLight,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: WoussonSpacing.md),
          metrics.when(
            loading: () => const WoussonLoader.inline(),
            error: (error, _) => Text(
              'Le taux de mortalité n’a pas pu être lu.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: WoussonColors.blueLight,
              ),
            ),
            data: (rows) {
              // La periode COURANTE, donc la derniere de la serie.
              final latest = rows.isEmpty ? null : rows.last;

              return MetricGrid(
                tiles: <Widget>[
                  MetricTile(
                    label: 'Mortalité ce mois-ci',
                    // Le tiret n'est pas un zero : « aucune mortalite » et
                    // « effectif inconnu » appellent des reactions opposees.
                    value: latest?.mortalityRatePercent?.toStringAsFixed(2),
                    unit: '%',
                    tone: WoussonColors.redAccent,
                  ),
                  MetricTile(
                    label: 'Morts ce mois-ci',
                    value: latest == null ? null : '${latest.mortalities}',
                    tone: WoussonColors.redAccent,
                  ),
                ],
              );
            },
          ),
          if (canStartLaying) ...<Widget>[
            const SizedBox(height: WoussonSpacing.md),
            WoussonButton.secondary(
              label: 'Mettre en ponte',
              icon: Icons.egg_outlined,
              expanded: true,
              onPressed: () => _openLayingStart(context),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _openLayingStart(BuildContext context) async {
    final message = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => LayingStartSheet(farmId: farmId),
    );
    if (message == null || !context.mounted) return;

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}
