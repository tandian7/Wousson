import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../shared/widgets/wousson_card.dart';
import '../../../shared/widgets/wousson_error_state.dart';
import '../../../shared/widgets/wousson_loader.dart';
import '../../farms/presentation/current_farm_guard.dart';
import '../../insights/domain/period.dart';
import '../../insights/domain/period_metrics.dart';
import '../../insights/presentation/insights_providers.dart';
import '../../insights/presentation/metric_widgets.dart';
import '../../insights/presentation/period_selector.dart';

/// Marge : le detail qui permet de la refaire de tete.
///
/// UNE MARGE SANS SON CALCUL N'EST PAS UNE INFORMATION. C'est un nombre
/// qu'on croit ou qu'on ne croit pas. L'ecran montre donc les trois lignes
/// dans l'ordre ou elles s'enchainent -- ventes, moins depenses, egale
/// marge -- et non la seule reponse.
///
/// LE COUT PAR ALVEOLE EST ICI AUSSI. `CLAUDE.md` demande « cout de
/// production reel par alveole et marge nette accessibles en moins de
/// trois clics ». Depuis l'onglet Finances, cet ecran en coute un.
///
/// DEUX FONCTIONS, DEUX LECTURES. `finance_by_period` donne l'argent,
/// `production_cost_by_period` donne ce que cet argent a produit. Chacune
/// echoue seule : un cout par alveole illisible ne doit pas emporter la
/// marge, qui, elle, se lit.
///
/// AUCUN CALCUL ICI. La marge vient de PostgreSQL (ADR-010). La refaire en
/// Dart donnerait une seconde implementation de la regle, et deux reponses
/// le jour ou elles divergeraient.
class MarginsScreen extends ConsumerWidget {
  const MarginsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return CurrentFarmGuard(
      builder: (context, farmId) => _MarginsBody(farmId: farmId),
    );
  }
}

class _MarginsBody extends ConsumerWidget {
  const _MarginsBody({required this.farmId});

  final String farmId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final grain = ref.watch(selectedGrainProvider);
    final query = InsightsQuery(farmId, ref.watch(periodWindowProvider));
    final finance = ref.watch(financeMetricsProvider(query));

