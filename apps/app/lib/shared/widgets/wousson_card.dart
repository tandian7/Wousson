import 'package:flutter/material.dart';

import '../../app/theme/wousson_colors.dart';
import '../../app/theme/wousson_theme.dart';

/// Carte.
///
/// `docs/design-system.md` : coins legerement arrondis, ombres tres
/// discretes, bordures fines, beaucoup d'espace blanc. Ici, pas d'ombre du
/// tout : une bordure fine suffit a separer, et elle reste lisible en
/// plein soleil, ce qui n'est pas le cas d'une ombre.
class WoussonCard extends StatelessWidget {
  const WoussonCard({
    required this.child,
    this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.selected = false,
    this.emphasis = WoussonCardEmphasis.neutral,
    this.padding = const EdgeInsets.all(WoussonSpacing.md),
    super.key,
  });

  final Widget child;
  final String? title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;

  /// Etat selectionne, par exemple dans une liste de choix.
  final bool selected;

  final WoussonCardEmphasis emphasis;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final border = switch (emphasis) {
      WoussonCardEmphasis.neutral =>
        selected ? WoussonColors.bluePrimary : WoussonColors.border,
      WoussonCardEmphasis.alert => WoussonColors.redLight,
    };
    final background = switch (emphasis) {
      WoussonCardEmphasis.neutral =>
        selected ? WoussonColors.blueLightest : WoussonColors.white,
      WoussonCardEmphasis.alert => WoussonColors.redLightest,
    };

    final content = Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (title != null || leading != null || trailing != null)
            _Header(
              title: title,
              subtitle: subtitle,
              leading: leading,
              trailing: trailing,
            ),
          if (title != null) const SizedBox(height: WoussonSpacing.sm),
          child,
        ],
      ),
    );

    return DecoratedBox(
      decoration: const BoxDecoration(
        borderRadius: WoussonRadius.cardBorder,
        boxShadow: WoussonShadows.card,
      ),
      child: Material(
        color: background,
        // `shape` porte deja le rayon : Material refuse les deux a la fois.
        shape: RoundedRectangleBorder(
          borderRadius: WoussonRadius.cardBorder,
          side: BorderSide(color: border, width: selected ? 2 : 1),
        ),
        child: onTap == null
            ? content
            : InkWell(
                onTap: onTap,
                borderRadius: WoussonRadius.cardBorder,
                child: content,
              ),
      ),
    );
  }
}

/// Ton d'une carte.
enum WoussonCardEmphasis {
  neutral,

  /// Reserve a ce qui demande une attention immediate. Le rouge n'est
  /// jamais decoratif.
  alert,
}

class _Header extends StatelessWidget {
  const _Header({this.title, this.subtitle, this.leading, this.trailing});

  final String? title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (leading != null) ...<Widget>[
          leading!,
          const SizedBox(width: WoussonSpacing.sm),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (title != null)
                Text(title!, style: theme.textTheme.titleSmall),
              if (subtitle != null)
                Text(
                  subtitle!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: WoussonColors.textMuted,
                  ),
                ),
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }
}
