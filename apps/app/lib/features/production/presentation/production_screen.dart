import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../shared/utils/french_number.dart';
import '../../../shared/widgets/wousson_card.dart';
import '../../../shared/widgets/wousson_error_state.dart';
import '../../../shared/widgets/wousson_loader.dart';
import '../../farms/presentation/current_farm_guard.dart';
import '../../insights/domain/period.dart';
import '../../insights/domain/period_metrics.dart';
import '../../insights/presentation/insights_providers.dart';
import '../../insights/presentation/metric_widgets.dart';
import '../../insights/presentation/period_selector.dart';
import 'collection_providers.dart';

/// Production d'oeufs : ce qui sort de la ferme, et ce qui reste a saisir.
///
/// AUCUNE SAISIE ICI. Le responsable lit la production, il ne la produit
/// pas : compter les oeufs est le geste du gestionnaire, et le partager rendait
/// indiscernable qui avait reellement compte. L'ecran a porte un bouton de
/// saisie un temps ; il a ete retire avec `production.create`.
///
/// La carte du jour reste, et c'est ce qui compte pour lui : elle dit si
/// la journee a ete comptee. Une journee vide n'est pas une journee sans
/// ponte, et c'est au responsable de le remarquer.
///
/// LES ALVEOLES SONT UN EQUIVALENT, pas un comptage. Trente oeufs font une
/// alveole (`CLAUDE.md`) : sur une periode, les oeufs a l'unite se
/// completent en alveoles, et « 61,4 » est donc la bonne reponse a
/// « combien d'alveoles ce mois-ci ». Le detail saisi -- alveoles pleines
/// et oeufs a l'unite -- reste visible juste en dessous.
class ProductionScreen extends ConsumerWidget {
  const ProductionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return CurrentFarmGuard(
      builder: (context, farmId) => _ProductionBody(farmId: farmId),
    );
  }
}

class _ProductionBody extends ConsumerWidget {
  const _ProductionBody({required this.farmId});

  final String farmId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final grain = ref.watch(selectedGrainProvider);
    final query = InsightsQuery(farmId, ref.watch(periodWindowProvider));
    final metrics = ref.watch(productionMetricsProvider(query));

    return RefreshIndicator(
      onRefresh: () async {
        ref
          ..invalidate(productionMetricsProvider(query))
          ..invalidate(todayCollectionProvider(farmId))
          ..invalidate(recentCollectionsProvider(farmId));
        await ref.read(productionMetricsProvider(query).future);
      },
      child: ListView(
        padding: const EdgeInsets.all(WoussonSpacing.lg),
        children: <Widget>[
          _TodayEntry(farmId: farmId),
          const SizedBox(height: WoussonSpacing.lg),

          const PeriodSelector(),
          const SizedBox(height: WoussonSpacing.md),

          metrics.when(
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: WoussonSpacing.xl),
              child: WoussonLoader.inline(),
            ),
            error: (error, _) => WoussonErrorState(
              title: 'Production indisponible',
              description:
                  'Les chiffres n’ont pas pu être lus. Vérifiez votre '
                  'connexion, puis réessayez.',
              details: '$error',
              onRetry: () => ref.invalidate(productionMetricsProvider(query)),
            ),
            data: (rows) {
              if (rows.isEmpty) return const _NoProduction();

              return Column(
                children: <Widget>[
                  _ProductionFigures(latest: rows.last),
                  const SizedBox(height: WoussonSpacing.lg),
                  _ProductionTrend(grain: grain, rows: rows),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// La journee en cours : saisie ou non, et le geste pour la saisir.
///
/// EN HAUT, ET NON EN BAS. C'est la seule chose a FAIRE de cet ecran ; le
/// reste se lit. Un bouton d'action sous trois cartes d'indicateurs
/// demanderait de faire defiler pour agir.
class _TodayEntry extends ConsumerWidget {
  const _TodayEntry({required this.farmId});

  final String farmId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final today = ref.watch(todayCollectionProvider(farmId));

    // Tant que la lecture n'a pas abouti, on n'affirme RIEN sur la journee.
    // Annoncer « aucune collecte » avant d'avoir la reponse ferait croire a
    // un oubli qui n'a pas eu lieu.
    return today.when(
      loading: () => const WoussonCard(
        title: 'Aujourd’hui',
        child: WoussonLoader.inline(),
      ),
      error: (error, _) => WoussonCard(
        title: 'Aujourd’hui',
        child: Text(
          'La collecte du jour n’a pas pu être lue. Sans elle, impossible de '
          'dire si elle a déjà été saisie.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: WoussonColors.blueLight,
          ),
        ),
      ),
      data: (collection) {
        if (collection != null) {
          return WoussonCard(
            title: 'Aujourd’hui',
            subtitle: 'Collecte déjà enregistrée',
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Text(
                  '${collection.totalEggs}',
                  style: theme.textTheme.headlineMedium?.copyWith(
                    color: WoussonColors.bluePrimary,
                  ),
                ),
                const SizedBox(width: WoussonSpacing.sm),
                Padding(
                  padding: const EdgeInsets.only(bottom: WoussonSpacing.xs),
                  child: Text(
                    'œufs ramassés',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: WoussonColors.blueLight,
                    ),
                  ),
                ),
              ],
            ),
          );
        }

        return WoussonCard(
          title: 'Aujourd’hui',
          subtitle: 'Aucune collecte enregistrée',
          child: const SizedBox.shrink(),
        );
      },
    );
  }
}

/// Les quatre chiffres de la periode.
class _ProductionFigures extends StatelessWidget {
  const _ProductionFigures({required this.latest});

