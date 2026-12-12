import 'package:flutter/material.dart';

import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/i18n/l10n.dart';
import '../domain/period.dart';

/// Les trois controles du filtre de periode. Ils ne lisent aucun provider :
/// la periode leur est donnee, le changement remonte par un rappel.

/// Largeurs de la barre sur grand ecran. Sur telephone, chaque controle
/// prend toute la largeur.
abstract final class PeriodControlWidth {
  const PeriodControlWidth._();

  static const double dropdown = 250;
  static const double viewMode = 360;
  static const double navigator = 300;
}

const Duration _transition = Duration(milliseconds: 150);

/// Un raccourci : une periode nommee, relative a aujourd'hui.
enum PeriodShortcut {
  today(Icons.today_outlined),
  thisMonth(Icons.calendar_view_month_outlined),
  lastMonth(Icons.history_outlined),
  thisYear(Icons.date_range_outlined),
  lastYear(Icons.history_outlined);

  const PeriodShortcut(this.icon);

  final IconData icon;

  PeriodFocus focus({DateTime? now}) {
    final n = now ?? DateTime.now();
    final today = DateTime(n.year, n.month, n.day);
    return switch (this) {
      PeriodShortcut.today => PeriodFocus(PeriodGrain.day, today),
      PeriodShortcut.thisMonth => PeriodFocus(PeriodGrain.month, today),
      PeriodShortcut.lastMonth => PeriodFocus(
        PeriodGrain.month,
        DateTime(n.year, n.month - 1),
      ),
      PeriodShortcut.thisYear => PeriodFocus(PeriodGrain.year, today),
      PeriodShortcut.lastYear => PeriodFocus(
        PeriodGrain.year,
        DateTime(n.year - 1),
      ),
    };
  }

  String labelIn(AppLocalizations l) => switch (this) {
    PeriodShortcut.today => l.periodToday,
    PeriodShortcut.thisMonth => l.periodThisMonth,
    PeriodShortcut.lastMonth => l.periodLastMonth,
    PeriodShortcut.thisYear => l.periodThisYear,
    PeriodShortcut.lastYear => l.periodLastYear,
  };

  /// Le raccourci qui designe [focus], s'il y en a un.
  static PeriodShortcut? matching(PeriodFocus focus, {DateTime? now}) {
    for (final shortcut in values) {
      if (shortcut.focus(now: now) == focus) return shortcut;
    }
    return null;
  }
}

/// Bordure commune aux trois controles.
const BorderSide _outline = BorderSide(color: WoussonColors.border);

/// La liste des raccourcis : un bouton, et un menu flottant dessous.
///
/// Une periode qui n'est pas un raccourci, un mois de l'an dernier par
/// exemple, s'annonce « Periode personnalisee » : le navigateur, a cote,
/// dit laquelle.
class PeriodDropdown extends StatelessWidget {
  const PeriodDropdown({
    required this.focus,
    required this.onChanged,
    this.width = PeriodControlWidth.dropdown,
    super.key,
  });

  final PeriodFocus focus;
  final ValueChanged<PeriodFocus> onChanged;

  /// `null` : toute la largeur disponible.
  final double? width;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final active = PeriodShortcut.matching(focus);

