import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/i18n/l10n.dart';
import '../../finance/domain/period_closure.dart'
    show formatLongDate, formatMonth, formatMonthName;
import '../domain/period.dart';
import 'insights_providers.dart';
import 'period_controls.dart';

/// Le filtre de periode : raccourcis, maille, et la periode lue.
///
/// [ Periode ] [ Ce mois-ci ] [ Jour | Mois | Annee ] [ < Septembre > ]
///
/// Sur une ligne des la tablette ; empile sur telephone, chaque controle
/// sur toute la largeur. Les trois controles ecrivent la meme periode
/// partagee (ADR-010) : ils ne peuvent pas se contredire.
class PeriodFilter extends ConsumerWidget {
  const PeriodFilter({
    this.extra = const <Widget>[],
    this.trailing,
    this.onReset,
    super.key,
  });

  final List<Widget> extra;
  final Widget? trailing;
  final VoidCallback? onReset;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final focus = ref.watch(selectedPeriodProvider);
    final period = ref.read(selectedPeriodProvider.notifier);

    void pick() => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _PeriodSheet(),
    );

    final reset = onReset == null
        ? null
        : IconButton(
            tooltip: context.l10n.filtersReset,
            icon: const Icon(Icons.close, color: WoussonColors.blueLight),
            onPressed: onReset,
          );

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= WoussonLayout.tabletBreakpoint;

        final dropdown = PeriodDropdown(
          focus: focus,
          onChanged: period.select,
          width: wide ? PeriodControlWidth.dropdown : null,
        );
        final toggle = ViewModeToggle(
          grain: focus.grain,
          onChanged: (grain) => period.select(withGrain(focus, grain)),
          width: wide ? PeriodControlWidth.viewMode : null,
        );
        final navigator = PeriodNavigator(
          focus: focus,
          label: periodLabel(focus, context.l10n),
          onChanged: period.select,
          onPick: pick,
          width: wide ? PeriodControlWidth.navigator : null,
        );

        if (wide) {
          return Wrap(
            spacing: WoussonSpacing.md,
            runSpacing: WoussonSpacing.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              const _Label(),
              dropdown,
              toggle,
              navigator,
              ...extra,
              ?trailing,
              ?reset,
            ],
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Expanded(child: _Label()),
                ?trailing,
                ?reset,
              ],
            ),
            const SizedBox(height: WoussonSpacing.sm),
            dropdown,
            const SizedBox(height: WoussonSpacing.sm),
            toggle,
            const SizedBox(height: WoussonSpacing.sm),
            navigator,
            if (extra.isNotEmpty) ...<Widget>[
              const SizedBox(height: WoussonSpacing.sm),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: <Widget>[
                    for (final filter in extra)
                      Padding(
                        padding: const EdgeInsets.only(
                          right: WoussonSpacing.sm,
                        ),
                        child: filter,
                      ),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// La meme periode, lue a une autre maille.
///
/// On garde le jour le plus recent de la periode lue, sans depasser
/// aujourd'hui : de « Juin » a « Jour », on lit le 30 juin ; de « Ce
/// mois-ci » a « Jour », on lit aujourd'hui.
PeriodFocus withGrain(PeriodFocus focus, PeriodGrain grain, {DateTime? now}) {
  final n = now ?? DateTime.now();
  final today = DateTime(n.year, n.month, n.day);
  final end = focus.grain.endOf(focus.start);
  return PeriodFocus(grain, end.isAfter(today) ? today : end);
}

class _Label extends StatelessWidget {
  const _Label();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const Icon(
          Icons.calendar_today_outlined,
          size: 18,
          color: WoussonColors.neutralInk,
        ),
        const SizedBox(width: WoussonSpacing.sm),
        Text(
          context.l10n.periodFilterTitle,
          style: Theme.of(
            context,
          ).textTheme.labelLarge?.copyWith(color: WoussonColors.neutralInk),
        ),
      ],
    );
  }
}

/// La barre de filtres des ecrans qui lisent une periode.
class PeriodFilterBar extends ConsumerWidget {
  const PeriodFilterBar({
    this.extra = const <Widget>[],
    this.onReset,
    this.trailing,
    super.key,
  });

  /// Filtres propres a l'ecran, apres la periode.
  final List<Widget> extra;

  /// Remet a zero les filtres de [extra] ; null s'ils sont deja a zero.
  final VoidCallback? onReset;

  /// Un etat de l'ecran, a droite des filtres : le direct, par exemple.
  final Widget? trailing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final focus = ref.watch(selectedPeriodProvider);
    final period = ref.read(selectedPeriodProvider.notifier);
    final dirty = !focus.isDefault() || onReset != null;

    return Material(
      color: WoussonColors.white,
      child: Container(
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: WoussonColors.blueLight2)),
        ),
        padding: const EdgeInsets.all(WoussonSpacing.md),
        child: PeriodFilter(
          extra: extra,
          trailing: trailing,
          onReset: dirty
              ? () {
                  period.reset();
                  onReset?.call();
                }
              : null,
        ),
      ),
    );
  }
}