  final ProductionMetrics latest;

  @override
  Widget build(BuildContext context) {
    // Ni sous-titre de periode, ni ligne de detail sous la grille. La
    // maille est choisie au selecteur juste au-dessus : la repeter sous
    // chaque carte encombre sans rien apprendre.
    return WoussonCard(
      title: 'Production',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          MetricGrid(
            tiles: <Widget>[
              MetricTile(
                label: 'Œufs produits',
                value: formatInteger(latest.totalEggs),
              ),
              MetricTile(
                label: 'Alvéoles',
                // Equivalent, pas un comptage : voir le commentaire de
                // `ProductionScreen`. Meme regle que `trays_produced` cote
                // PostgreSQL, qui divise aussi par trente.
                value: formatDecimal(latest.totalEggs / 30, 1),
              ),
              MetricTile(
                label: 'Taux de ponte',
                value: latest.layingRatePercent == null
                    ? null
                    : formatDecimal(latest.layingRatePercent!, 1),
                unit: '%',
              ),
              MetricTile(
                label: 'Œufs cassés',
                value: formatInteger(latest.broken),
                // Un oeuf casse EST produit : il compte dans le taux de
                // ponte, mais pas dans ce qui se vend.
                tone: WoussonColors.redAccent,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// L'evolution, et le chemin vers le detail par jour.
class _ProductionTrend extends StatelessWidget {
  const _ProductionTrend({required this.grain, required this.rows});

  final PeriodGrain grain;
  final List<ProductionMetrics> rows;

  @override
  Widget build(BuildContext context) {
    return WoussonCard(
      title: 'Évolution',
      subtitle: 'Œufs par période',
      onTap: () => context.go('/history'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          PeriodBars(
            // Les periodes vides sont dessinees a zero, jamais sautees :
            // c'est une chute de production qu'on veut voir, pas une barre
            // qui disparait.
            values: rows.map((row) => row.totalEggs.toDouble()).toList(),
            labels: rows
                .map((row) => shortPeriodLabel(row.period, grain))
                .toList(),
          ),
          const SizedBox(height: WoussonSpacing.md),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Voir le détail jour par jour',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: WoussonColors.blueLight,
                  ),
                ),
              ),
              const Icon(Icons.chevron_right, color: WoussonColors.blueLight),
            ],
          ),
        ],
      ),
    );
  }
}

class _NoProduction extends StatelessWidget {
  const _NoProduction();

  @override
  Widget build(BuildContext context) {
    return WoussonCard(
      title: 'Aucune donnée sur cette période',
      child: Text(
        'Aucune collecte n’a été enregistrée. Une période sans donnée vaut '
        'zéro, elle ne disparait pas du tableau.',
        style: Theme.of(
          context,
        ).textTheme.bodySmall?.copyWith(color: WoussonColors.blueLight),
      ),
    );
  }
}
