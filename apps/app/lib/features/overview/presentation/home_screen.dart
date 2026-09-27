import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/i18n/l10n.dart';
import '../../../shared/utils/french_number.dart';
import '../../../shared/widgets/wousson_card.dart';
import '../../../shared/widgets/wousson_loader.dart';
import '../../farms/presentation/current_farm_guard.dart';
import '../../finance/presentation/finance_providers.dart';
import '../../insights/domain/period.dart';
import '../../insights/domain/period_metrics.dart';
import '../../insights/presentation/insights_providers.dart';
import '../../insights/presentation/metric_widgets.dart';
import '../../inventory/domain/inventory.dart';
import '../../livestock/presentation/livestock_labels.dart';
import '../../livestock/presentation/livestock_providers.dart';
import '../../notifications/domain/app_notification.dart';
import '../../notifications/presentation/notifications_providers.dart';
import '../application/home_activity.dart';
import '../application/home_period.dart';
import '../domain/home_trend.dart';
import 'production_chart.dart';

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

DateTime _today() {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
}

/// Les [days] derniers jours, aujourd'hui compris.
InsightsQuery _days(String farmId, int days) => InsightsQuery(
  farmId,
  PeriodWindow(
    grain: PeriodGrain.day,
    from: PeriodGrain.day.shift(_today(), -(days - 1)),
    to: _today(),
  ),
);

/// Deux semaines : le dernier jour collecte peut dater d'hier, ou de
/// plusieurs jours, et le meme jour une semaine plus tot doit rester dans
/// la fenetre. Huit jours seulement perdaient la comparaison chaque matin.
const int _twoWeeks = 14;

/// La courbe d'une carte : les huit derniers jours.
const int _sparkDays = 8;

List<double> _spark(
  List<ProductionMetrics> rows,
  double Function(ProductionMetrics) of,
) => <double>[
  for (final row
      in rows.length > _sparkDays
          ? rows.sublist(rows.length - _sparkDays)
          : rows)
    of(row),
];

/// Le jour que montre la carte, pour ouvrir Ponte sur lui.
DateTime? _collectedDay(List<ProductionMetrics>? rows, int? i) =>
    rows == null || i == null ? null : rows[i].period.start;

/// « aujourd'hui », « ce mois-ci », « cette annee ».
String _period(AppLocalizations l, PeriodGrain grain) =>
    grain.currentLabelIn(l).toLowerCase();

/// Comparaison d'un FLUX (œufs, argent) : a duree egale.
String _flowComparison(AppLocalizations l, PeriodGrain grain) =>
    switch (grain) {
      PeriodGrain.day => l.homeVsDayBefore,
      PeriodGrain.month => l.homeVsSamePeriodLastMonth,
      PeriodGrain.year => l.homeVsSamePeriodLastYear,
    };

/// Comparaison d'un ETAT (l'effectif) : a la fin de la periode precedente.
String _stateComparison(AppLocalizations l, PeriodGrain grain) =>
    switch (grain) {
      PeriodGrain.day => l.homeVsDayBefore,
      PeriodGrain.month => l.homeVsEndOfLastMonth,
      PeriodGrain.year => l.homeVsEndOfLastYear,
    };

/// « 41 alveoles et 10 oeufs », tire du total.
String _traysCaption(AppLocalizations l, int eggs) {
  final (:trays, :units) = asTrays(eggs);
  return l.homeTraysAndUnits(formatInteger(trays), formatInteger(units));
}

String? _currency(WidgetRef ref, Iterable<String> currencies) =>
    homeCurrency(currencies, ref.watch(workingCurrencyProvider));

/// La ligne de [rows] dans la devise [currency].
T? _inCurrency<T>(List<T>? rows, String? currency, String Function(T) of) =>
    currency == null
    ? null
    : rows?.where((row) => of(row) == currency).lastOrNull;

/// Ouvre une liste sur la periode en cours de la maille choisie : la carte
/// touchee et la liste qu'elle ouvre montrent les memes chiffres, quelle
/// que soit la periode regardee ailleurs auparavant.
///
/// [day] : la carte montre un autre jour qu'aujourd'hui, le dernier jour
/// collecte. La liste s'ouvre sur lui.
void _open(BuildContext context, WidgetRef ref, String path, {DateTime? day}) {
  ref
      .read(selectedPeriodProvider.notifier)
      .select(
        day == null
            ? PeriodFocus.current(ref.read(homeGrainProvider))
            : PeriodFocus(PeriodGrain.day, day),
      );
  context.go(path);
}

/// Mise en page : trois colonnes au-dela, deux en dessous, une sur
/// telephone. Mesuree sur la largeur du contenu, pas de l'ecran : la barre
/// laterale en prend deja une part.
enum _Width {
  narrow,
  medium,
  wide;

  static _Width of(double width) => width >= 1100
      ? _Width.wide
      : width >= 640
      ? _Width.medium
      : _Width.narrow;
}

class _HomeBody extends ConsumerWidget {
  const _HomeBody({required this.farmId});

