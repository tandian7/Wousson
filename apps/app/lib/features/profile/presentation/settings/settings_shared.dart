import 'package:flutter/material.dart';

import '../../../../app/theme/wousson_colors.dart';
import '../../../../app/theme/wousson_theme.dart';
import '../../../../core/i18n/l10n.dart';

/// Pieces communes aux panneaux de reglages.
///
/// Elles sont ici plutot que dupliquees dans six fichiers : les panneaux
/// posent les memes questions avec la meme mise en page, et un titre de
/// section qui derive d'un panneau a l'autre se voit tout de suite.
///
/// AUCUNE PROSE. Ces widgets ne portent plus de phrase d'explication : un
/// libelle, une valeur, et rien entre les deux. Le texte explicatif
/// occupait plus de place que ce qu'il decrivait, et il finissait par se
/// lire comme du bruit, donc par ne plus se lire du tout.

/// Le titre d'un panneau.
class PanelHeader extends StatelessWidget {
  const PanelHeader({required this.title, super.key});

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: WoussonSpacing.lg),
    child: Text(title, style: Theme.of(context).textTheme.titleLarge),
  );
}

/// Un intitule de bloc a l'interieur d'un panneau.
class PanelSection extends StatelessWidget {
  const PanelSection({required this.label, super.key});

  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: WoussonSpacing.sm),
    child: Text(
      label,
      style: Theme.of(
        context,
      ).textTheme.labelSmall?.copyWith(color: WoussonColors.textMuted),
    ),
  );
}

/// Une donnee qu'on lit sans pouvoir la changer ici.
///
/// LE TIRET N'EST PAS UNE VALEUR : c'est l'absence de valeur.
class ReadOnlyField extends StatelessWidget {
  const ReadOnlyField({required this.label, required this.value, super.key});

  final String label;
  final String? value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final filled = value != null && value!.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.only(bottom: WoussonSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: WoussonColors.textMuted,
            ),
          ),
          const SizedBox(height: WoussonSpacing.xs),
          Text(
            filled ? value! : context.l10n.commonNotProvided,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: filled
                  ? WoussonColors.bluePrimary
                  : WoussonColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}