    return MenuAnchor(
      alignmentOffset: const Offset(0, WoussonSpacing.xs),
      style: const MenuStyle(
        backgroundColor: WidgetStatePropertyAll(WoussonColors.white),
        surfaceTintColor: WidgetStatePropertyAll(WoussonColors.white),
        side: WidgetStatePropertyAll(_outline),
        elevation: WidgetStatePropertyAll(0),
        padding: WidgetStatePropertyAll(
          EdgeInsets.symmetric(vertical: WoussonSpacing.xs),
        ),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.all(
              Radius.circular(WoussonRadius.sheet),
            ),
          ),
        ),
      ),
      menuChildren: <Widget>[
        for (final shortcut in PeriodShortcut.values)
          _ShortcutItem(
            shortcut: shortcut,
            selected: shortcut == active,
            width: width,
            onPressed: () => onChanged(shortcut.focus()),
          ),
      ],
      builder: (context, controller, _) => SizedBox(
        width: width,
        height: WoussonTheme.controlHeight,
        child: Material(
          color: WoussonColors.white,
          shape: const RoundedRectangleBorder(
            side: _outline,
            borderRadius: BorderRadius.all(
              Radius.circular(WoussonRadius.sheet),
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () =>
                controller.isOpen ? controller.close() : controller.open(),
            hoverColor: WoussonColors.blueLightest,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: WoussonSpacing.md,
              ),
              child: Row(
                children: <Widget>[
                  Icon(
                    active?.icon ?? Icons.event_outlined,
                    size: 20,
                    color: WoussonColors.bluePrimary,
                  ),
                  const SizedBox(width: WoussonSpacing.sm),
                  Expanded(
                    child: Text(
                      active?.labelIn(l) ?? l.periodCustom,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: WoussonColors.neutralInk,
                      ),
                    ),
                  ),
                  AnimatedRotation(
                    turns: controller.isOpen ? 0.5 : 0,
                    duration: _transition,
                    child: const Icon(
                      Icons.keyboard_arrow_down,
                      color: WoussonColors.neutralInk,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Sur telephone, les raccourcis et la maille derriere un seul bouton
/// carre. Son icone est celle du raccourci actif, comme dans la liste.
class PeriodOptionsButton extends StatelessWidget {
  const PeriodOptionsButton({
    required this.focus,
    required this.onPressed,
    super.key,
  });

  final PeriodFocus focus;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final active = PeriodShortcut.matching(focus);

    return SizedBox.square(
      dimension: WoussonTheme.controlHeight,
      child: Material(
        color: WoussonColors.white,
        shape: const RoundedRectangleBorder(
          side: _outline,
          borderRadius: BorderRadius.all(Radius.circular(WoussonRadius.sheet)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Tooltip(
          message: context.l10n.periodOptions,
          child: InkWell(
            onTap: onPressed,
            hoverColor: WoussonColors.blueLightest,
            child: Center(
              child: Icon(
                active?.icon ?? Icons.event_outlined,
                size: 20,
                color: WoussonColors.bluePrimary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ShortcutItem extends StatelessWidget {
  const _ShortcutItem({
    required this.shortcut,
    required this.selected,
    required this.width,
    required this.onPressed,
  });

  final PeriodShortcut shortcut;
  final bool selected;
  final double? width;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final foreground = selected
        ? WoussonColors.bluePrimary
        : WoussonColors.neutralInk;

    return MenuItemButton(
      onPressed: onPressed,
      leadingIcon: Icon(shortcut.icon, size: 20, color: foreground),
      trailingIcon: selected
          ? const Icon(Icons.check, size: 20, color: WoussonColors.bluePrimary)
          : null,
      style: ButtonStyle(
        minimumSize: WidgetStatePropertyAll(
          Size(width ?? 0, WoussonTheme.controlHeight),
        ),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: WoussonSpacing.md),
        ),
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.hovered) ||
                  states.contains(WidgetState.focused)
              ? WoussonColors.blueLightest
              : WoussonColors.white,
        ),
        foregroundColor: WidgetStatePropertyAll(foreground),
        textStyle: WidgetStatePropertyAll(
          Theme.of(context).textTheme.titleSmall?.copyWith(
            fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
          ),
        ),
      ),
      child: Text(shortcut.labelIn(context.l10n)),
    );
  }
}

/// Jour, Mois, Annee : trois segments strictement egaux.
///
/// Chaque segment est un `Expanded` de meme poids : c'est l'equivalent de
/// `repeat(3, minmax(0, 1fr))`, le libelle ne change jamais la largeur.
class ViewModeToggle extends StatelessWidget {
  const ViewModeToggle({
    required this.grain,
    required this.onChanged,
    this.width = PeriodControlWidth.viewMode,
    super.key,
  });

  final PeriodGrain grain;
  final ValueChanged<PeriodGrain> onChanged;
  final double? width;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: WoussonTheme.controlHeight,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: WoussonColors.white,
          border: Border.fromBorderSide(_outline),
          borderRadius: const BorderRadius.all(
            Radius.circular(WoussonRadius.sheet),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(WoussonSpacing.xs),
          child: Row(
            children: <Widget>[
              for (final option in PeriodGrain.values)
                Expanded(
                  child: _Segment(
                    label: option.labelIn(context.l10n),
                    selected: option == grain,
                    onTap: () => onChanged(option),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.all(Radius.circular(WoussonRadius.card));

    return Semantics(
      button: true,
      selected: selected,
      child: AnimatedContainer(
        duration: _transition,
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          color: selected ? WoussonColors.bluePrimary : WoussonColors.white,
          borderRadius: radius,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: radius,
            hoverColor: WoussonColors.blueLightest,
            onTap: selected ? null : onTap,
            child: Center(
              child: AnimatedDefaultTextStyle(
                duration: _transition,
                style: Theme.of(context).textTheme.titleSmall!.copyWith(
                  color: selected
                      ? WoussonColors.white
                      : WoussonColors.neutralInk,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                ),
                child: Text(label, maxLines: 1, overflow: TextOverflow.fade),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// ‹ Septembre 2026 › : la periode lue, et ses voisines.
///
/// La fleche suivante s'eteint sur la periode en cours : l'avenir n'a rien
/// a montrer (ADR-015). Toucher le libelle ouvre le choix precis.
class PeriodNavigator extends StatelessWidget {
  const PeriodNavigator({
    required this.focus,
    required this.label,
    required this.onChanged,
    this.onPick,
    this.width = PeriodControlWidth.navigator,
    super.key,
  });

  final PeriodFocus focus;
  final String label;
  final ValueChanged<PeriodFocus> onChanged;

  /// Ouvre le choix d'une date, d'un mois ou d'une annee precise.
  final VoidCallback? onPick;
  final double? width;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;

    return SizedBox(
      width: width,
      height: WoussonTheme.controlHeight,
      child: Material(
        color: WoussonColors.white,
        shape: const StadiumBorder(side: _outline),
        clipBehavior: Clip.antiAlias,
        child: Row(
          children: <Widget>[
            _Arrow(
              icon: Icons.chevron_left,
              tooltip: l.periodPrevious,
              onPressed: () => onChanged(focus.previous),
            ),
            Expanded(
              child: Tooltip(
                message: l.periodPick,
                child: InkWell(
                  onTap: onPick,
                  hoverColor: WoussonColors.blueLightest,
                  child: Center(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: WoussonColors.neutralInk,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            _Arrow(
              icon: Icons.chevron_right,
              tooltip: l.periodNext,
              onPressed: focus.isCurrent() ? null : () => onChanged(focus.next),
            ),
          ],
        ),
      ),
    );
  }
}

class _Arrow extends StatelessWidget {
  const _Arrow({required this.icon, required this.tooltip, this.onPressed});

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: WoussonTheme.controlHeight,
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        icon: Icon(icon),
        color: WoussonColors.bluePrimary,
        disabledColor: WoussonColors.border,
        hoverColor: WoussonColors.blueLightest,
      ),
    );
  }
}
