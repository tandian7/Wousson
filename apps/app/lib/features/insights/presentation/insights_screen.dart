import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../shared/widgets/wousson_card.dart';
import '../../../shared/widgets/wousson_error_state.dart';
import '../../../shared/widgets/wousson_loader.dart';
import '../../farms/presentation/current_farm_guard.dart';
import '../../inventory/presentation/inventory_providers.dart';
import '../../livestock/presentation/livestock_providers.dart';
import '../domain/period.dart';
import '../domain/period_metrics.dart';
import 'insights_providers.dart';
import 'metric_widgets.dart';
import 'period_selector.dart';

/// Suivi par periode : jour, semaine, mois, annee.
///
/// LES QUATRE DIMENSIONS SUR UN SEUL ECRAN. Production, cheptel, aliment et
/// finances repondent a la meme question -- « comment va la ferme ce
/// mois-ci » -- et les separer en quatre ecrans obligerait a changer quatre
/// fois de periode pour obtenir une reponse.
///
/// LE COUT PAR ALVEOLE EST EN HAUT. `CLAUDE.md` demande qu'il soit
/// accessible en moins de trois clics : ouvrir l'ecran en fait un.
///
/// Chaque bloc lit sa propre fonction PostgreSQL et echoue seul : une
/// finance illisible ne doit pas emporter la production, qui, elle, est
/// consultable.
class InsightsScreen extends ConsumerWidget {
  const InsightsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return CurrentFarmGuard(
      builder: (context, farmId) => _InsightsBody(farmId: farmId),
    );
  }
}

class _InsightsBody extends ConsumerWidget {
  const _InsightsBody({required this.farmId});

  final String farmId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final grain = ref.watch(selectedGrainProvider);
    final query = InsightsQuery(farmId, ref.watch(periodWindowProvider));

    return RefreshIndicator(
      onRefresh: () async {
        ref
          ..invalidate(productionMetricsProvider(query))
          ..invalidate(livestockMetricsProvider(query))
          ..invalidate(feedMetricsProvider(query))
          ..invalidate(financeMetricsProvider(query))
          ..invalidate(productionCostProvider(query));
        await ref.read(productionMetricsProvider(query).future);
      },
      child: ListView(
        padding: const EdgeInsets.all(WoussonSpacing.lg),
        children: <Widget>[
          const PeriodSelector(),
          const SizedBox(height: WoussonSpacing.md),

          _CostSection(query: query, grain: grain),
          const SizedBox(height: WoussonSpacing.lg),

          _ProductionSection(query: query, grain: grain),
          const SizedBox(height: WoussonSpacing.lg),

          _LivestockSection(query: query, grain: grain),
          const SizedBox(height: WoussonSpacing.lg),

          _FeedSection(query: query, grain: grain),
          const SizedBox(height: WoussonSpacing.lg),

          _FinanceSection(query: query, grain: grain),
        ],
      ),
    );
  }
}

/// Enveloppe commune : titre, chargement, erreur locale.
///
/// Chaque section echoue SEULE. Un ecran qui disparait entierement parce
/// qu'une des cinq fonctions a echoue prive l'exploitant des quatre autres,
/// qui vont bien.
class _Section<T> extends StatelessWidget {
  const _Section({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.builder,
    required this.onRetry,
  });

  final String title;
  final String subtitle;
  final AsyncValue<List<T>> value;
  final Widget Function(List<T> rows) builder;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return WoussonCard(
      title: title,
      subtitle: subtitle,
      child: value.when(
        loading: () => const Padding(
          padding: EdgeInsets.symmetric(vertical: WoussonSpacing.lg),
          child: WoussonLoader.inline(),
        ),
        error: (error, _) => WoussonErrorState(
          title: 'Indisponible',
          description: 'Ces chiffres n ont pas pu etre lus.',
          details: '$error',
          onRetry: onRetry,
        ),
        data: builder,
      ),
    );
  }
}

/// Cout de production par alveole. La regle fondatrice de CLAUDE.md.
class _CostSection extends ConsumerWidget {
  const _CostSection({required this.query, required this.grain});

  final InsightsQuery query;
  final PeriodGrain grain;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _Section<ProductionCostMetrics>(
      title: 'Cout de production',
      subtitle: 'Par alveole de 30 oeufs, ${grain.currentLabel.toLowerCase()}',
      value: ref.watch(productionCostProvider(query)),
      onRetry: () => ref.invalidate(productionCostProvider(query)),
      builder: (rows) {
        // La periode COURANTE, donc la derniere de la serie. Une moyenne
        // sur la fenetre entiere repondrait a une autre question.
        final latest = rows.isEmpty ? null : rows.last;

        if (latest == null) {
          return const MetricTile(label: 'Cout par alveole', value: null);
        }

        return MetricGrid(
          tiles: <Widget>[
            MetricTile(
              label: 'Cout par alveole',
              value: latest.costPerTray == null
                  ? null
                  : formatAmount(latest.costPerTray!, latest.currency),
            ),
            MetricTile(
              label: 'Depenses',
              value: formatAmount(latest.expenses, latest.currency),
            ),
            MetricTile(
              label: 'Alveoles produites',
              value: latest.traysProduced.toStringAsFixed(0),
            ),
          ],
        );
      },
    );
  }
}

