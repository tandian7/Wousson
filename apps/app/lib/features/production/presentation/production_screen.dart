import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/i18n/l10n.dart';
import '../../../shared/utils/french_number.dart';
import '../../../shared/widgets/wousson_badge.dart';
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
import 'production_live.dart';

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
/// « combien d'alveoles ce mois-ci ». Le detail saisi, alveoles pleines
/// et oeufs a l'unite, reste visible juste en dessous.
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
    // Les chiffres portent sur la periode choisie ; le graphique en montre
    // l'interieur. Deux lectures, pour que le taux de ponte d'un mois soit
    // celui du mois entier, et non celui de sa derniere barre.
    final query = InsightsQuery(farmId, ref.watch(focusedWindowProvider));
    final chart = InsightsQuery(farmId, ref.watch(chartWindowProvider));
    final metrics = ref.watch(productionMetricsProvider(query));

    return Column(
      children: <Widget>[
        PeriodFilterBar(
          trailing: _LiveBadge(ref.watch(productionLiveProvider(farmId))),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () async {
              ref
                ..invalidate(productionMetricsProvider(query))
                ..invalidate(productionMetricsProvider(chart))
                ..invalidate(todayCollectionProvider(farmId))
                ..invalidate(recentCollectionsProvider(farmId));
              await ref.read(productionMetricsProvider(query).future);
            },
            child: ListView(
              padding: const EdgeInsets.all(WoussonSpacing.lg),
              children: <Widget>[
                _TodayEntry(farmId: farmId),
                const SizedBox(height: WoussonSpacing.lg),

                metrics.when(
                  loading: () => const Padding(
                    padding: EdgeInsets.symmetric(vertical: WoussonSpacing.xl),
                    child: WoussonLoader.inline(),
                  ),
                  error: (error, _) => WoussonErrorState(
                    title: context.l10n.prodUnavailableTitle,
                    description: context.l10n.prodUnavailableDescription,
                    details: '$error',
                    onRetry: () =>
                        ref.invalidate(productionMetricsProvider(query)),
                  ),
                  data: (rows) {
                    if (rows.isEmpty) return const _NoProduction();

                    return Column(
                      children: <Widget>[
                        _ProductionFigures(latest: rows.last),
                        const SizedBox(height: WoussonSpacing.lg),
                        _ProductionTrend(query: chart),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ],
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
      loading: () => WoussonCard(
        title: context.l10n.periodToday,
        child: WoussonLoader.inline(),
      ),
      error: (error, _) => WoussonCard(
        title: context.l10n.periodToday,
        child: Text(
          context.l10n.prodTodayUnreadable,
          style: theme.textTheme.bodySmall?.copyWith(
            color: WoussonColors.textMuted,
          ),
        ),
      ),
      data: (collection) {
        if (collection != null) {
          return WoussonCard(
            title: context.l10n.periodToday,
            subtitle: context.l10n.prodAlreadyRecordedShort,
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
                    context.l10n.prodEggsCollected,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: WoussonColors.textMuted,
                    ),
                  ),
                ),
              ],
            ),
          );
        }

        return WoussonCard(
          title: context.l10n.periodToday,
          subtitle: context.l10n.prodNoCollectionShort,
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
      title: context.l10n.navProduction,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          MetricGrid(
            tiles: <Widget>[
              MetricTile(
                label: context.l10n.prodEggsProduced,
                value: formatInteger(latest.totalEggs),
              ),
              MetricTile(
                label: context.l10n.prodTrays,
                // Equivalent, pas un comptage : voir le commentaire de
                // `ProductionScreen`. Meme regle que `trays_produced` cote
                // PostgreSQL, qui divise aussi par trente.
                value: formatDecimal(latest.totalEggs / 30, 1),
              ),
              MetricTile(
                label: context.l10n.prodLayingRate,
                value: latest.layingRatePercent == null
                    ? null
                    : formatDecimal(latest.layingRatePercent!, 1),
                unit: '%',
              ),
              MetricTile(
                label: context.l10n.prodBrokenEggs,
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

/// L'interieur de la periode choisie, et le chemin vers le detail par jour.
///
/// Un mois se lit jour par jour, une annee mois par mois : changer de
/// periode change ce que montre le graphique, pas seulement sa derniere
/// barre.
class _ProductionTrend extends ConsumerWidget {
  const _ProductionTrend({required this.query});

  final InsightsQuery query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final grain = query.window.grain;
    final rows = ref.watch(productionMetricsProvider(query));

    return WoussonCard(
      title: context.l10n.prodTrend,
      subtitle: grain == PeriodGrain.day
          ? context.l10n.prodEggsPerDay
          : context.l10n.prodEggsPerMonth,
      onTap: () => context.go('/history'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          rows.when(
            loading: () => const WoussonLoader.inline(),
            error: (error, _) => Text(
              context.l10n.prodUnavailableDescription,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: WoussonColors.textMuted),
            ),
            data: (rows) => PeriodBars(
              // Les periodes vides sont dessinees a zero, jamais sautees :
              // c'est une chute de production qu'on veut voir, pas une
              // barre qui disparait.
              values: rows.map((row) => row.totalEggs.toDouble()).toList(),
              labels: rows
                  .map((row) => shortPeriodLabel(row.period, grain))
                  .toList(),
            ),
          ),
          const SizedBox(height: WoussonSpacing.md),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  context.l10n.prodSeeDaily,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: WoussonColors.textMuted,
                  ),
                ),
              ),
              const Icon(Icons.chevron_right, color: WoussonColors.textMuted),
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
      title: context.l10n.prodNoDataTitle,
      child: Text(
        context.l10n.prodNoDataDescription,
        style: Theme.of(
          context,
        ).textTheme.bodySmall?.copyWith(color: WoussonColors.textMuted),
      ),
    );
  }
}

/// Le direct, dit en clair (ADR-030). Rien tant que le canal s'ouvre : un
/// badge qui clignote a chaque ouverture d'ecran ne dirait rien d'utile.
class _LiveBadge extends StatelessWidget {
  const _LiveBadge(this.status);

  final LiveStatus status;

  @override
  Widget build(BuildContext context) {
    return switch (status) {
      LiveStatus.connecting => const SizedBox.shrink(),
      LiveStatus.live => WoussonBadge(
        label: context.l10n.liveOn,
        tone: WoussonBadgeTone.positive,
        icon: Icons.sensors,
      ),
      LiveStatus.interrupted => Tooltip(
        message: context.l10n.liveInterruptedHint,
        child: WoussonBadge(
          label: context.l10n.liveInterrupted,
          tone: WoussonBadgeTone.pending,
          icon: Icons.sensors_off,
        ),
      ),
    };
  }
}
