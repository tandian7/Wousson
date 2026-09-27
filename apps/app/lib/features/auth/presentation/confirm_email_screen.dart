import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/auth/auth_repository.dart';
import '../../../core/i18n/l10n.dart';
import '../../../shared/widgets/brand/wousson_logo.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_language_menu.dart';
import '../../../shared/widgets/wousson_loader.dart';
import '../../../shared/widgets/wousson_notification.dart';

/// Confirmation d'un changement d'adresse de connexion.
///
/// ON ARRIVE ICI PAR LE LIEN RECU DANS LA NOUVELLE BOITE. Cet ecran ne
/// verifie rien lui-meme : il transmet le jeton a l'Edge Function, qui le
/// verifie cote serveur et garde pour elle la session qui en resulte.
///
/// CE N'EST PAS UN ECRAN DE CONNEXION, et c'est tout l'objet de l'ADR-017.
/// Le lien confirmait auparavant le jeton dans le navigateur, qui repartait
/// avec une session : on cliquait sur une confirmation, on obtenait une
/// connexion, et l'adresse, elle, ne bougeait pas.
///
/// AUCUNE SESSION N'EST REQUISE. Le lien s'ouvre dans une boite aux
/// lettres, souvent depuis un autre appareil que celui de la demande.
class ConfirmEmailScreen extends ConsumerStatefulWidget {
  const ConfirmEmailScreen({this.tokenHash, super.key});

  /// Jeton porte par le lien, `token_hash` dans l'adresse.
  final String? tokenHash;

  @override
  ConsumerState<ConfirmEmailScreen> createState() => _ConfirmEmailScreenState();
}

class _ConfirmEmailScreenState extends ConsumerState<ConfirmEmailScreen> {
  /// La confirmation ne part qu'une fois.
  ///
  /// Le jeton est a usage unique : un second envoi, declenche par une
  /// reconstruction, se ferait refuser et effacerait une reussite.
  bool _started = false;

  EmailChangeConfirmResult? _result;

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
        .read(authRepositoryProvider)
        .confirmEmailChange(token);
    if (!mounted) return;
    setState(() => _result = result);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: <Widget>[
            // Dans le coin, comme sur l’écran de connexion.
            const Align(
              alignment: Alignment.topRight,
              child: WoussonLanguageMenu(),
            ),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(WoussonSpacing.lg),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        const Center(child: WoussonLogo.vertical(height: 56)),
                        const SizedBox(height: WoussonSpacing.lg),
                        ..._body(context),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _body(BuildContext context) {
    // Un lien tronque par une messagerie, ou un condensat dont on ignore ce
    // qu'il ouvre : dans les deux cas il n'y a rien a envoyer.
    if (!_started) return _invalide(context);

    final result = _result;
    if (result == null) return _enCours(context);

    return switch (result) {
      EmailChangeConfirmed(:final email) => _reussi(context, email),
      EmailChangeAwaitingOther() => _moitie(context),
      EmailChangeTokenRefused() => _invalide(context),
      EmailChangeConfirmUnavailable(:final reason) => _echec(context, reason),
    };
  }

  List<Widget> _enCours(BuildContext context) => <Widget>[
    WoussonLoader(message: context.l10n.emailChangeConfirming),
  ];

  List<Widget> _reussi(BuildContext context, String? email) {
    final signedIn = ref.watch(authUserProvider).value != null;

    return <Widget>[
      WoussonNotification.success(
        title: context.l10n.emailChangeDoneTitle,
        message: email == null
            ? context.l10n.emailChangeDoneNoEmail
            : context.l10n.emailChangeDoneWithEmail(email),
      ),
      const SizedBox(height: WoussonSpacing.lg),
      // CE LIEN N'A OUVERT AUCUNE SESSION. Celui qui en avait deja une la
      // garde ; celui qui ouvre le courriel sur un autre appareil doit se
      // connecter, avec sa nouvelle adresse.
      WoussonButton.primary(
        label: signedIn
            ? context.l10n.commonContinue
            : context.l10n.signInButton,
        expanded: true,
        onPressed: () => context.go(signedIn ? '/' : '/sign-in'),
      ),
    ];
  }

  /// Une confirmation sur deux : la moitie manquante se dit.
  ///
  /// C'est le silence qui a coute le bogue. Le compte reste sur l'ancienne
  /// adresse, et rien nulle part ne disait qu'un second lien attendait.
  List<Widget> _moitie(BuildContext context) => <Widget>[
    WoussonNotification(
      tone: WoussonNotificationTone.warning,
      title: context.l10n.emailChangeHalfTitle,
      message: context.l10n.emailChangeHalfMessage,
    ),
    const SizedBox(height: WoussonSpacing.lg),
    WoussonButton.secondary(
      label: context.l10n.authBackToSignIn,
      expanded: true,
      onPressed: () => context.go('/sign-in'),
    ),
  ];

  List<Widget> _invalide(BuildContext context) => <Widget>[
    WoussonNotification.error(
      title: context.l10n.authInvalidLinkTitle,
      message: context.l10n.emailChangeInvalidMessage,
    ),
    const SizedBox(height: WoussonSpacing.lg),
    WoussonButton.primary(
      label: context.l10n.authBackToSignIn,
      expanded: true,
      onPressed: () => context.go('/sign-in'),
    ),
  ];

  List<Widget> _echec(BuildContext context, String reason) {
    final theme = Theme.of(context);

    return <Widget>[
      WoussonNotification.error(
        title: context.l10n.emailChangeFailedTitle,
        message: reason,
      ),
      const SizedBox(height: WoussonSpacing.xs),
      Text(
        context.l10n.emailChangeUnchanged,
        textAlign: TextAlign.center,
        style: theme.textTheme.bodySmall?.copyWith(
          color: WoussonColors.textMuted,
        ),
      ),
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
    ];
  }
}
