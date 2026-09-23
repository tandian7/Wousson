import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/i18n/l10n.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_loader.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../data/signup_repository.dart';
import 'onboarding_frame.dart';

/// Confirmation d'une inscription, par le lien du courriel (ADR-023).
///
/// CE N'EST PAS UN ECRAN DE CONNEXION. Le jeton part vers
/// `confirm-signup`, qui garde pour lui la session qu'il obtient. La
/// personne se connecte ensuite avec son mot de passe.
class ConfirmSignupScreen extends ConsumerStatefulWidget {
  const ConfirmSignupScreen({this.tokenHash, super.key});

  final String? tokenHash;

  @override
  ConsumerState<ConfirmSignupScreen> createState() =>
      _ConfirmSignupScreenState();
}

class _ConfirmSignupScreenState extends ConsumerState<ConfirmSignupScreen> {
  /// Le jeton ne sert qu'une fois : une reconstruction ne le renvoie pas.
  bool _started = false;
  SignupConfirmResult? _result;

  @override
  void initState() {
    super.initState();
    final token = widget.tokenHash;
    if (token != null) {
      _started = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _confirm(token));
    }
  }

  Future<void> _confirm(String token) async {
    final result = await ref
        .read(signupRepositoryProvider)
        .confirmSignup(token);
    if (!mounted) return;
    setState(() => _result = result);
  }

  @override
  Widget build(BuildContext context) {
    return OnboardingFrame(children: _body(context));
  }

  List<Widget> _body(BuildContext context) {
    if (!_started) return _invalide(context);
    final result = _result;
    if (result == null) {
      return <Widget>[WoussonLoader(message: context.l10n.signupConfirming)];
    }

    return switch (result) {
      SignupConfirmed() => <Widget>[
        WoussonNotification.success(
          title: context.l10n.signupConfirmedTitle,
          message: context.l10n.signupConfirmedMessage,
        ),
        const SizedBox(height: WoussonSpacing.lg),
        WoussonButton.primary(
          label: context.l10n.signInButton,
          expanded: true,
          onPressed: () => context.go('/sign-in'),
        ),
      ],
      SignupTokenRefused() => _invalide(context),
      SignupConfirmUnavailable(:final reason) => <Widget>[
        WoussonNotification.error(message: reason),
        const SizedBox(height: WoussonSpacing.lg),
        WoussonButton.primary(
          label: context.l10n.commonRetry,
          expanded: true,
          onPressed: () {
            final token = widget.tokenHash;
            if (token == null) return;
            setState(() => _result = null);
            _confirm(token);
          },
        ),
      ],
    };
  }

  List<Widget> _invalide(BuildContext context) => <Widget>[
    WoussonNotification.error(
      title: context.l10n.authInvalidLinkTitle,
      message: context.l10n.signupInvalidLink,
    ),
    const SizedBox(height: WoussonSpacing.lg),
    WoussonButton.primary(
      label: context.l10n.authBackToSignIn,
      expanded: true,
      onPressed: () => context.go('/sign-in'),
    ),
  ];
}
