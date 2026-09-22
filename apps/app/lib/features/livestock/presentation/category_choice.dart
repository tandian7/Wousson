import 'package:flutter/material.dart';

import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/i18n/l10n.dart';
import '../domain/livestock_category.dart';

/// Choix entre poussins et pondeuses.
///
/// [sharedLabel] ajoute une option qui vaut `null` : « Commune », pour une
/// depense qui ne se rattache a aucune categorie.
class CategoryChoice extends StatelessWidget {
  const CategoryChoice({
    required this.value,
    required this.onChanged,
    this.label,
    this.sharedLabel,
    this.enabled = true,
    super.key,
  });

  final LivestockCategory? value;
  final ValueChanged<LivestockCategory?> onChanged;

  /// `null` : « Catégorie », dans la langue de l'interface.
  final String? label;
  final String? sharedLabel;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final shared = sharedLabel;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label ?? context.l10n.catLabel,
          style: theme.textTheme.labelSmall?.copyWith(
            color: WoussonColors.blueLight,
          ),
        ),
        const SizedBox(height: WoussonSpacing.sm),
        Wrap(
          spacing: WoussonSpacing.sm,
          runSpacing: WoussonSpacing.sm,
          children: <Widget>[
            for (final category in const <LivestockCategory>[
              LivestockCategory.layer,
              LivestockCategory.chick,
            ])
              ChoiceChip(
                label: Text(category.labelIn(context.l10n)),
                selected: value == category,
                onSelected: enabled ? (_) => onChanged(category) : null,
              ),
            if (shared != null)
              ChoiceChip(
                label: Text(shared),
                selected: value == null,
                onSelected: enabled ? (_) => onChanged(null) : null,
              ),
          ],
        ),
      ],
    );
  }
}