    return RefreshIndicator(
      onRefresh: () async {
        ref
          ..invalidate(financeMetricsProvider(query))
          ..invalidate(productionCostProvider(query));
        await ref.read(financeMetricsProvider(query).future);
      },
      child: ListView(
        padding: const EdgeInsets.all(WoussonSpacing.lg),
        children: <Widget>[
          const PeriodSelector(),
          const SizedBox(height: WoussonSpacing.md),
          finance.when(
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: WoussonSpacing.xl),
              child: WoussonLoader.inline(),
            ),
            error: (error, _) => WoussonErrorState(
              title: 'Marge indisponible',
              description:
                  'Le calcul n’a pas pu être lu. Vérifiez votre connexion, '
                  'puis réessayez.',
              details: '$error',
              onRetry: () => ref.invalidate(financeMetricsProvider(query)),
            ),
            data: (rows) {
              if (rows.isEmpty) return const _NoMargin();

              final currencies = <String>{
                for (final row in rows) row.currency,
              }.toList()..sort();

              return Column(
                children: <Widget>[
                  for (final currency in currencies) ...<Widget>[
                    _MarginBreakdown(
                      latest: rows.lastWhere((row) => row.currency == currency),
                    ),
                    const SizedBox(height: WoussonSpacing.lg),
                  ],
                  _CostPerTray(query: query),
                  const SizedBox(height: WoussonSpacing.lg),
                  _MarginTrend(grain: grain, rows: rows),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Le calcul, ligne a ligne.
class _MarginBreakdown extends StatelessWidget {
  const _MarginBreakdown({required this.latest});

  final FinanceMetrics latest;

  @override
  Widget build(BuildContext context) {
    final negative = latest.margin < 0;

    return WoussonCard(
      title: 'Marge en ${latest.currency}',
      child: Column(
        children: <Widget>[
          _Line(
            label: 'Ventes',
            amount: formatAmount(latest.sales, latest.currency),
          ),
          _Line(
            label: 'Dépenses',
            amount: '− ${formatAmount(latest.expenses, latest.currency)}',
            tone: WoussonColors.redAccent,
          ),
          const Divider(height: WoussonSpacing.lg),
          _Line(
            label: 'Marge',
            amount: formatAmount(latest.margin, latest.currency),
            tone: negative ? WoussonColors.redAccent : null,
            emphasis: true,
          ),
          const SizedBox(height: WoussonSpacing.md),

          // « Encaisse » n'entre PAS dans la marge, et le dire evite la
          // question suivante. Une vente comptee non encore payee est un
          // revenu ; c'est la creance qui porte le decalage.
          _Line(
            label: 'Dont déjà encaisse',
            amount: formatAmount(latest.collected, latest.currency),
            secondary: true,
          ),
          _Line(
            label: 'Reste à encaisser sur la période',
            amount: formatAmount(
              latest.sales - latest.collected,
              latest.currency,
            ),
            secondary: true,
          ),
        ],
      ),
    );
  }
}

/// Ce que la periode a coute par alveole de 30 oeufs.
class _CostPerTray extends ConsumerWidget {
  const _CostPerTray({required this.query});

  final InsightsQuery query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cost = ref.watch(productionCostProvider(query));

    return WoussonCard(
      title: 'Coût de production',
      // « Par alveole de 30 oeufs » reste : c'est l'UNITE du chiffre, pas
      // une note de periode. Sans elle, « 4 200 GNF » ne veut rien dire.
      subtitle: 'Par alvéole de 30 œufs',
      child: cost.when(
        loading: () => const WoussonLoader.inline(),
        error: (error, _) => Text(
          'Le coût par alvéole n’a pas pu être lu.',
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: WoussonColors.blueLight),
        ),
        data: (rows) {
          if (rows.isEmpty) {
            return const MetricTile(label: 'Coût par alvéole', value: null);
          }

          final latest = rows.last;

          // DEUX COLONNES, PAS TROIS. « Depenses de la periode » figurait
          // ici ; c'est le meme nombre que la ligne Depenses du calcul de
          // marge, juste au-dessus. Le repeter obligeait a verifier que les
          // deux disaient bien la meme chose, et poussait une troisieme
          // tuile qui debordait.
          final grid = MetricGrid(
            tiles: <Widget>[
              MetricTile(
                label: 'Coût par alvéole',
                // Null et non zero quand rien n'a ete produit : un cout de
                // zero laisserait croire a une production gratuite.
                value: latest.costPerTray == null
                    ? null
                    : formatAmount(latest.costPerTray!, latest.currency),
              ),
              MetricTile(
                label: 'Alvéoles produites',
                value: latest.traysProduced.toStringAsFixed(0),
              ),
            ],
          );

          // L'ELEVAGE SORT DE L'ALVEOLE, ET SE DIT A COTE. Une ligne plutot
          // qu'une troisieme tuile, pour la raison donnee ci-dessus. Absente
          // sans depense poussins : une ferme qui n'en eleve pas ne doit
          // rien voir changer (ADR-021).
          if (latest.rearingCost <= 0) return grid;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              grid,
              const SizedBox(height: WoussonSpacing.sm),
              Text(
                'Élevage des poussins : '
                '${formatAmount(latest.rearingCost, latest.currency)}, '
                'hors du coût par alvéole.',
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: WoussonColors.blueLight),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// L'evolution de la marge sur la fenetre.
///
/// UNE MARGE NEGATIVE NE SE DESSINE PAS EN BARRES. `PeriodBars` rapporte
/// chaque valeur au maximum de la serie : un mois a −200 000 y
/// deviendrait une barre courte, indistinguable d'un petit benefice. La
/// tendance se lit donc en liste, avec le signe.
class _MarginTrend extends StatelessWidget {
  const _MarginTrend({required this.grain, required this.rows});

  final PeriodGrain grain;
  final List<FinanceMetrics> rows;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // La derniere devise employee. Melanger deux monnaies dans une meme
    // colonne donnerait une tendance qui ne veut rien dire.
    final currency = rows.last.currency;
    final series = rows
        .where((row) => row.currency == currency)
        .toList(growable: false);

    return WoussonCard(
      title: 'Évolution',
      subtitle: 'Marge par période, en $currency',
      child: Column(
        children: <Widget>[
          for (final row in series.reversed)
            Padding(
              padding: const EdgeInsets.only(bottom: WoussonSpacing.xs),
              child: Row(
                children: <Widget>[
                  SizedBox(
                    width: 64,
                    child: Text(
                      shortPeriodLabel(row.period, grain),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: WoussonColors.blueLight,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      formatAmount(row.margin, row.currency),
                      textAlign: TextAlign.end,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: row.margin < 0
                            ? WoussonColors.redAccent
                            : WoussonColors.bluePrimary,
                      ),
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

class _Line extends StatelessWidget {
  const _Line({
    required this.label,
    required this.amount,
    this.tone,
    this.emphasis = false,
    this.secondary = false,
  });

  final String label;
  final String amount;
  final Color? tone;
  final bool emphasis;
  final bool secondary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = emphasis
        ? theme.textTheme.titleMedium
        : (secondary ? theme.textTheme.bodySmall : theme.textTheme.bodyMedium);

    final color =
        tone ??
        (secondary ? WoussonColors.blueLight : WoussonColors.bluePrimary);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: WoussonSpacing.xs),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              style: style?.copyWith(
                color: secondary
                    ? WoussonColors.blueLight
                    : WoussonColors.bluePrimary,
              ),
            ),
          ),
          Text(amount, style: style?.copyWith(color: color)),
        ],
      ),
    );
  }
}

class _NoMargin extends StatelessWidget {
  const _NoMargin();

  @override
  Widget build(BuildContext context) {
    return WoussonCard(
      title: 'Aucune marge à calculer',
      subtitle: 'Ni vente ni dépense sur cette ferme',
      child: Text(
        'La marge apparaîtra dès la première écriture.',
        style: Theme.of(
          context,
        ).textTheme.bodySmall?.copyWith(color: WoussonColors.blueLight),
      ),
    );
  }
}
