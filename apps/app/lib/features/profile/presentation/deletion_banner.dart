import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/i18n/l10n.dart';
import '../../../core/permissions/permissions.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../domain/settings_tab.dart';

/// La suppression demandee, dite a tous les membres au-dessus de chaque
/// ecran (ADR-026).
///
/// Personne ne doit decouvrir le jour venu que la ferme sur laquelle il
/// saisit va disparaitre. Le responsable est renvoye au reglage, ou il
/// annule ; les autres savent a qui s'adresser.
class DeletionBanner extends ConsumerWidget {
  const DeletionBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final request = ref.watch(deletionRequestProvider).value;
    final effective = request?.effectiveAt;
    if (request == null || !request.isPending || effective == null) {
      return const SizedBox.shrink();
    }

    final l = context.l10n;
    final date = MaterialLocalizations.of(context).formatShortDate(effective);
    final canCancel = ref
        .watch(accessProvider)
        .can(Permissions.organizationsDelete);

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        WoussonSpacing.md,
        WoussonSpacing.sm,
        WoussonSpacing.md,
        0,
      ),
      child: WoussonNotification(
        tone: WoussonNotificationTone.warning,
        title: l.delBannerTitle,
        message: canCancel ? l.delBannerManager(date) : l.delBannerMember(date),
        action: canCancel
            ? WoussonButton.secondary(
                label: l.delBannerSee,
                onPressed: () => context.go(
                  '/parametres?tab=${SettingsTab.operations.slug}',
                ),
              )
            : null,
      ),
    );
  }
}
