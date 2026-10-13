import 'package:flutter/material.dart';

import '../../app/theme/wousson_colors.dart';
import '../../app/theme/wousson_theme.dart';
import 'wousson_button.dart';
import 'wousson_icon.dart';

/// Etat vide.
///
/// Un ecran vide doit dire trois choses : ce qui manque, pourquoi, et quoi
/// faire ensuite. « Aucune donnee » ne dit aucune des trois.
///
/// Sans marque : `wousson-logo/README.md` reserve le logo aux emplacements
/// ou il a un role.
class WoussonEmptyState extends StatelessWidget {
  const WoussonEmptyState({
    required this.title,
    required this.description,
    this.icon = Icons.inbox_outlined,
    this.glyph,
    this.actionLabel,
    this.onAction,
    super.key,
  });

  final String title;

  /// Ce que l'utilisateur peut faire, pas une reformulation du titre.
  final String description;

  final IconData icon;

  /// L'icone metier de la fonction. Elle remplace [icon].
  final WoussonGlyph? glyph;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(WoussonSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (glyph case final glyph?)
                WoussonIcon(glyph, size: 48, color: WoussonColors.textMuted)
              else
                Icon(icon, size: 48, color: WoussonColors.textMuted),
              const SizedBox(height: WoussonSpacing.md),
              Text(
                title,
                style: theme.textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: WoussonSpacing.sm),
              Text(
                description,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: WoussonColors.textMuted,
                ),
              ),
              if (actionLabel != null && onAction != null) ...<Widget>[
                const SizedBox(height: WoussonSpacing.lg),
                WoussonButton.primary(label: actionLabel!, onPressed: onAction),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
