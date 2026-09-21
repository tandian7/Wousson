import 'package:flutter/material.dart';

import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../domain/livestock_category.dart';

/// Choix de la categorie : poussins ou pondeuses.
///
/// [sharedLabel] ajoute une troisieme option qui vaut `null` -- « Commune »
/// pour une depense qui ne se rattache a aucune categorie (ADR-021). Sans
/// lui, une categorie est toujours choisie.
///
/// L'ecran decide s'il l'affiche. Une ferme qui n'eleve que des pondeuses
/// ne doit pas payer un choix de plus a chaque mortalite saisie.
class CategoryChoice extends StatelessWidget {
  const CategoryChoice({
    required this.value,
    required this.onChanged,
    this.label = 'CATÉGORIE',
    this.sharedLabel,
    this.enabled = true,
    super.key,
  });

  final LivestockCategory? value;
  final ValueChanged<LivestockCategory?> onChanged;
  final String label;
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
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: WoussonColors.blueLight,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: WoussonSpacing.sm),
        Wrap(
          spacing: WoussonSpacing.sm,
          runSpacing: WoussonSpacing.sm,
          children: <Widget>[
            // Les pondeuses d'abord : c'est la categorie de toute ferme, les
            // poussins ne sont la qu'une partie de l'annee.
            for (final category in const <LivestockCategory>[
              LivestockCategory.layer,
              LivestockCategory.chick,
            ])
              ChoiceChip(
                label: Text(category.label),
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