  final String farmId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return RefreshIndicator(
      onRefresh: () async {
        ref
          ..invalidate(productionMetricsProvider)
          ..invalidate(livestockMetricsProvider)
          ..invalidate(farmPopulationProvider(farmId))
          ..invalidate(financeMetricsProvider)
          ..invalidate(productionCostProvider)
          ..invalidate(receivablesProvider(farmId))
          ..invalidate(homeActivityProvider(farmId))
          ..invalidate(notificationsProvider);
        await ref.read(
          productionMetricsProvider(_days(farmId, _twoWeeks)).future,
        );
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = _Width.of(constraints.maxWidth);
          final narrow = width == _Width.narrow;

          final kpis = <Widget>[
            _EggsKpi(farmId: farmId),
            _LayingKpi(farmId: farmId),
            _HeadcountKpi(farmId: farmId),
            _MarginKpi(farmId: farmId),
          ];
          final production = _ProductionCard(farmId: farmId);
          final finance = _FinanceCard(farmId: farmId);
          const watch = _WatchCard();
          final livestock = _LivestockCard(farmId: farmId, compact: narrow);
          final tray = _TrayCostCard(farmId: farmId);
          final activity = _ActivityCard(farmId: farmId);

          return ListView(
            padding: const EdgeInsets.all(WoussonSpacing.md),
            children: <Widget>[
              _Intro(stacked: narrow),
              const SizedBox(height: WoussonSpacing.md),
              ...switch (width) {
                _Width.wide => <Widget>[
                  _row(kpis),
                  _gap,
                  _row(<Widget>[production, finance, watch], flex: [2, 1, 1]),
                  _gap,
                  _row(<Widget>[livestock, tray, activity], flex: [2, 1, 1]),
                ],
                _Width.medium => <Widget>[
                  _row(kpis.sublist(0, 2)),
                  _gap,
                  _row(kpis.sublist(2)),
                  _gap,
                  production,
                  _gap,
                  _row(<Widget>[finance, watch]),
                  _gap,
                  livestock,
                  _gap,
                  _row(<Widget>[tray, activity]),
                ],
                _Width.narrow => <Widget>[
                  for (final card in <Widget>[
                    ...kpis,
                    production,
                    finance,
                    watch,
                    livestock,
                    tray,
                    activity,
                  ]) ...<Widget>[card, _gap],
                ],
              },
            ],
          );
        },
      ),
    );
  }

  /// Douze pixels entre deux cartes, dans les deux sens.
  static const Widget _gap = SizedBox(
    height: WoussonSpacing.sm + WoussonSpacing.xs,
    width: WoussonSpacing.sm + WoussonSpacing.xs,
  );

  /// Une ligne de cartes de meme hauteur. Les largeurs ne dependent que de
  /// [flex] : un texte long se replie dans sa carte, il n'elargit jamais
  /// sa colonne.
  static Widget _row(List<Widget> cards, {List<int>? flex}) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (var i = 0; i < cards.length; i++) ...<Widget>[
            if (i > 0) _gap,
            Expanded(flex: flex?[i] ?? 1, child: cards[i]),
          ],
        ],
      ),
    );
  }
}

/// Bonjour, et la periode lue.
class _Intro extends StatelessWidget {
  const _Intro({required this.stacked});

  /// Sur telephone, le menu passe sous le salut.
  final bool stacked;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final text = Theme.of(context).textTheme;

    final greeting = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          l.homeHello,
          style: text.headlineMedium?.copyWith(color: WoussonColors.neutralInk),
        ),
        const SizedBox(height: WoussonSpacing.xs),
        Text(
          l.homeIntro,
          style: text.bodyLarge?.copyWith(color: WoussonColors.textMuted),
        ),
      ],
    );

    if (stacked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          greeting,
          const SizedBox(height: WoussonSpacing.md),
          const _PeriodMenu(),
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: <Widget>[
        Expanded(child: greeting),
        const SizedBox(width: WoussonSpacing.md),
        const _PeriodMenu(),
      ],
    );
  }
}

/// Jour, mois ou annee : toute la page suit.
class _PeriodMenu extends ConsumerWidget {
  const _PeriodMenu();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final text = Theme.of(context).textTheme;
    final grain = ref.watch(homeGrainProvider);

