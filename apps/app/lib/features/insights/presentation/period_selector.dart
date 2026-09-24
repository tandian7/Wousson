import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/i18n/l10n.dart';
import '../../../shared/widgets/wousson_filter_bar.dart';
import '../../finance/domain/period_closure.dart'
    show formatLongDate, formatMonth, formatMonthName;
import '../domain/period.dart';
import 'insights_providers.dart';

/// Le filtre de periode : une pastille qui dit la periode lue, et ouvre
/// son choix.
///
/// UN SEUL GESTE POUR LES CAS COURANTS. « Mois dernier » et « Cette
/// annee » sont des raccourcis ; un mois precis se touche dans la grille.
/// Toucher un choix l'applique et ferme la feuille.
class PeriodFilter extends ConsumerWidget {
  const PeriodFilter({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final focus = ref.watch(selectedPeriodProvider);

    return WoussonFilterPill(
      icon: Icons.calendar_today_outlined,
      label: periodLabel(focus, context.l10n),
      active: !focus.isDefault(),
      onTap: () => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => const _PeriodSheet(),
      ),
    );
  }
}

/// La barre de filtres des ecrans qui n'ont que la periode.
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

    return WoussonFilterBar(
      filters: <Widget>[const PeriodFilter(), ...extra],
      trailing: trailing,
      resetTooltip: context.l10n.filtersReset,
      onReset: dirty
          ? () {
              period.reset();
              onReset?.call();
            }
          : null,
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

class _PeriodSheet extends ConsumerStatefulWidget {
  const _PeriodSheet();

  @override
  ConsumerState<_PeriodSheet> createState() => _PeriodSheetState();
}

class _PeriodSheetState extends ConsumerState<_PeriodSheet> {
  late final PeriodFocus _initial = ref.read(selectedPeriodProvider);
  late PeriodGrain _grain = _initial.grain;
  late int _year = _initial.start.year;

  void _apply(PeriodFocus focus) {
    ref.read(selectedPeriodProvider.notifier).select(focus);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final section = theme.textTheme.labelSmall?.copyWith(
      color: WoussonColors.blueLight,
    );

    final shortcuts = <(String, PeriodFocus)>[
      (l10n.periodToday, PeriodFocus(PeriodGrain.day, today)),
      (l10n.periodThisMonth, PeriodFocus(PeriodGrain.month, today)),
      (
        l10n.periodLastMonth,
        PeriodFocus(PeriodGrain.month, DateTime(now.year, now.month - 1)),
      ),
      (l10n.periodThisYear, PeriodFocus(PeriodGrain.year, today)),
      (
        l10n.periodLastYear,
        PeriodFocus(PeriodGrain.year, DateTime(now.year - 1)),
      ),
    ];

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
            Text(l10n.periodFilterTitle, style: theme.textTheme.titleMedium),
            const SizedBox(height: WoussonSpacing.md),

            Text(l10n.periodShortcuts, style: section),
            const SizedBox(height: WoussonSpacing.sm),
            Wrap(
              spacing: WoussonSpacing.sm,
              runSpacing: WoussonSpacing.sm,
              children: <Widget>[
                for (final (label, focus) in shortcuts)
                  ChoiceChip(
                    label: Text(label),
                    selected: focus == _initial,
                    onSelected: (_) => _apply(focus),
                  ),
              ],
            ),
            const SizedBox(height: WoussonSpacing.lg),

            Text(l10n.periodShowBy, style: section),
            const SizedBox(height: WoussonSpacing.sm),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<PeriodGrain>(
                segments: <ButtonSegment<PeriodGrain>>[
                  for (final grain in PeriodGrain.values)
                    ButtonSegment<PeriodGrain>(
                      value: grain,
                      label: Text(grain.labelIn(l10n)),
                    ),
                ],
                selected: <PeriodGrain>{_grain},
                showSelectedIcon: false,
                onSelectionChanged: (choice) =>
                    setState(() => _grain = choice.first),
              ),
            ),
            const SizedBox(height: WoussonSpacing.md),

            switch (_grain) {
              PeriodGrain.day => CalendarDatePicker(
                initialDate: _initial.grain == PeriodGrain.day
                    ? _initial.start
                    : today,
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
