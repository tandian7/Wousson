import 'package:flutter/material.dart';

import '../../app/theme/wousson_colors.dart';
import '../../app/theme/wousson_theme.dart';

/// Une ligne d'une liste d'enregistrements : une collecte, une vente, un
/// membre.
///
/// PAS UNE CARTE. Trente collectes en trente cartes, c'est trente cadres a
/// traverser pour lire trente nombres. Les lignes se suivent, separees par
/// un filet ; la carte reste aux blocs qui se lisent seuls.
///
/// Le filet est sous la ligne, la derniere comprise : la liste s'arrete
/// sur un trait, comme un tableau.
class WoussonListRow extends StatelessWidget {
  const WoussonListRow({required this.child, this.onTap, super.key});

  final Widget child;

  /// Ouvre le detail ou la correction. Sans lui, la ligne se lit seulement.
  final VoidCallback? onTap;

  static const EdgeInsets padding = EdgeInsets.symmetric(
    horizontal: WoussonSpacing.sm,
    vertical: WoussonSpacing.sm + WoussonSpacing.xs,
  );

  @override
  Widget build(BuildContext context) {
    final content = Padding(padding: padding, child: child);

    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: WoussonColors.blueLight2)),
      ),
      child: onTap == null
          ? content
          : Material(
              type: MaterialType.transparency,
              child: InkWell(onTap: onTap, child: content),
            ),
    );
  }
}