    return Semantics(
      label: l.homePeriod,
      child: Container(
        height: WoussonTheme.controlHeight - WoussonSpacing.sm,
        padding: const EdgeInsets.only(
          left: WoussonSpacing.md,
          right: WoussonSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: WoussonColors.white,
          borderRadius: WoussonRadius.controlBorder,
          border: Border.all(color: WoussonColors.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(
              Icons.calendar_today_outlined,
              size: 18,
              color: WoussonColors.bluePrimary,
            ),
            const SizedBox(width: WoussonSpacing.sm),
            DropdownButtonHideUnderline(
              child: DropdownButton<PeriodGrain>(
                value: grain,
                borderRadius: WoussonRadius.controlBorder,
                icon: const Icon(
                  Icons.keyboard_arrow_down,
                  color: WoussonColors.textMuted,
                ),
                style: text.labelMedium?.copyWith(
                  color: WoussonColors.neutralInk,
                ),
                items: <DropdownMenuItem<PeriodGrain>>[
                  for (final option in PeriodGrain.values)
                    DropdownMenuItem(
                      value: option,
                      child: Text(option.labelIn(l)),
                    ),
                ],
                onChanged: (choice) {
                  if (choice != null) {
                    ref.read(homeGrainProvider.notifier).select(choice);
                  }
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// --- Indicateurs -----------------------------------------------------------

/// L'identite d'une carte : une marque vive pour l'icone et la courbe, une
/// encre lisible pour le chiffre, un fond pale pour la pastille.
enum _Hue {
  info(WoussonColors.infoMark, WoussonColors.infoInk, WoussonColors.infoTint),
  growth(
    WoussonColors.growthMark,
    WoussonColors.positive,
    WoussonColors.growthTint,
  ),
  cost(WoussonColors.costMark, WoussonColors.costInk, WoussonColors.costTint),
  problem(
    WoussonColors.problemMark,
    WoussonColors.redAccent,
    WoussonColors.problemTint,
  ),
  secondary(
    WoussonColors.secondaryMark,
    WoussonColors.secondaryInk,
    WoussonColors.secondaryTint,
  );

  const _Hue(this.mark, this.ink, this.tint);

  final Color mark;
  final Color ink;
  final Color tint;
}

typedef _Kpi = ({
  String? value,
  String? caption,

  /// Une valeur negative se lit en rouge, courbe comprise.
  bool negative,
  double? change,
  String comparison,
  List<double>? spark,
});

/// Un indicateur : pastille, libelle, grand chiffre, variation.
class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.icon,
    required this.hue,
    required this.label,
    required this.data,
    required this.onTap,
    this.higherIsBetter = true,
    this.panel = false,
    this.valueHue,
  });

  final IconData icon;
  final _Hue hue;
  final String label;
  final AsyncValue<_Kpi> data;
  final VoidCallback onTap;

  /// Une depense ou un cout qui baisse est une bonne nouvelle : la
  /// fleche garde son sens, la couleur suit l'interet de la ferme.
  final bool higherIsBetter;

  /// Le chiffre pose sur un fond pale de la teinte.
  final bool panel;

  /// Teinte du chiffre, quand elle differe de celle de la carte : une
  /// marge positive se lit en vert, sa carte reste celle de l'argent.
  final _Hue? valueHue;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final muted = text.bodySmall?.copyWith(color: WoussonColors.textMuted);

    final body = data.when(
      loading: () => const WoussonLoader.inline(),
      error: (_, _) => Text(
        context.l10n.homeUnreadable,
        style: muted?.copyWith(color: WoussonColors.redAccent),
      ),
      data: (kpi) {
        final mark = kpi.negative ? _Hue.problem : hue;
        final ink = kpi.negative ? _Hue.problem : valueHue ?? hue;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                // Un montant retrecit plutot que de se couper : une
                // ellipse ferait lire un autre chiffre.
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      kpi.value ?? context.l10n.metricNotComputed,
                      style: text.displaySmall?.copyWith(
                        color: kpi.value == null
                            ? WoussonColors.textMuted
                            : ink.ink,
                      ),
                    ),
                  ),
                ),
                if (kpi.spark case final spark?) ...<Widget>[
                  const SizedBox(width: WoussonSpacing.sm),
                  Sparkline(values: spark, color: mark.mark),
                ],
              ],
            ),
            if (kpi.caption case final caption?) ...<Widget>[
              const SizedBox(height: WoussonSpacing.xs),
              Text(caption, style: muted),
            ],
            const SizedBox(height: WoussonSpacing.sm),
            _Change(
              change: kpi.change,
              comparison: kpi.comparison,
              higherIsBetter: higherIsBetter,
            ),
          ],
        );
      },
    );

    return WoussonCard(
      onTap: onTap,
      padding: const EdgeInsets.all(WoussonSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              _Pastille(icon: icon, hue: hue),
              const SizedBox(width: WoussonSpacing.sm + WoussonSpacing.xs),
              Expanded(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: text.labelMedium?.copyWith(
                    color: WoussonColors.textMuted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: WoussonSpacing.md),
          if (panel)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(WoussonSpacing.sm),
              decoration: BoxDecoration(
                color: hue.tint,
                borderRadius: WoussonRadius.controlBorder,
              ),
              child: body,
            )
          else
            body,
        ],
      ),
    );
  }
}

/// Une icone sur un disque pale de sa teinte.
class _Pastille extends StatelessWidget {
  const _Pastille({required this.icon, required this.hue});

  final IconData icon;
  final _Hue hue;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(color: hue.tint, shape: BoxShape.circle),
      child: Icon(icon, size: 18, color: hue.mark),
    );
  }
}

/// Un petit disque plein, devant un libelle : la teinte de sa ligne.
class _Dot extends StatelessWidget {
  const _Dot(this.hue);

  final _Hue hue;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(color: hue.mark, shape: BoxShape.circle),
    );
  }
}

/// « +8,2 % par rapport a la veille », ou l'absence de comparaison dite
/// en toutes lettres.
class _Change extends StatelessWidget {
  const _Change({
    required this.change,
    required this.comparison,
    required this.higherIsBetter,
  });

  final double? change;
  final String comparison;
  final bool higherIsBetter;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final muted = text.bodySmall?.copyWith(color: WoussonColors.textMuted);
    final value = change;
    if (value == null) {
      return Text(context.l10n.homeNoComparison, style: muted);
    }

    final rounded = double.parse(value.toStringAsFixed(1));
    final color = rounded == 0
        ? WoussonColors.textMuted
        : (rounded > 0) == higherIsBetter
        ? WoussonColors.positive
        : WoussonColors.redAccent;
    final sign = rounded > 0
        ? '+'
        : rounded < 0
        ? '−'
        : '';

    return Text.rich(
      TextSpan(
        children: <InlineSpan>[
          if (rounded != 0)
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Padding(
                padding: const EdgeInsets.only(right: WoussonSpacing.xs),
                child: Icon(
                  rounded > 0 ? Icons.arrow_upward : Icons.arrow_downward,
                  size: 14,
                  color: color,
                ),
              ),
            ),
          TextSpan(
            text: '$sign${formatDecimal(rounded.abs(), 1)} %',
            style: text.labelMedium?.copyWith(color: color),
          ),
          TextSpan(text: ' $comparison', style: muted),
        ],
      ),
    );
  }
}

/// Les œufs de la periode. En jour : ceux du dernier jour collecte,
/// compares a la veille.
class _EggsKpi extends ConsumerWidget {
  const _EggsKpi({required this.farmId});

  final String farmId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final grain = ref.watch(homeGrainProvider);
    if (grain == PeriodGrain.day) return _EggsOfDay(farmId: farmId);

    final windows = comparisonWindows(grain);
    final current = ref.watch(
      productionMetricsProvider(InsightsQuery(farmId, windows.current)),
    );
    final previous = ref.watch(
      productionMetricsProvider(InsightsQuery(farmId, windows.previous)),
    );