class _ProductionSection extends ConsumerWidget {
  const _ProductionSection({required this.query, required this.grain});

  final InsightsQuery query;
  final PeriodGrain grain;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _Section<ProductionMetrics>(
      title: 'Production',
      subtitle: 'Oeufs ramasses et taux de ponte',
      value: ref.watch(productionMetricsProvider(query)),
      onRetry: () => ref.invalidate(productionMetricsProvider(query)),
      builder: (rows) {
        if (rows.isEmpty) return const _NoData();
        final latest = rows.last;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            MetricGrid(
              tiles: <Widget>[
                MetricTile(
                  label: grain.currentLabel,
                  value: '${latest.totalEggs}',
                  unit: 'oeufs',
                ),
                MetricTile(
                  label: 'Taux de ponte',
                  value: latest.layingRatePercent?.toStringAsFixed(1),
                  unit: '%',
                ),
                MetricTile(
                  label: 'Casses et sales',
                  value: '${latest.broken + latest.dirty}',
                  tone: WoussonColors.redAccent,
                ),
                MetricTile(
                  // Distingue « aucune ponte » de « personne n'a compte ».
                  // Les deux appellent des reactions opposees.
                  label: 'Jours saisis',
                  value: '${latest.collectionDays}',
                ),
              ],
            ),
            const SizedBox(height: WoussonSpacing.lg),
            PeriodBars(
              values: rows.map((r) => r.totalEggs.toDouble()).toList(),
              labels: rows
                  .map((r) => shortPeriodLabel(r.period, grain))
                  .toList(),
            ),
          ],
        );
      },
    );
  }
}

class _LivestockSection extends ConsumerWidget {
  const _LivestockSection({required this.query, required this.grain});

  final InsightsQuery query;
  final PeriodGrain grain;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _Section<LivestockMetrics>(
      title: 'Cheptel',
      subtitle: 'Effectif et mortalite',
      value: ref.watch(livestockMetricsProvider(query)),
      onRetry: () => ref.invalidate(livestockMetricsProvider(query)),
      builder: (rows) {
        if (rows.isEmpty) return const _NoData();
        final latest = rows.last;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            MetricGrid(
              tiles: <Widget>[
                MetricTile(
                  label: 'Effectif',
                  value: '${latest.closingCount}',
                  unit: 'poules',
                ),
                MetricTile(
                  label: 'Mortalites',
                  value: '${latest.mortalities}',
                  tone: WoussonColors.redAccent,
                ),
                MetricTile(
                  // Rapporte a l'effectif de DEBUT de periode : le mesurer
                  // sur l'effectif de fin le sous-estimerait d'autant qu'il
                  // a ete fort.
                  label: 'Taux de mortalite',
                  value: latest.mortalityRatePercent?.toStringAsFixed(2),
                  unit: '%',
                  tone: WoussonColors.redAccent,
                ),
                MetricTile(label: 'Reformes', value: '${latest.cullings}'),
              ],
            ),
            const SizedBox(height: WoussonSpacing.lg),
            PeriodBars(
              values: rows.map((r) => r.mortalities.toDouble()).toList(),
              labels: rows
                  .map((r) => shortPeriodLabel(r.period, grain))
                  .toList(),
              height: 60,
            ),
          ],
        );
      },
    );
  }
}

class _FeedSection extends ConsumerWidget {
  const _FeedSection({required this.query, required this.grain});

  final InsightsQuery query;
  final PeriodGrain grain;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _Section<FeedMetrics>(
      title: 'Aliment',
      subtitle: 'Consommation reelle par poule et par jour',
      value: ref.watch(feedMetricsProvider(query)),
      onRetry: () => ref.invalidate(feedMetricsProvider(query)),
      builder: (rows) {
        if (rows.isEmpty) return const _NoData();
        final latest = rows.last;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            MetricGrid(
              tiles: <Widget>[
                MetricTile(
                  label: 'Consomme',
                  value: latest.consumed.toStringAsFixed(0),
                ),
                MetricTile(
                  label: 'Achete',
                  value: latest.purchased.toStringAsFixed(0),
                ),
                MetricTile(
                  // Le ratio REEL, a comparer aux 120 g/jour/poule de la
                  // theorie. L'ecart signale un gaspillage, un vol ou une
                  // erreur de saisie.
                  label: 'Par poule et par jour',
                  value: latest.perHenPerDay == null
                      ? null
                      : (latest.perHenPerDay! * 1000).toStringAsFixed(0),
                  unit: 'g',
                ),
              ],
            ),
            const SizedBox(height: WoussonSpacing.lg),
            _StockOnHand(farmId: query.farmId),
          ],
        );
      },
    );
  }
}

