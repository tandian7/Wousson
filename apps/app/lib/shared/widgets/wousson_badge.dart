import 'package:flutter/material.dart';

import '../../app/theme/wousson_colors.dart';
import '../../app/theme/wousson_theme.dart';

/// Ton d'un badge.
///
/// Quatre tons seulement. `docs/design-system.md` interdit d'ajouter des
/// couleurs arbitraires : un besoin nouveau se traduit par un ton existant,
/// pas par une teinte inventee sur place.
enum WoussonBadgeTone {
  /// Information neutre : un compte, un libelle, une categorie.
  neutral,

  /// Etat favorable : confirme, synchronise, actif.
  positive,

  /// Attention sans gravite : brouillon, en attente.
  pending,

  /// Probleme : conflit, echec, suspendu, impaye.
  critical,
}

/// Badge.
///
/// Sert a qualifier un etat d'un coup d'oeil : le statut d'une ecriture
/// financiere, celui d'une operation en file, celui d'un membre.
class WoussonBadge extends StatelessWidget {
  const WoussonBadge({
    required this.label,
    this.tone = WoussonBadgeTone.neutral,
    this.icon,
    super.key,
  });

  final String label;
  final WoussonBadgeTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final (background, foreground, border) = switch (tone) {
      WoussonBadgeTone.neutral => (
        WoussonColors.neutralPaper,
        WoussonColors.neutralInk,
        WoussonColors.blueLight2,
      ),
      WoussonBadgeTone.positive => (
        WoussonColors.blueLightest,
        WoussonColors.bluePrimary,
        WoussonColors.blueLight2,
      ),
      WoussonBadgeTone.pending => (
        WoussonColors.white,
        WoussonColors.blueLight,
        WoussonColors.blueLight2,
      ),
      WoussonBadgeTone.critical => (
        WoussonColors.redLightest,
        WoussonColors.redAccent,
        WoussonColors.redLight,
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: WoussonSpacing.sm,
        vertical: WoussonSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: const BorderRadius.all(Radius.circular(999)),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: 14, color: foreground),
            const SizedBox(width: WoussonSpacing.xs),
          ],
          // FLEXIBLE : un badge pose dans une cellule de tableau recoit une
          // largeur, et « Sante animale » ne tient pas toujours dedans. Il
          // se coupe alors proprement au lieu de deborder sur la colonne
          // voisine.
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: foreground,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