/// « 24 septembre 2026 », « Septembre 2026 », « Année 2026 ».
String periodLabel(PeriodFocus focus, AppLocalizations l) =>
    switch (focus.grain) {
      PeriodGrain.day => formatLongDate(focus.start),
      PeriodGrain.month => _capitalized(formatMonth(focus.start)),
      PeriodGrain.year => l.periodYearLabel(focus.start.year),
    };

String _capitalized(String text) =>
    text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);

/// Le choix precis, a la maille en cours : un jour dans le calendrier, un
/// mois dans la grille, une annee dans la liste.
class _PeriodSheet extends ConsumerStatefulWidget {
  const _PeriodSheet();

  @override
  ConsumerState<_PeriodSheet> createState() => _PeriodSheetState();
}

class _PeriodSheetState extends ConsumerState<_PeriodSheet> {
  late final PeriodFocus _initial = ref.read(selectedPeriodProvider);
  late int _year = _initial.start.year;

  void _apply(PeriodFocus focus) {
    ref.read(selectedPeriodProvider.notifier).select(focus);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          WoussonSpacing.lg,
          0,
          WoussonSpacing.lg,
          WoussonSpacing.lg,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(context.l10n.periodPick, style: theme.textTheme.titleMedium),
            const SizedBox(height: WoussonSpacing.md),
            switch (_initial.grain) {
              PeriodGrain.day => CalendarDatePicker(
                initialDate: _initial.start,
                firstDate: DateTime(now.year - 10),
                lastDate: today,
                onDateChanged: (day) =>
                    _apply(PeriodFocus(PeriodGrain.day, day)),
              ),
              PeriodGrain.month => _MonthGrid(
                year: _year,
                today: today,
                selected: _initial,
                onYear: (year) => setState(() => _year = year),
                onPick: _apply,
              ),
              PeriodGrain.year => Wrap(
                spacing: WoussonSpacing.sm,
                runSpacing: WoussonSpacing.sm,
                children: <Widget>[
                  for (var y = now.year; y > now.year - 10; y--)
                    ChoiceChip(
                      label: Text('$y'),
                      selected:
                          _initial ==
                          PeriodFocus(PeriodGrain.year, DateTime(y)),
                      onSelected: (_) =>
                          _apply(PeriodFocus(PeriodGrain.year, DateTime(y))),
                    ),
                ],
              ),
            },
          ],
        ),
      ),
    );
  }
}

/// Douze mois d'une annee. Les mois a venir sont grises.
class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.year,
    required this.today,
    required this.selected,
    required this.onYear,
    required this.onPick,
  });

  final int year;
  final DateTime today;
  final PeriodFocus selected;
  final ValueChanged<int> onYear;
  final ValueChanged<PeriodFocus> onPick;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    return Column(
      children: <Widget>[
        Row(
          children: <Widget>[
            IconButton(
              tooltip: l10n.periodPrevious,
              icon: const Icon(Icons.chevron_left),
              onPressed: () => onYear(year - 1),
            ),
            Expanded(
              child: Text(
                '$year',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            IconButton(
              tooltip: l10n.periodNext,
              icon: const Icon(Icons.chevron_right),
              onPressed: year < today.year ? () => onYear(year + 1) : null,
            ),
          ],
        ),
        const SizedBox(height: WoussonSpacing.sm),
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: WoussonSpacing.sm,
          crossAxisSpacing: WoussonSpacing.sm,
          childAspectRatio: 2.6,
          children: <Widget>[
            for (var m = 1; m <= 12; m++)
              _MonthCell(
                label: _capitalized(formatMonthName(m)),
                selected:
                    selected ==
                    PeriodFocus(PeriodGrain.month, DateTime(year, m)),
                onTap: DateTime(year, m).isAfter(today)
                    ? null
                    : () => onPick(
                        PeriodFocus(PeriodGrain.month, DateTime(year, m)),
                      ),
              ),
          ],
        ),
      ],
    );
  }
}

class _MonthCell extends StatelessWidget {
  const _MonthCell({required this.label, required this.selected, this.onTap});

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  // PAS UN BOUTON MATERIAL : son rembourrage laisse cinquante pixels au mot
  // sur un telephone, et « Septembre » n'y tient pas.
  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final foreground = selected
        ? WoussonColors.white
        : enabled
        ? WoussonColors.neutralInk
        : WoussonColors.blueLight2;

    return Material(
      color: selected ? WoussonColors.bluePrimary : WoussonColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: WoussonRadius.controlBorder,
        side: BorderSide(
          color: selected
              ? WoussonColors.bluePrimary
              : WoussonColors.blueLight2,
        ),
      ),
      child: InkWell(
        borderRadius: WoussonRadius.controlBorder,
        onTap: onTap,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: WoussonSpacing.xs),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: Theme.of(
                  context,
                ).textTheme.labelLarge?.copyWith(color: foreground),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
