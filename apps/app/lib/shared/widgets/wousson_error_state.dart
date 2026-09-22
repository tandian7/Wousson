import 'package:flutter/material.dart';

import '../../app/theme/wousson_colors.dart';
import '../../app/theme/wousson_theme.dart';
import '../../core/i18n/l10n.dart';
import 'wousson_button.dart';

/// Etat d'erreur pleine page.
///
/// Distingue deux situations que l'utilisateur ne vit pas de la meme
/// facon : le serveur est injoignable, ce qui se reessaie, ou quelque
/// chose a echoue, ce qui demande une explication.
///
/// Le detail technique est disponible mais replie : l'exploitant n'a pas a
/// lire une trace d'exception, le support si.
class WoussonErrorState extends StatelessWidget {
  const WoussonErrorState({
    required this.title,
    required this.description,
    this.details,
    this.onRetry,
    this.retryLabel,
    this.icon = Icons.error_outline,
    super.key,
  });

  /// Perte de reseau.
  ///
  /// NE RASSURE PLUS SUR LES SAISIES, et ce n'est pas un oubli. Cette
  /// variante annoncait « vos saisies sont conservees sur cet appareil »,
  /// c'etait vrai du temps de la file locale, ce ne l'est plus (ADR-008).
  /// Une saisie non partie est une saisie non enregistree, et le dire
  /// clairement vaut mieux qu'un faux reconfort qui ferait quitter l'ecran.
  const WoussonErrorState.offline({
    String? details,
    VoidCallback? onRetry,
    Key? key,
  }) : this(
         title: null,
         description: null,
         details: details,
         onRetry: onRetry,
         icon: Icons.cloud_off_outlined,
         key: key,
       );

  /// `null` pour la variante hors ligne : son texte se lit au moment
  /// d'afficher, dans la langue de l'interface.
  final String? title;
  final String? description;

  /// Message technique, replie par defaut.
  final String? details;

  final VoidCallback? onRetry;
  final String? retryLabel;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(WoussonSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon, size: 48, color: WoussonColors.redAccent),
              const SizedBox(height: WoussonSpacing.md),
              Text(
                title ?? context.l10n.errorOfflineTitle,
                style: theme.textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: WoussonSpacing.sm),
              Text(
                description ?? context.l10n.errorOfflineDescription,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: WoussonColors.blueLight,
                ),
              ),
              if (onRetry != null) ...<Widget>[
                const SizedBox(height: WoussonSpacing.lg),
                WoussonButton.primary(
                  label: retryLabel ?? context.l10n.commonRetry,
                  icon: Icons.refresh,
                  onPressed: onRetry,
                ),
              ],
              if (details != null) ...<Widget>[
                const SizedBox(height: WoussonSpacing.md),
                _Details(text: details!),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Details extends StatelessWidget {
  const _Details({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        title: Text(
          context.l10n.errorTechnicalDetail,
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: WoussonColors.blueLight),
        ),
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: WoussonSpacing.sm),
        children: <Widget>[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(WoussonSpacing.sm),
            decoration: const BoxDecoration(
              color: WoussonColors.neutralPaper,
              borderRadius: WoussonRadius.controlBorder,
            ),
            child: SelectableText(
              text,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: WoussonColors.neutralInk,
                fontFamily: 'monospace',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
