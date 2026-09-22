import 'package:flutter/material.dart';

import '../../app/theme/wousson_colors.dart';
import '../../app/theme/wousson_theme.dart';
import '../../core/i18n/l10n.dart';

/// Barre de progression.
///
/// Deux emplois : une progression connue, par exemple l'envoi de 7 saisies
/// sur 12, ou une progression inconnue, quand on ne sait pas combien de
/// temps l'operation prendra.
///
/// Le pourcentage est affiche quand il est connu. Une barre sans chiffre
/// laisse l'utilisateur estimer a vue, ce qu'il fait mal.
class WoussonProgressBar extends StatelessWidget {
  const WoussonProgressBar({
    this.value,
    this.label,
    this.showPercentage = true,
    this.tone = WoussonProgressTone.neutral,
    super.key,
  });

  /// Progression entre 0 et 1. `null` pour une progression inconnue.
  final double? value;

  final String? label;
  final bool showPercentage;
  final WoussonProgressTone tone;

  bool get _determinate => value != null;

  @override
  Widget build(BuildContext context) {
    final color = switch (tone) {
      WoussonProgressTone.neutral => WoussonColors.bluePrimary,
      WoussonProgressTone.critical => WoussonColors.redAccent,
    };
    final clamped = value?.clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (label != null || (_determinate && showPercentage))
          Padding(
            padding: const EdgeInsets.only(bottom: WoussonSpacing.xs),
            child: Row(
              children: <Widget>[
                if (label != null)
                  Expanded(
                    child: Text(
                      label!,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                if (_determinate && showPercentage)
                  Text(
                    context.l10n.commonPercent((clamped! * 100).round()),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: color,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
          ),
        ClipRRect(
          borderRadius: const BorderRadius.all(Radius.circular(999)),
          child: LinearProgressIndicator(
            value: clamped,
            minHeight: 8,
            color: color,
            backgroundColor: WoussonColors.blueLightest,
          ),
        ),
      ],
    );
  }
}

enum WoussonProgressTone { neutral, critical }