    return _KpiCard(
      icon: Icons.egg_outlined,
      hue: _Hue.info,
      label: l.homeEggsIn(_period(l, grain)),
      onTap: () => _open(context, ref, '/production'),
      data: current.whenData((rows) {
        final now = rows.lastOrNull;
        return (
          value: now == null ? null : formatInteger(now.totalEggs),
          caption: now == null ? null : _traysCaption(l, now.totalEggs),
          negative: false,
          change: relativeChange(
            now?.totalEggs,
            previous.value?.lastOrNull?.totalEggs,
          ),
          comparison: _flowComparison(l, grain),
          spark: null,
        );
      }),
    );
  }
}

class _EggsOfDay extends ConsumerWidget {
  const _EggsOfDay({required this.farmId});

  final String farmId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final rows = ref.watch(productionMetricsProvider(_days(farmId, _twoWeeks)));
    final i = rows.value == null ? null : lastCollectedIndex(rows.value!);

    final label = switch ((rows.value, i)) {
      (final r?, final i?) when i != r.length - 1 => l.homeEggsOn(
        shortPeriodLabel(r[i].period, PeriodGrain.day),
      ),
      _ => l.homeEggsToday,
    };

    return _KpiCard(
      icon: Icons.egg_outlined,
      hue: _Hue.info,
      label: label,
      onTap: () =>
          _open(context, ref, '/production', day: _collectedDay(rows.value, i)),
      data: rows.whenData((r) {
        final day = i == null ? null : r[i];
        final before = i != null && i > 0 && r[i - 1].collectionDays > 0
            ? r[i - 1]
            : null;
        return (
          value: day == null ? null : formatInteger(day.totalEggs),
          caption: day == null
              ? l.homeNoLayingYet
              : _traysCaption(l, day.totalEggs),
          negative: false,
          change: relativeChange(day?.totalEggs, before?.totalEggs),
          comparison: l.homeVsDayBefore,
          spark: _spark(r, (row) => row.totalEggs.toDouble()),
        );
      }),
    );
  }
}

/// Le taux de ponte de la periode. En jour : celui du dernier jour
/// collecte, compare au meme jour une semaine plus tot.
class _LayingKpi extends ConsumerWidget {
  const _LayingKpi({required this.farmId});

  final String farmId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final grain = ref.watch(homeGrainProvider);
    if (grain == PeriodGrain.day) return _LayingOfDay(farmId: farmId);

    final windows = comparisonWindows(grain);
    final current = ref.watch(
      productionMetricsProvider(InsightsQuery(farmId, windows.current)),
    );
    final previous = ref.watch(
      productionMetricsProvider(InsightsQuery(farmId, windows.previous)),
    );

    return _KpiCard(
      icon: Icons.show_chart,
      hue: _Hue.secondary,
      label: l.homeLayingRateOn(_period(l, grain)),
      onTap: () => _open(context, ref, '/production'),
      data: current.whenData((rows) {
        final rate = rows.lastOrNull?.layingRatePercent;
        return (
          value: rate == null ? null : '${formatDecimal(rate, 1)} %',
          caption: null,
          negative: false,
          change: relativeChange(
            rate,
            previous.value?.lastOrNull?.layingRatePercent,
          ),
          comparison: _flowComparison(l, grain),
          spark: null,
        );
      }),
    );
  }
}

class _LayingOfDay extends ConsumerWidget {
  const _LayingOfDay({required this.farmId});

  final String farmId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final rows = ref.watch(productionMetricsProvider(_days(farmId, _twoWeeks)));
    final i = rows.value == null ? null : lastCollectedIndex(rows.value!);
    final r = rows.value;

    final label = r == null || i == null
        ? l.prodLayingRate
        : l.homeLayingRateOn(
            i == r.length - 1
                ? l.periodToday.toLowerCase()
                : shortPeriodLabel(r[i].period, PeriodGrain.day),
          );

    return _KpiCard(
      icon: Icons.show_chart,
      hue: _Hue.secondary,
      label: label,
      onTap: () =>
          _open(context, ref, '/production', day: _collectedDay(rows.value, i)),
      data: rows.whenData((r) {
        final rate = i == null ? null : r[i].layingRatePercent;
        final weekBefore = i != null && i >= 7
            ? r[i - 7].layingRatePercent
            : null;
        return (
          value: rate == null ? null : '${formatDecimal(rate, 1)} %',
          caption: null,
          negative: false,
          change: relativeChange(rate, weekBefore),
          comparison: l.homeVsWeekBefore,
          // Un jour sans collecte reste a zero : un trou doit se voir.
          spark: _spark(r, (row) => row.layingRatePercent ?? 0),
        );
      }),
    );
  }
}

/// Pondeuses et poussins aujourd'hui, compares a l'effectif en fin de
/// periode precedente : la veille, le mois dernier ou l'annee derniere.
class _HeadcountKpi extends ConsumerWidget {
  const _HeadcountKpi({required this.farmId});

  final String farmId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final grain = ref.watch(homeGrainProvider);
    final population = ref.watch(farmPopulationProvider(farmId));
    final before = ref.watch(
      livestockMetricsProvider(InsightsQuery(farmId, previousWhole(grain))),
    );
    // La courbe ne vaut qu'en maille jour, comme celle des œufs.
    final trail = grain == PeriodGrain.day
        ? ref.watch(livestockMetricsProvider(_days(farmId, _sparkDays))).value
        : null;

    return _KpiCard(
      icon: Icons.pets_outlined,
      hue: _Hue.growth,
      label: l.homeHeadcount,
      onTap: () => context.go('/livestock'),
      data: population.whenData((p) {
        final total = p.layers + p.chicks;
        return (
          value: formatInteger(total),
          caption: l.homeLayersAndChicks(
            formatInteger(p.layers),
            formatInteger(p.chicks),
          ),
          negative: false,
          change: relativeChange(total, before.value?.lastOrNull?.closingCount),
          comparison: _stateComparison(l, grain),
          spark: trail == null
              ? null
              : <double>[for (final row in trail) row.closingCount.toDouble()],
        );
      }),
    );
  }
}

