import 'package:flutter/material.dart';

import '../../app/theme/wousson_colors.dart';
import '../../app/theme/wousson_theme.dart';
import '../../core/i18n/l10n.dart';

/// Nature d'une notification.
enum WoussonNotificationTone {
  /// Information neutre.
  info,

  /// Operation reussie.
  success,

  /// Attention, sans blocage.
  warning,

  /// Echec. Le seul ton rouge.
  error,
}

/// Notification affichee dans le flux de la page.
///
/// Reste a l'ecran tant que l'utilisateur ne l'a pas traitee, contrairement
/// a un message ephemere. Un echec d'enregistrement ne doit pas disparaitre
/// au bout de quatre secondes : celui qui vient de compter ses alveoles doit
/// pouvoir lire pourquoi sa saisie n'est pas passee, et reessayer.
class WoussonNotification extends StatelessWidget {
  const WoussonNotification({
    required this.message,
    this.title,
    this.tone = WoussonNotificationTone.info,
    this.onDismiss,
    this.action,
    super.key,
  });

  const WoussonNotification.error({
    required String message,
    String? title,
    VoidCallback? onDismiss,
    Widget? action,
    Key? key,
  }) : this(
         message: message,
         title: title,
         tone: WoussonNotificationTone.error,
         onDismiss: onDismiss,
         action: action,
         key: key,
       );

  const WoussonNotification.success({
    required String message,
    String? title,
    VoidCallback? onDismiss,
    Key? key,
  }) : this(
         message: message,
         title: title,
         tone: WoussonNotificationTone.success,
         onDismiss: onDismiss,
         key: key,
       );

  final String message;
  final String? title;
  final WoussonNotificationTone tone;
  final VoidCallback? onDismiss;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final (background, border, foreground, icon) = switch (tone) {
      WoussonNotificationTone.info => (
        WoussonColors.blueLightest,
        WoussonColors.blueLight2,
        WoussonColors.bluePrimary,
        Icons.info_outline,
      ),
      WoussonNotificationTone.success => (
        WoussonColors.blueLightest,
        WoussonColors.blueLight2,
        WoussonColors.bluePrimary,
        Icons.check_circle_outline,
      ),
      WoussonNotificationTone.warning => (
        WoussonColors.white,
        WoussonColors.blueLight,
        WoussonColors.bluePrimary,
        Icons.warning_amber_outlined,
      ),
      WoussonNotificationTone.error => (
        WoussonColors.redLightest,
        WoussonColors.redLight,
        WoussonColors.redAccent,
        Icons.error_outline,
      ),
    };

    final theme = Theme.of(context);

    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        padding: const EdgeInsets.all(WoussonSpacing.md),
        decoration: BoxDecoration(
          color: background,
          borderRadius: WoussonRadius.controlBorder,
          border: Border.all(color: border),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Icon(icon, size: 20, color: foreground),
            const SizedBox(width: WoussonSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  if (title != null)
                    Text(
                      title!,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: foreground,
                      ),
                    ),
                  Text(
                    message,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: foreground,
                    ),
                  ),
                  if (action != null) ...<Widget>[
                    const SizedBox(height: WoussonSpacing.sm),
                    action!,
                  ],
                ],
              ),
            ),
            if (onDismiss != null)
              IconButton(
                icon: const Icon(Icons.close, size: 18),
                color: foreground,
                onPressed: onDismiss,
                tooltip: context.l10n.commonClose,
                visualDensity: VisualDensity.compact,
              ),
          ],
        ),
      ),
    );
  }
}