/// Stock disponible, ici et maintenant.
///
/// UN ETAT AU MILIEU DES FLUX. Consomme et achete sont des quantites de
/// periode ; le stock, lui, est ce qu'il reste aujourd'hui. Il ne depend
/// donc pas de la maille choisie, et le presenter comme les autres
/// laisserait croire qu'il s'agit du stock « du mois », qui n'existe pas.
class _StockOnHand extends ConsumerWidget {
  const _StockOnHand({required this.farmId});

  final String farmId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final stock = ref.watch(stockProvider(farmId)).value;
    final hens = ref.watch(farmPopulationProvider(farmId)).value?.currentCount;

    if (stock == null || stock.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'STOCK DISPONIBLE AUJOURD HUI',
          style: theme.textTheme.labelSmall?.copyWith(
            color: WoussonColors.blueLight,
            letterSpacing: 0.6,
          ),
        ),
        const SizedBox(height: WoussonSpacing.sm),
        for (final line in stock)
          Padding(
            padding: const EdgeInsets.only(bottom: WoussonSpacing.xs),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    line.item.name,
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
                Text(
                  '${line.quantity?.toStringAsFixed(0) ?? '—'} '
                  '${line.item.unit}',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: (line.isBelowThreshold ?? false)
                        ? WoussonColors.redAccent
                        : WoussonColors.bluePrimary,
                  ),
                ),
                if (hens != null && line.autonomyInDays(hens) != null)
                  Text(
                    ' · ${line.autonomyInDays(hens)} j',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: WoussonColors.blueLight,
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _FinanceSection extends ConsumerWidget {
  const _FinanceSection({required this.query, required this.grain});

  final InsightsQuery query;
  final PeriodGrain grain;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _Section<FinanceMetrics>(
      title: 'Finances',
      subtitle: 'Ventes, depenses et marge',
      value: ref.watch(financeMetricsProvider(query)),
      onRetry: () => ref.invalidate(financeMetricsProvider(query)),
      builder: (rows) {
        if (rows.isEmpty) return const _NoData();

        // UNE COLONNE PAR DEVISE, jamais un total mixte.
        // `docs/finance-billing.md` interdit d'additionner deux monnaies :
        // un total qui aurait l'air juste et serait faux est pire que deux
        // lignes separees.
        final currencies = rows.map((r) => r.currency).toSet();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            for (final currency in currencies)
              _FinanceForCurrency(
                latest: rows.lastWhere((r) => r.currency == currency),
                showCurrency: currencies.length > 1,
              ),
          ],
        );
      },
    );
  }
}

class _FinanceForCurrency extends StatelessWidget {
  const _FinanceForCurrency({required this.latest, required this.showCurrency});

  final FinanceMetrics latest;
  final bool showCurrency;

  @override
  Widget build(BuildContext context) {
    final receivable = latest.sales - latest.collected;

    return Padding(
      padding: const EdgeInsets.only(bottom: WoussonSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (showCurrency)
            Padding(
              padding: const EdgeInsets.only(bottom: WoussonSpacing.sm),
              child: Text(
                latest.currency,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: WoussonColors.blueLight,
                ),
              ),
            ),
          MetricGrid(
            tiles: <Widget>[
              MetricTile(
                label: 'Ventes',
                value: formatAmount(latest.sales, latest.currency),
              ),
              MetricTile(
                label: 'Depenses',
                value: formatAmount(latest.expenses, latest.currency),
              ),
              MetricTile(
                label: 'Marge',
                value: formatAmount(latest.margin, latest.currency),
                tone: latest.margin < 0
                    ? WoussonColors.redAccent
                    : WoussonColors.bluePrimary,
              ),
              MetricTile(
                // L'ecart entre ce qui est vendu et ce qui est encaisse.
                // Une ferme peut vendre beaucoup et n'etre jamais payee.
                label: 'Creances',
                value: formatAmount(receivable, latest.currency),
                tone: receivable > 0 ? WoussonColors.redAccent : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _NoData extends StatelessWidget {
  const _NoData();

  @override
  Widget build(BuildContext context) {
    return Text(
      'Aucune donnee sur cette periode.',
      style: Theme.of(
        context,
      ).textTheme.bodySmall?.copyWith(color: WoussonColors.blueLight),
    );
  }
}
