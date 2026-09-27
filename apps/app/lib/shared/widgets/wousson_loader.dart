import 'package:flutter/material.dart';

import '../../app/theme/wousson_colors.dart';
import '../../app/theme/wousson_theme.dart';
import '../../core/i18n/l10n.dart';

/// Indicateur de chargement.
///
/// Volontairement sans marque : `wousson-logo/README.md` reserve le logo
/// aux emplacements ou il a un role. Un loader n'en fait pas partie.
///
/// Le message est facultatif mais recommande des que l'attente peut
/// depasser une seconde : « chargement » n'apprend rien, « resolution de
/// votre perimetre » situe l'utilisateur.
class WoussonLoader extends StatelessWidget {
  const WoussonLoader({this.message, this.compact = false, super.key});

  /// Version reduite, pour un bouton ou une ligne de liste.
  const WoussonLoader.inline({Key? key}) : this(compact: true, key: key);

  final String? message;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final indicator = SizedBox.square(
      dimension: compact ? 18 : 32,
      child: CircularProgressIndicator(
        strokeWidth: compact ? 2 : 3,
        color: WoussonColors.bluePrimary,
      ),
    );

    if (compact) return indicator;

    return Semantics(
      label: message ?? context.l10n.commonLoading,
      liveRegion: true,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            indicator,
            if (message != null) ...<Widget>[
              const SizedBox(height: WoussonSpacing.md),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: WoussonColors.textMuted,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
