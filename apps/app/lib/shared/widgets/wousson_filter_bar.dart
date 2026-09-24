import 'package:flutter/material.dart';

import '../../app/theme/wousson_colors.dart';
import '../../app/theme/wousson_theme.dart';

/// Barre de filtres, fixee en haut d'un ecran de liste ou d'indicateurs.
///
/// UN FILTRE SE VOIT. Chaque pastille dit sa valeur courante ; une
/// pastille qui s'ecarte du reglage par defaut passe en ton actif, et la
/// croix remet tout a zero d'un geste. Les pastilles defilent sur le cote :
/// rien ne deborde a 360 px.
class WoussonFilterBar extends StatelessWidget {
  const WoussonFilterBar({
    required this.filters,
    this.onReset,
    this.resetTooltip,
    this.trailing,
    super.key,
  });

  final List<Widget> filters;

  /// Un etat de l'ecran qui n'est pas un filtre : le direct, par exemple.
  final Widget? trailing;

  /// Absent quand tout est au reglage par defaut : la croix n'a alors rien
  /// a effacer.
  final VoidCallback? onReset;
  final String? resetTooltip;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: WoussonColors.white,
      child: Container(
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: WoussonColors.blueLight2)),
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: WoussonSpacing.md,
          vertical: WoussonSpacing.sm,
        ),
        child: Row(
          children: <Widget>[
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: <Widget>[
                    for (final filter in filters)
                      Padding(
                        padding: const EdgeInsets.only(
                          right: WoussonSpacing.sm,
                        ),
                        child: filter,
                      ),
                  ],
                ),
              ),
            ),
            if (trailing != null) ...<Widget>[
              const SizedBox(width: WoussonSpacing.sm),
              trailing!,
            ],
            if (onReset != null)
              IconButton(
                tooltip: resetTooltip,
                icon: const Icon(Icons.close, color: WoussonColors.blueLight),
                onPressed: onReset,
              ),
          ],
        ),
      ),
    );
  }
}

/// Une pastille de filtre : une icone, la valeur courante, et la fleche
/// qui annonce un choix.
class WoussonFilterPill extends StatelessWidget {
  const WoussonFilterPill({
    required this.label,
    required this.onTap,
    this.icon,
    this.active = false,
    super.key,
  });

  final String label;
  final VoidCallback onTap;
  final IconData? icon;

  /// Ecarte du reglage par defaut.
  final bool active;

  @override
  Widget build(BuildContext context) {
    final foreground = active
        ? WoussonColors.bluePrimary
        : WoussonColors.neutralInk;

    return Material(
      color: active ? WoussonColors.blueLightest : WoussonColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.all(
          Radius.circular(WoussonRadius.sheet * 2),
        ),
        side: BorderSide(
          color: active ? WoussonColors.bluePrimary : WoussonColors.blueLight2,
        ),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 40),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: WoussonSpacing.md),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (icon != null) ...<Widget>[
                  Icon(icon, size: 18, color: foreground),
                  const SizedBox(width: WoussonSpacing.xs),
                ],
                Text(
                  label,
                  style: Theme.of(
                    context,
                  ).textTheme.labelLarge?.copyWith(color: foreground),
                ),
                Icon(Icons.arrow_drop_down, color: foreground),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