/// La marge de la periode, comparee a la precedente a duree egale.
class _MarginKpi extends ConsumerWidget {
  const _MarginKpi({required this.farmId});

  final String farmId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final grain = ref.watch(homeGrainProvider);
    final windows = comparisonWindows(grain);
    final previous = ref
        .watch(financeMetricsProvider(InsightsQuery(farmId, windows.previous)))
        .value;
    final trail = grain == PeriodGrain.day
        ? ref.watch(financeMetricsProvider(_days(farmId, _sparkDays))).value
        : null;

    return _KpiCard(
      icon: Icons.trending_up_outlined,
      hue: _Hue.cost,
      valueHue: _Hue.growth,
      label: l.homeMarginIn(_period(l, grain)),
      onTap: () => _open(context, ref, '/margins'),
      data: ref
          .watch(financeMetricsProvider(InsightsQuery(farmId, windows.current)))
          .whenData((rows) {
            final currency = _currency(ref, <String>[
              for (final row in rows) row.currency,
              for (final row in previous ?? const <FinanceMetrics>[])
                row.currency,
            ]);
            final margin = _inCurrency(
              rows,
              currency,
              (r) => r.currency,
            )?.margin;
            return (
              value: margin == null ? null : formatAmount(margin, currency!),
              caption: null,
              // Une marge negative se lit en rouge, jamais masquee ni
              // ramenee a zero.
              negative: (margin ?? 0) < 0,
              change: relativeChange(
                margin,
                _inCurrency(previous, currency, (r) => r.currency)?.margin,
              ),
              comparison: _flowComparison(l, grain),
              spark: trail == null
                  ? null
                  : <double>[
                      for (final row in trail)
                        if (row.currency == currency) row.margin,
                    ],
            );
          }),
    );
  }
}

// --- Production ------------------------------------------------------------

/// Le plus grand element de l'accueil : les œufs et la ponte.
///
/// Jour : les sept derniers jours. Mois : le mois en cours, jour par jour.
/// Annee : l'annee en cours, mois par mois.
class _ProductionCard extends ConsumerWidget {
  const _ProductionCard({required this.farmId});

  final String farmId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final text = Theme.of(context).textTheme;
    final grain = ref.watch(homeGrainProvider);
    final query = grain == PeriodGrain.day
        ? _days(farmId, 7)
        : InsightsQuery(
            farmId,
            PeriodWindow.inside(PeriodFocus.current(grain)),
          );
    final rows = ref.watch(productionMetricsProvider(query));

    Widget message(String value, Color color) => SizedBox(
      height: ProductionChart.height,
      child: Center(
        child: Text(value, style: text.bodySmall?.copyWith(color: color)),
      ),
    );

    return WoussonCard(
      title: l.homeProduction,
      subtitle: grain == PeriodGrain.day
          ? l.homeLast7Days
          : grain.currentLabelIn(l),
      trailing: _EggsTrendBadge(farmId: farmId),
      padding: const EdgeInsets.all(WoussonSpacing.md),
      onTap: () => _open(context, ref, '/production'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const ProductionChartLegend(),
          const SizedBox(height: WoussonSpacing.md),
          rows.when(
            loading: () => const SizedBox(
              height: ProductionChart.height,
              child: WoussonLoader.inline(),
            ),
            error: (_, _) => message(l.homeUnreadable, WoussonColors.redAccent),
            data: (r) => r.every((row) => row.collectionDays == 0)
                ? message(l.homeNoCollectionInWindow, WoussonColors.textMuted)
                : ProductionChart(rows: r, grain: query.window.grain),
          ),
        ],
      ),
    );
  }
}

/// « +3,1 % vs veille » : la variation des œufs que porte la carte Œufs,
/// dans l'en-tete du graphique. Rien quand il n'y a rien a comparer.
class _EggsTrendBadge extends ConsumerWidget {
  const _EggsTrendBadge({required this.farmId});

  final String farmId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final grain = ref.watch(homeGrainProvider);

    final double? change;
    if (grain == PeriodGrain.day) {
      final r = ref
          .watch(productionMetricsProvider(_days(farmId, _twoWeeks)))
          .value;
      final i = r == null ? null : lastCollectedIndex(r);
      change = r == null || i == null || i == 0 || r[i - 1].collectionDays == 0
          ? null
          : relativeChange(r[i].totalEggs, r[i - 1].totalEggs);
    } else {
      final windows = comparisonWindows(grain);
      change = relativeChange(
        ref
            .watch(
              productionMetricsProvider(InsightsQuery(farmId, windows.current)),
            )
            .value
            ?.lastOrNull
            ?.totalEggs,
        ref
            .watch(
              productionMetricsProvider(
                InsightsQuery(farmId, windows.previous),
              ),
            )
            .value
            ?.lastOrNull
            ?.totalEggs,
      );
    }
    if (change == null) return const SizedBox.shrink();

