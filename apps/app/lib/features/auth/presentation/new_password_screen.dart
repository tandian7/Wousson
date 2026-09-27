import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/auth/auth_repository.dart';
import '../../../core/errors/user_message.dart';
import '../../../core/i18n/l10n.dart';
import '../../../shared/widgets/brand/wousson_logo.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_language_menu.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../../../shared/widgets/wousson_text_field.dart';

/// Choix d'un nouveau mot de passe.
///
/// On arrive ici par le lien recu par courriel. Le mot de passe ACTUEL
/// n'est jamais demande : c'est justement celui qu'on a oublie.
///
/// DEUX CHEMINS, ET LE PREMIER EST LE BON. Avec un jeton dans l'adresse,
/// rien n'est verifie ici : le jeton part vers l'Edge Function, qui ecrit
/// le mot de passe et ferme toutes les sessions. Aucune session n'est
/// ouverte dans le navigateur, c'est l'ADR-014.
///
/// Sans jeton, l'ecran retombe sur la session ouverte par un ancien lien.
/// Ce chemin sert le temps que les courriels deja partis expirent.
class NewPasswordScreen extends ConsumerStatefulWidget {
  const NewPasswordScreen({this.tokenHash, super.key});

  /// Jeton porte par le lien, `token_hash` dans l'adresse.
  final String? tokenHash;

  @override
  ConsumerState<NewPasswordScreen> createState() => _NewPasswordScreenState();
}

class _NewPasswordScreenState extends ConsumerState<NewPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  bool _obscure = true;
  bool _submitting = false;
  bool _done = false;
  String? _error;

  /// Longueur minimale.
  ///
  /// Huit caracteres, comme le defaut de Supabase Auth. Aligner les deux
  /// evite un refus serveur sur une regle que l'ecran n'avait pas annoncee.
  static const int _minimumLength = 8;

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _submitting = true;
      _error = null;
    });

    final token = widget.tokenHash;
    if (token != null) {
      await _submitWithToken(token);
      return;
    }

    try {
      await ref
          .read(authRepositoryProvider)
          .updatePassword(_passwordController.text);

      // La retenue du routeur est levee : l'ecran n'a plus de raison de
      // retenir quelqu'un qui connait maintenant son mot de passe.
      ref.read(passwordRecoveryProvider.notifier).resolved();

      if (!mounted) return;
      setState(() {
        _submitting = false;
        _done = true;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = describeFailure(
          error,
          action: context.l10n.newPasswordFailedAction,
        ).message;
      });
    }
  }

  /// Chemin sans session : le serveur verifie et ecrit.
  Future<void> _submitWithToken(String token) async {
    final result = await ref
        .read(authRepositoryProvider)
        .changePasswordWithToken(
          tokenHash: token,
          password: _passwordController.text,
        );

    if (result is PasswordChanged) {
      ref.read(passwordRecoveryProvider.notifier).resolved();
    }

    if (!mounted) return;
    setState(() {
      _submitting = false;
      _done = result is PasswordChanged;
      _error = switch (result) {
        PasswordChanged() => null,
        PasswordChangeTokenRefused() => context.l10n.newPasswordLinkUsed,
        PasswordChangeRejected(:final reason) => reason,
        PasswordChangeUnavailable(:final reason) => reason,
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(authUserProvider);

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
                        if (_done)
                          ..._success(context)
                        // Le jeton se suffit : on n'attend aucune session, et
                        // c'est tout l'objet du chemin sans session.
                        else if (widget.tokenHash != null)
                          ..._form(context)
                        else if (session.isLoading)
                          const Center(child: CircularProgressIndicator())
                        else if (session.value == null)
                          ..._expired(context)
                        else
                          ..._form(context),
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

  List<Widget> _expired(BuildContext context) => <Widget>[
    WoussonNotification.error(
      title: context.l10n.authInvalidLinkTitle,
      message: context.l10n.newPasswordLinkUsed,
    ),
    const SizedBox(height: WoussonSpacing.lg),
    WoussonButton.primary(
      label: context.l10n.authBackToSignIn,
      expanded: true,
      onPressed: () => context.go('/sign-in'),
    ),
  ];

  List<Widget> _success(BuildContext context) {
    // Le chemin par jeton ferme toutes les sessions du compte, la sienne
    // comprise : il n'y a nulle part ou continuer, il faut se connecter.
    final byToken = widget.tokenHash != null;

    return <Widget>[
      WoussonNotification.success(
        title: context.l10n.newPasswordDoneTitle,
        message: byToken
            ? context.l10n.newPasswordDoneByToken
            : context.l10n.newPasswordDoneInSession,
      ),
      const SizedBox(height: WoussonSpacing.lg),
      WoussonButton.primary(
        label: byToken
            ? context.l10n.signInButton
            : context.l10n.commonContinue,
        expanded: true,
        onPressed: () => context.go(byToken ? '/sign-in' : '/'),
      ),
    ];
  }

  List<Widget> _form(BuildContext context) {
    final theme = Theme.of(context);

    return <Widget>[
      Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              context.l10n.newPasswordTitle,
              style: theme.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: WoussonSpacing.xs),
            Text(
              context.l10n.newPasswordHint(_minimumLength),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: WoussonColors.textMuted,
              ),
            ),
            const SizedBox(height: WoussonSpacing.lg),

            WoussonTextField(
              label: context.l10n.newPasswordTitle,
              controller: _passwordController,
              enabled: !_submitting,
              obscureText: _obscure,
              autofocus: true,
              prefixIcon: Icons.lock_outline,
              autofillHints: const <String>[AutofillHints.newPassword],
              suffix: IconButton(
                icon: Icon(
                  _obscure
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  size: 20,
                ),
                tooltip: _obscure
                    ? context.l10n.passwordShow
                    : context.l10n.passwordHide,
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
              validator: (value) {
                final text = value ?? '';
                if (text.length < _minimumLength) {
                  return context.l10n.newPasswordTooShort(_minimumLength);
                }
                return null;
              },
            ),
            const SizedBox(height: WoussonSpacing.md),

            WoussonTextField(
              label: context.l10n.commonConfirm,
              controller: _confirmController,
              enabled: !_submitting,
              obscureText: _obscure,
              textInputAction: TextInputAction.done,
              prefixIcon: Icons.lock_outline,
              onSubmitted: (_) => _submit(),
              // La confirmation existe parce qu'un mot de passe masque se
              // tape a l'aveugle : une faute de frappe enfermerait dehors
              // celui qu'on vient de laisser rentrer.
              validator: (value) => value == _passwordController.text
                  ? null
                  : context.l10n.newPasswordMismatch,
            ),

            if (_error != null) ...<Widget>[
              const SizedBox(height: WoussonSpacing.md),
              WoussonNotification.error(
                message: _error!,
                onDismiss: () => setState(() => _error = null),
              ),
            ],

            const SizedBox(height: WoussonSpacing.lg),
            WoussonButton.primary(
              label: context.l10n.commonSave,
              onPressed: _submit,
              loading: _submitting,
              expanded: true,
            ),
          ],
        ),
      ),
    ];
  }
}
