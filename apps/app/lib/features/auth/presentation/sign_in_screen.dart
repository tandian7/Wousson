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
import '../../../shared/widgets/wousson_card.dart';
import '../../../shared/widgets/wousson_language_menu.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../../../shared/widgets/wousson_text_field.dart';
import 'password_reset_sheet.dart';
import 'sign_in_showcase.dart';

/// Ecran de connexion.
///
/// Aucune logique metier : l'ecran collecte deux champs, delegue au depot
/// d'authentification et traduit le resultat en message. La redirection est
/// faite par le routeur, qui observe la session.
class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({this.notice, super.key});

  /// Message pose par le routeur, quand on arrive ici parce qu'un lien de
  /// courriel a ete refuse. L'ecran ne l'interprete pas, il l'affiche.
  final String? notice;

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _submitting = false;
  bool _obscurePassword = true;
  bool _noticeDismissed = false;
  String? _error;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  /// Ouvre la demande de reinitialisation.
  ///
  /// L'adresse deja saisie est reprise : quelqu'un qui vient d'echouer a se
  /// connecter n'a pas a la retaper.
  void _openPasswordReset() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => PasswordResetSheet(email: _emailController.text.trim()),
    );
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _submitting = true;
      _error = null;
    });

    final result = await ref
        .read(authRepositoryProvider)
        .signInWithPassword(
          email: _emailController.text,
          password: _passwordController.text,
        );

    if (!mounted) return;

    setState(() {
      _submitting = false;
      _error = switch (result) {
        SignInSucceeded() => null,
        // Volontairement identique pour une adresse inconnue et un mot de
        // passe faux : distinguer les deux renseignerait un attaquant sur
        // les comptes existants.
        SignInRejected() => context.l10n.signInRejected,
        SignInUnavailable() => context.l10n.serverUnreachable,
        SignInFailed(:final reason) => context.l10n.signInFailed(reason),
      };
    });
  }

  /// Adresse, mot de passe, erreur, bouton, mot de passe oublie. Commun
  /// aux deux presentations.
  List<Widget> _credentials(BuildContext context) => <Widget>[
    WoussonTextField(
      label: context.l10n.emailLabel,
      controller: _emailController,
      enabled: !_submitting,
      keyboardType: TextInputType.emailAddress,
      textInputAction: TextInputAction.next,
      prefixIcon: Icons.mail_outline,
      autofillHints: const <String>[AutofillHints.email],
      validator: (value) {
        final text = value?.trim() ?? '';
        if (text.isEmpty) return context.l10n.emailRequired;
        if (!text.contains('@') || text.length < 5) {
          return context.l10n.emailInvalid;
        }
        return null;
      },
    ),
    const SizedBox(height: WoussonSpacing.md),
    WoussonTextField(
      label: context.l10n.passwordLabel,
      controller: _passwordController,
      enabled: !_submitting,
      obscureText: _obscurePassword,
      textInputAction: TextInputAction.done,
      prefixIcon: Icons.lock_outline,
      autofillHints: const <String>[AutofillHints.password],
      onSubmitted: (_) => _submit(),
      suffix: IconButton(
        icon: Icon(
          _obscurePassword
              ? Icons.visibility_outlined
              : Icons.visibility_off_outlined,
          size: 20,
        ),
        tooltip: _obscurePassword
            ? context.l10n.passwordShow
            : context.l10n.passwordHide,
        onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
      ),
      validator: (value) =>
          (value?.isEmpty ?? true) ? context.l10n.passwordRequired : null,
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
      label: context.l10n.signInButton,
      onPressed: _submit,
      loading: _submitting,
      expanded: true,
    ),

    // Sous le bouton, pas au-dessus : on n'y arrive qu'apres avoir essaye.
    // Le placer plus haut le mettrait sur le chemin de ceux qui se
    // souviennent.
    const SizedBox(height: WoussonSpacing.sm),
    Center(
      child: TextButton(
        onPressed: _submitting ? null : _openPasswordReset,
        child: Text(context.l10n.signInForgotPassword),
      ),
    ),
  ];

  /// Au-dessus du formulaire : c'est l'explication de ce qui vient
  /// d'echouer, elle precede la reponse.
  List<Widget> _notice(BuildContext context) => <Widget>[
    if (widget.notice != null && !_noticeDismissed) ...<Widget>[
      WoussonNotification(
        title: context.l10n.signInLinkUnusable,
        message: widget.notice!,
        onDismiss: () => setState(() => _noticeDismissed = true),
      ),
      const SizedBox(height: WoussonSpacing.lg),
    ],
  ];

  @override
  Widget build(BuildContext context) {
    final layout = WoussonLayout.of(MediaQuery.sizeOf(context).width);

    return Scaffold(
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: layout.isMobile ? _narrow(context) : _wide(context),
        ),
      ),
    );
  }

  /// Telephone : une colonne, rien d'autre.
  Widget _narrow(BuildContext context) {
    return Column(
      children: <Widget>[
        // Dans le coin, comme sur la plupart des sites : on le trouve
        // quand on le cherche, il ne s'impose pas à qui lit déjà.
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
                    ..._notice(context),
                    ..._credentials(context),

                    // L'INSCRIPTION EN LIBRE-SERVICE (ADR-023). Celui
                    // qu'on a invite n'en a pas besoin : son lien l'amene
                    // directement a son organisation.
                    const SizedBox(height: WoussonSpacing.sm),
                    WoussonButton.secondary(
                      label: context.l10n.signInCreateAccount,
                      expanded: true,
                      onPressed: _submitting
                          ? null
                          : () => context.go('/sign-up'),
                    ),
                    const SizedBox(height: WoussonSpacing.sm),
                    Text(
                      context.l10n.signInByInvitation,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: WoussonColors.blueLight,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Tablette et ordinateur : l'application illustree a gauche, le
  /// formulaire a droite, dans une carte.
  Widget _wide(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const Expanded(
          child: Padding(
            padding: EdgeInsets.all(WoussonSpacing.lg),
            child: SignInShowcase(),
          ),
        ),
        Expanded(
          child: Column(
            children: <Widget>[
              const Padding(
                padding: EdgeInsets.all(WoussonSpacing.md),
                child: Align(
                  alignment: Alignment.topRight,
                  child: WoussonLanguageMenu(),
                ),
              ),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(
                      WoussonSpacing.lg,
                      0,
                      WoussonSpacing.lg,
                      WoussonSpacing.xxl,
                    ),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          const Center(child: WoussonLogo.vertical(height: 72)),
                          const SizedBox(height: WoussonSpacing.sm),
                          Text(
                            context.l10n.signInSubtitle,
                            textAlign: TextAlign.center,
                            style: text.bodyLarge,
                          ),
                          const SizedBox(height: WoussonSpacing.xl),
                          ..._notice(context),
                          WoussonCard(
                            padding: const EdgeInsets.all(WoussonSpacing.xl),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: _credentials(context),
                            ),
                          ),
                          const SizedBox(height: WoussonSpacing.lg),

                          // L'INSCRIPTION EN LIBRE-SERVICE (ADR-023).
                          Wrap(
                            alignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: <Widget>[
                              Text(
                                context.l10n.signInNewHere,
                                style: text.bodyMedium,
                              ),
                              TextButton(
                                onPressed: _submitting
                                    ? null
                                    : () => context.go('/sign-up'),
                                child: Text(context.l10n.signInCreateAccount),
                              ),
                            ],
                          ),
                          const SizedBox(height: WoussonSpacing.sm),
                          WoussonNotification(
                            message: context.l10n.signInByInvitation,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
