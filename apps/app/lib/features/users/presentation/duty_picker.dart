import 'package:flutter/material.dart';

import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/i18n/l10n.dart';
import '../../../core/permissions/roles.dart';

/// Libelle d'un bloc de gestes (ADR-027).
String dutyLabel(MemberDuty duty, AppLocalizations l) => switch (duty) {
  MemberDuty.collection => l.dutyCollection,
  MemberDuty.inventory => l.dutyInventory,
  MemberDuty.sales => l.dutySales,
  MemberDuty.expenses => l.dutyExpenses,
};

/// Choix des blocs de gestes d'un membre.
///
/// UN BLOC S'ATTRIBUE EN ENTIER : une puce par bloc, pas une case par
/// geste. Ce qu'un bloc ouvre est fixe dans `PermissionMatrix`, et c'est
/// PostgreSQL qui l'applique.
class DutyPicker extends StatelessWidget {
  const DutyPicker({
    required this.selected,
    required this.onChanged,
    super.key,
  });

  final Set<MemberDuty> selected;

  /// `null` rend les puces inactives, le temps d'un enregistrement.
  final ValueChanged<Set<MemberDuty>>? onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hint = theme.textTheme.bodySmall?.copyWith(
      color: WoussonColors.blueLight,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          context.l10n.dutiesTitle,
          style: theme.textTheme.labelSmall?.copyWith(
            color: WoussonColors.blueLight,
          ),
        ),
        const SizedBox(height: WoussonSpacing.xs),
        Text(context.l10n.dutiesHint, style: hint),
        const SizedBox(height: WoussonSpacing.sm),
        Wrap(
          spacing: WoussonSpacing.sm,
          runSpacing: WoussonSpacing.sm,
          children: <Widget>[
            for (final duty in MemberDuty.values)
              FilterChip(
                label: Text(dutyLabel(duty, context.l10n)),
                selected: selected.contains(duty),
                onSelected: onChanged == null
                    ? null
                    : (on) => onChanged!(
                        on
                            ? <MemberDuty>{...selected, duty}
                            : (<MemberDuty>{...selected}..remove(duty)),
                      ),
              ),
          ],
        ),
        if (selected.isEmpty) ...<Widget>[
          const SizedBox(height: WoussonSpacing.xs),
          Text(context.l10n.dutiesNone, style: hint),
        ],
      ],
    );
  }
}