    final rounded = double.parse(change.toStringAsFixed(1));
    final hue = rounded > 0
        ? _Hue.growth
        : rounded < 0
        ? _Hue.problem
        : _Hue.info;
    final sign = rounded > 0
        ? '+'
        : rounded < 0
        ? '−'
        : '';
    final against = switch (grain) {
      PeriodGrain.day => l.homeBadgeVsDayBefore,
      PeriodGrain.month => l.homeBadgeVsLastMonth,
      PeriodGrain.year => l.homeBadgeVsLastYear,
    };

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: WoussonSpacing.sm,
        vertical: WoussonSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: hue.tint,
        borderRadius: BorderRadius.circular(WoussonRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (rounded != 0) ...<Widget>[
            Icon(
              rounded > 0 ? Icons.arrow_upward : Icons.arrow_downward,
              size: 14,
              color: hue.ink,
            ),
            const SizedBox(width: WoussonSpacing.xs),
          ],
          Text(
            '$sign${formatDecimal(rounded.abs(), 1)} % $against',
            style: Theme.of(
              context,
            ).textTheme.labelSmall?.copyWith(color: hue.ink),
          ),
        ],
      ),
    );
  }
}

// --- Argent ----------------------------------------------------------------

/// Ventes, depenses, marge et creances du mois, en une carte.
class _FinanceCard extends ConsumerWidget {
  const _FinanceCard({required this.farmId});

  final String farmId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final text = Theme.of(context).textTheme;
    final receivables = ref.watch(receivablesProvider(farmId)).value;
    final grain = ref.watch(homeGrainProvider);

    return WoussonCard(
      title: l.homeFinance,
      subtitle: grain.currentLabelIn(l),
      padding: const EdgeInsets.all(WoussonSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          ref
              .watch(
                financeMetricsProvider(
                  InsightsQuery(farmId, comparisonWindows(grain).current),
                ),
              )
              .when(
                loading: () => const WoussonLoader.inline(),
                error: (_, _) => Text(
                  l.homeUnreadable,
                  style: text.bodySmall?.copyWith(
                    color: WoussonColors.redAccent,
                  ),
                ),
                data: (rows) {
                  // Une ferme qui n'a ni vendu ni depense n'a aucune
                  // devise : la fonction ne croise que celles employees.
                  final currency = _currency(ref, rows.map((r) => r.currency));
                  if (currency == null) {
                    return Text(
                      l.finNoEntryYet,
                      style: text.bodySmall?.copyWith(
                        color: WoussonColors.textMuted,
                      ),
                    );
                  }
                  final month = rows.lastWhere((r) => r.currency == currency);
                  // Creances : un ETAT, pas un flux du mois. Ce qui reste du
                  // ne s'efface pas avec le calendrier.
                  final owed = receivables
                      ?.where((b) => b.currency == currency)
                      .fold<double>(0, (sum, b) => sum + b.outstanding);

                  return Column(
                    children: <Widget>[
                      _MoneyLine(
                        label: l.finSales,
                        hue: _Hue.growth,
                        value: formatAmount(month.sales, currency),
                        onTap: () => _open(context, ref, '/sales'),
                      ),
                      _moneyDivider,
                      _MoneyLine(
                        label: l.finExpenses,
                        hue: _Hue.cost,
                        value: formatAmount(month.expenses, currency),
                        onTap: () => _open(context, ref, '/expenses'),
                      ),
                      _moneyDivider,
                      _MoneyLine(
                        label: l.finMargin,
                        value: formatAmount(month.margin, currency),
                        // Le signe decide : une marge positive ne se lit
                        // jamais en rouge.
                        hue: month.margin < 0 ? _Hue.problem : _Hue.growth,
                        strong: true,
                        onTap: () => _open(context, ref, '/margins'),
                      ),
                      _moneyDivider,
                      _MoneyLine(
                        label: l.finReceivablesTotal,
                        value: owed == null
                            ? l.metricNotComputed
                            : formatAmount(owed, currency),
                        hue: _Hue.info,
                        onTap: () => _open(context, ref, '/receivables'),
                      ),
                    ],
                  );
                },
              ),
          const SizedBox(height: WoussonSpacing.sm),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => _open(context, ref, '/margins'),
              iconAlignment: IconAlignment.end,
              icon: const Icon(Icons.chevron_right, size: 18),
              label: Text(l.homeSeeDetail),
            ),
          ),
        ],
      ),
    );
  }
}

/// Un filet tres leger entre deux lignes d'argent.
const Widget _moneyDivider = Divider(height: 1, color: WoussonColors.border);

class _MoneyLine extends StatelessWidget {
  const _MoneyLine({
    required this.label,
    required this.value,
    required this.onTap,
    required this.hue,
    this.strong = false,
  });

  final String label;
  final String value;
  final VoidCallback onTap;
  final _Hue hue;

