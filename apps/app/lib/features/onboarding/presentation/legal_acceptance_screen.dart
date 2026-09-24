import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/shell/navigation_layout.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/errors/user_message.dart';
import '../../../core/i18n/l10n.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../../../shared/widgets/wousson_site_link.dart';
import 'onboarding_frame.dart';

/// Accepter une version des conditions qu'on n'a pas encore acceptee.
///
/// Un compte ouvert avant l'ADR-023 n'a rien accepte, et une nouvelle
/// version publiee redemande l'acceptation a tout le monde. Le routeur
/// amene ici avant tout autre ecran ; se deconnecter reste possible.
class LegalAcceptanceScreen extends ConsumerStatefulWidget {
  const LegalAcceptanceScreen({super.key});

  @override
  ConsumerState<LegalAcceptanceScreen> createState() =>
      _LegalAcceptanceScreenState();
}

class _LegalAcceptanceScreenState extends ConsumerState<LegalAcceptanceScreen> {
  bool _busy = false;
  String? _error;

  Future<void> _accept() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(signupRepositoryProvider).acceptLegalDocuments();
      // Le contexte porte `legal_pending` : le routeur repart de lui.
      ref.invalidate(serverUserContextProvider);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = describeFailure(
          error,
          action: context.l10n.commonSaveFailedAction,
        ).message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return OnboardingFrame(
      children: <Widget>[
        Text(
          context.l10n.legalTitle,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: WoussonSpacing.sm),
        Text(
          context.l10n.legalMessage,
          textAlign: TextAlign.center,
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: WoussonColors.blueLight),
        ),
        const SizedBox(height: WoussonSpacing.md),
        const WoussonSiteLinkGroup(entries: SiteSections.legal),
        if (_error != null) ...<Widget>[
          const SizedBox(height: WoussonSpacing.md),
          WoussonNotification.error(
            message: _error!,
            onDismiss: () => setState(() => _error = null),
          ),
        ],
        const SizedBox(height: WoussonSpacing.lg),
        WoussonButton.primary(
          label: context.l10n.legalAccept,
          loading: _busy,
          expanded: true,
          onPressed: _busy ? null : _accept,
        ),
        const SizedBox(height: WoussonSpacing.sm),
        Center(
          child: TextButton(
            onPressed: _busy
                ? null
                : () => ref.read(authRepositoryProvider).signOut(),
            child: Text(context.l10n.commonSignOut),
          ),
        ),
      ],
    );
  }
}
