import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/i18n/l10n.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_notification.dart';

/// Pendant une visite de la demonstration : ces chiffres ne sont pas les
/// siens, et le retour est a un geste (ADR-025).
class DemoBanner extends ConsumerWidget {
  const DemoBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(accessProvider).scope.isDemo) return const SizedBox.shrink();

    final l = context.l10n;
    final hasOwn =
        ref.watch(serverUserContextProvider).value?.isOrganizationMember ??
        false;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        WoussonSpacing.md,
        WoussonSpacing.sm,
        WoussonSpacing.md,
        0,
      ),
      child: WoussonNotification(
        title: l.demoBannerTitle,
        message: l.demoBannerMessage,
        action: WoussonButton.secondary(
          label: hasOwn ? l.demoLeave : l.demoLeaveNoOrganization,
          icon: Icons.logout_outlined,
          onPressed: () {
            ref.read(demoModeProvider.notifier).leave();
            context.go('/');
          },
        ),
      ),
    );
  }
}

/// « Voir la demonstration ». Absent si le projet n'en a pas.
class DemoEntryButton extends ConsumerWidget {
  const DemoEntryButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final demo = ref.watch(demoOrganizationProvider).value;
    if (demo == null) return const SizedBox.shrink();

    return WoussonButton.secondary(
      label: context.l10n.demoEnter,
      icon: Icons.visibility_outlined,
      expanded: true,
      onPressed: () {
        ref.read(demoModeProvider.notifier).enter();
        context.go('/');
      },
    );
  }
}