  /// La ligne qui compte : chiffre plus grand, fond pale de l'argent.
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Ink(
      decoration: BoxDecoration(
        color: strong ? WoussonColors.costTint : null,
        borderRadius: WoussonRadius.controlBorder,
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: WoussonRadius.controlBorder,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: WoussonTheme.minimumTouchTarget,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: WoussonSpacing.sm),
            child: Row(
              children: <Widget>[
                _Dot(hue),
                const SizedBox(width: WoussonSpacing.sm),
                Expanded(
                  child: Text(
                    label,
                    style: text.bodyMedium?.copyWith(
                      color: WoussonColors.textMuted,
                    ),
                  ),
                ),
                const SizedBox(width: WoussonSpacing.sm),
                Flexible(
                  // Le montant se cale a droite : sans Align, il se posait au
                  // debut de sa moitie de ligne, a une hauteur differente
                  // pour chaque montant.
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        value,
                        style: (strong ? text.titleMedium : text.labelLarge)
                            ?.copyWith(color: hue.ink),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// --- A surveiller ----------------------------------------------------------

/// Les alertes non lues, trois au plus. La cloche garde la liste entiere.
class _WatchCard extends ConsumerWidget {
  const _WatchCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final text = Theme.of(context).textTheme;

    return WoussonCard(
      title: l.homeToWatch,
      padding: const EdgeInsets.all(WoussonSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          ref
              .watch(notificationsProvider)
              .when(
                loading: () => const WoussonLoader.inline(),
                error: (_, _) => Text(
                  l.homeUnreadable,
                  style: text.bodySmall?.copyWith(
                    color: WoussonColors.redAccent,
                  ),
                ),
                data: (all) {
                  final unread = all.where((n) => n.isUnread).take(3).toList();
                  if (unread.isEmpty) {
                    return _StateBlock(
                      hue: _Hue.growth,
                      icon: Icons.check_circle_outline,
                      title: l.homeNothingToWatch,
                    );
                  }
                  return Column(
                    children: <Widget>[
                      for (var i = 0; i < unread.length; i++) ...<Widget>[
                        if (i > 0) const SizedBox(height: WoussonSpacing.sm),
                        _StateBlock(
                          hue: _severity(unread[i].kind),
                          icon: unread[i].kind.icon,
                          title: unread[i].title,
                          body: unread[i].body,
                          onTap: () => context.go('/notifications'),
                        ),
                      ],
                    ],
                  );
                },
              ),
          const SizedBox(height: WoussonSpacing.sm),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => context.go('/notifications'),
              iconAlignment: IconAlignment.end,
              icon: const Icon(Icons.chevron_right, size: 18),
              label: Text(l.homeSeeAlerts),
            ),
          ),
        ],
      ),
    );
  }
}

/// Une creance en retard est de l'argent qui manque : rouge. Un stock bas
/// ou une collecte absente attendent un geste : orange.
_Hue _severity(NotificationKind kind) => switch (kind) {
  NotificationKind.receivableOverdue => _Hue.problem,
  NotificationKind.inventoryLow ||
  NotificationKind.collectionMissing => _Hue.cost,
};

/// Un etat pose sur le fond pale de sa teinte : l'icone et le titre dans
/// son encre, le detail en gris.
class _StateBlock extends StatelessWidget {
  const _StateBlock({
    required this.hue,
    required this.icon,
    required this.title,
    this.body,
    this.onTap,
  });

  final _Hue hue;
  final IconData icon;
  final String title;
  final String? body;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Ink(
      decoration: BoxDecoration(
        color: hue.tint,
        borderRadius: WoussonRadius.cardBorder,
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: WoussonRadius.cardBorder,
        child: Padding(
          padding: const EdgeInsets.all(WoussonSpacing.sm + WoussonSpacing.xs),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(icon, size: 20, color: hue.ink),
              const SizedBox(width: WoussonSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      style: (body == null ? text.bodyMedium : text.titleSmall)
                          ?.copyWith(color: hue.ink),
                    ),
                    if (body case final body?)
                      Text(
                        body,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall?.copyWith(
                          color: WoussonColors.textMuted,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// --- Elevage ---------------------------------------------------------------

/// L'effectif par categorie et les morts du mois, en quatre colonnes egales.
class _LivestockCard extends ConsumerWidget {
  const _LivestockCard({required this.farmId, required this.compact});

  final String farmId;

  /// Sur telephone, deux colonnes au lieu de quatre.
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final population = ref.watch(farmPopulationProvider(farmId));
    final grain = ref.watch(homeGrainProvider);
    final period = ref.watch(
      livestockMetricsProvider(
        InsightsQuery(farmId, comparisonWindows(grain).current),
      ),
    );

    String? count(int? Function() read) => switch (read()) {
      final n? => formatInteger(n),
      null => null,
    };

    final figures = <Widget>[
      _Figure(
        hue: _Hue.info,
        label: l.homeHeadcount,
        value: population.whenData((p) => count(() => p.layers + p.chicks)),
        caption: l.homeLayersPlusChicks,
      ),
      _Figure(
        hue: _Hue.secondary,
        label: l.catLayers,
        value: population.whenData((p) => count(() => p.layers)),
        caption: l.homeLaying,
      ),
      _Figure(
        hue: _Hue.growth,
        label: l.catChicks,
        value: population.whenData((p) => count(() => p.chicks)),
        caption: l.homeRearing,
      ),
      _Figure(
        hue: _Hue.problem,
        label: l.navMortality,
        value: period.whenData(
          (rows) => count(
            () => rows.fold<int>(0, (sum, row) => sum + row.mortalities),
          ),
        ),
        caption: l.homeDeathsIn(_period(l, grain)),
      ),
    ];

    Widget line(List<Widget> cells) => IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (var i = 0; i < cells.length; i++) ...<Widget>[
            if (i > 0)
              const VerticalDivider(
                width: WoussonSpacing.lg,
                color: WoussonColors.border,
              ),
            Expanded(child: cells[i]),
          ],
        ],
      ),
    );

    return WoussonCard(
      title: l.homeLivestock,
      padding: const EdgeInsets.all(WoussonSpacing.md),
      onTap: () => context.go('/livestock'),
      child: compact
          ? Column(
              children: <Widget>[
                line(figures.sublist(0, 2)),
                const SizedBox(height: WoussonSpacing.md),
                line(figures.sublist(2)),
              ],
            )
          : line(figures),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({
    required this.hue,
    required this.label,
    required this.value,
    required this.caption,
  });

  final _Hue hue;
  final String label;
  final AsyncValue<String?> value;
  final String caption;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final muted = text.bodySmall?.copyWith(color: WoussonColors.textMuted);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            _Dot(hue),
            const SizedBox(width: WoussonSpacing.xs + 2),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.labelMedium?.copyWith(
                  color: WoussonColors.textMuted,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: WoussonSpacing.xs),
        value.when(
          loading: () => const WoussonLoader.inline(),
          error: (_, _) => Text(
            context.l10n.homeUnreadable,
            style: muted?.copyWith(color: WoussonColors.redAccent),
          ),
          data: (v) => FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              v ?? context.l10n.metricNotComputed,
              style: text.headlineMedium?.copyWith(
                color: v == null ? WoussonColors.textMuted : hue.ink,
              ),
            ),
          ),
        ),
        Text(caption, style: muted),
      ],
    );
  }
}

// --- Cout d'une alveole ----------------------------------------------------

/// Le cout de production d'une alveole sur la periode, compare a la
/// precedente a duree egale.
///
/// Il ne porte que les depenses pondeuses et communes : l'elevage des
/// poussins s'affiche a cote, dans Marges.
class _TrayCostCard extends ConsumerWidget {
  const _TrayCostCard({required this.farmId});

  final String farmId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final grain = ref.watch(homeGrainProvider);
    final windows = comparisonWindows(grain);
    final previous = ref
        .watch(productionCostProvider(InsightsQuery(farmId, windows.previous)))
        .value;

    return _KpiCard(
      icon: Icons.egg_outlined,
      hue: _Hue.cost,
      panel: true,
      label: l.homeTrayCostIn(_period(l, grain)),
      higherIsBetter: false,
      onTap: () => _open(context, ref, '/margins'),
      data: ref
          .watch(productionCostProvider(InsightsQuery(farmId, windows.current)))
          .whenData((rows) {
            final currency = _currency(ref, <String>[
              for (final row in rows) row.currency,
              for (final row in previous ?? const <ProductionCostMetrics>[])
                row.currency,
            ]);
            final cost = _inCurrency(
              rows,
              currency,
              (r) => r.currency,
            )?.costPerTray;
            return (
              value: cost == null ? null : formatAmount(cost, currency!),
              caption: null,
              negative: false,
              change: relativeChange(
                cost,
                _inCurrency(previous, currency, (r) => r.currency)?.costPerTray,
              ),
              comparison: _flowComparison(l, grain),
              spark: null,
            );
          }),
    );
  }
}

// --- Dernieres activites ---------------------------------------------------

class _ActivityCard extends ConsumerWidget {
  const _ActivityCard({required this.farmId});

  final String farmId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final text = Theme.of(context).textTheme;

    return WoussonCard(
      title: l.homeActivities,
      padding: const EdgeInsets.all(WoussonSpacing.md),
      child: ref
          .watch(homeActivityProvider(farmId))
          .when(
            loading: () => const WoussonLoader.inline(),
            error: (_, _) => Text(
              l.homeUnreadable,
              style: text.bodySmall?.copyWith(color: WoussonColors.redAccent),
            ),
            data: (activities) => activities.isEmpty
                ? Text(
                    l.homeNoActivity,
                    style: text.bodySmall?.copyWith(
                      color: WoussonColors.textMuted,
                    ),
                  )
                : Column(
                    children: <Widget>[
                      for (var i = 0; i < activities.length; i++)
                        _ActivityLine(
                          activity: activities[i],
                          last: i == activities.length - 1,
                        ),
                    ],
                  ),
          ),
    );
  }
}

/// Une ligne du fil, avec son point et le trait qui mene a la suivante.
class _ActivityLine extends StatelessWidget {
  const _ActivityLine({required this.activity, required this.last});

  final HomeActivity activity;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final text = Theme.of(context).textTheme;

    final (title, value, tone, path, hue) = switch (activity) {
      CollectionActivity(:final collection) => (
        l.homeActCollection,
        l.homeEggsCount(formatInteger(collection.totalEggs)),
        null,
        '/production',
        _Hue.info,
      ),
      LivestockActivity(:final event) => (
        '${eventLabel(event, l)}, ${event.category.manyIn(l)}',
        '${event.type.isEntry ? '+' : '−'}${formatInteger(event.quantity)}',
        event.type.isEntry ? WoussonColors.positive : WoussonColors.redAccent,
        '/livestock',
        _Hue.secondary,
      ),
      StockActivity(:final movement, :final item) => (
        item == null
            ? movement.type.labelIn(l)
            : '${movement.type.labelIn(l)}, ${item.name}',
        '${formatQuantity(movement.quantity)} ${item?.unit ?? ''}'.trim(),
        null,
        '/inventory',
        // Un arrivage d'aliment nourrit la production : vert. Tout
        // autre mouvement de stock est un cout ou une sortie : orange.
        movement.type == InventoryMovementType.purchase &&
                item?.category == InventoryCategory.feed
            ? _Hue.growth
            : _Hue.cost,
      ),
    };

    return InkWell(
      onTap: () => context.go(path),
      borderRadius: WoussonRadius.controlBorder,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SizedBox(
              width: WoussonSpacing.md,
              child: Column(
                children: <Widget>[
                  const SizedBox(height: WoussonSpacing.xs + 2),
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: WoussonColors.white,
                      shape: BoxShape.circle,
                      border: Border.all(color: hue.mark, width: 2),
                    ),
                  ),
                  if (!last)
                    const Expanded(
                      child: VerticalDivider(
                        width: 2,
                        thickness: 1.5,
                        color: WoussonColors.border,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: WoussonSpacing.sm),
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(bottom: last ? 0 : WoussonSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleSmall?.copyWith(
                        color: WoussonColors.neutralInk,
                      ),
                    ),
                    Text(
                      _dayLabel(context, activity.day),
                      style: text.bodySmall?.copyWith(
                        color: WoussonColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: WoussonSpacing.sm),
            Text(
              value,
              style: text.labelLarge?.copyWith(
                color: tone ?? WoussonColors.neutralInk,
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _dayLabel(BuildContext context, DateTime day) {
    final l = context.l10n;
    final today = _today();
    final date = DateTime(day.year, day.month, day.day);
    if (date == today) return l.periodToday;
    if (date == PeriodGrain.day.shift(today, -1)) return l.homeYesterday;
    return DateFormat.MMMd(
      Localizations.localeOf(context).toLanguageTag(),
    ).format(date);
  }
}
