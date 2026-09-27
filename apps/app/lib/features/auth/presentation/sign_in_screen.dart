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
import '../../../shared/widgets/wousson_notification.dart';
import '../../../shared/widgets/wousson_text_field.dart';
import 'password_reset_sheet.dart';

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
      trailingIcon: Icons.arrow_forward,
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
    final width = MediaQuery.sizeOf(context).width;
    final layout = WoussonLayout.of(width);
    final text = Theme.of(context).textTheme;

    // UNE COLONNE CENTREE, RIEN AUTOUR. Plus etroite sur tablette ; sur
    // telephone, elle prend la largeur moins ses marges.
    final column = switch (layout) {
      WoussonLayout.desktop => 630.0,
      WoussonLayout.tablet => 560.0,
      WoussonLayout.mobile => double.infinity,
    };
    final gutter = layout.isMobile
        ? WoussonSpacing.md + WoussonSpacing.xs
        : WoussonSpacing.lg;

    return Theme(
      data: WoussonTheme.signIn(Theme.of(context)),
      child: Scaffold(
        backgroundColor: WoussonColors.background,
        body: SafeArea(
          child: Form(
            key: _formKey,
            child: Column(
              children: <Widget>[
                // Dans le coin, comme sur la plupart des sites : on le
                // trouve quand on le cherche, il ne s'impose pas à qui lit
                // déjà.
                const Padding(
                  padding: EdgeInsets.all(WoussonSpacing.sm),
                  child: Align(
                    alignment: Alignment.topRight,
                    child: WoussonLanguageMenu(),
                  ),
                ),
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.fromLTRB(
                        gutter,
                        0,
                        gutter,
                        WoussonSpacing.lg,
                      ),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: column),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            const Center(
                              child: WoussonLogo.vertical(
                                height: 48,
                                applyClearSpace: false,
                              ),
                            ),
                            const SizedBox(height: WoussonSpacing.lg),
                            Text(
                              context.l10n.signInWelcome,
                              textAlign: TextAlign.center,
                              style: text.displaySmall?.copyWith(
                                color: WoussonColors.bluePrimary,
                              ),
                            ),
                            const SizedBox(height: WoussonSpacing.sm),
                            Text(
                              context.l10n.signInPrompt,
                              textAlign: TextAlign.center,
                              style: text.bodyLarge?.copyWith(
                                color: WoussonColors.textMuted,
                              ),
                            ),
                            const SizedBox(height: WoussonSpacing.xl),
                            ..._notice(context),
                            ..._credentials(context),
                            const SizedBox(height: WoussonSpacing.sm),
                            _Or(label: context.l10n.signInOr),
                            const SizedBox(height: WoussonSpacing.md),

                            // L'INSCRIPTION EN LIBRE-SERVICE (ADR-023),
                            // avec son essai de quatorze jours.
                            _TrialCard(
                              onTap: _submitting
                                  ? null
                                  : () => context.go('/sign-up'),
                            ),
                            const SizedBox(height: WoussonSpacing.sm),
                            Wrap(
                              alignment: WrapAlignment.center,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: <Widget>[
                                Text(
                                  context.l10n.signInNewHere,
                                  style: text.bodyMedium?.copyWith(
                                    color: WoussonColors.textMuted,
                                  ),
                                ),
                                TextButton(
                                  onPressed: _submitting
                                      ? null
                                      : () => context.go('/sign-up'),
                                  child: Text(
                                    context.l10n.signInCreateAccount,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),

                            // Celui qu'on a invite n'a pas de compte a
                            // creer : son lien l'amene a son organisation.
                            Text(
                              context.l10n.signInByInvitation,
                              textAlign: TextAlign.center,
                              style: text.bodySmall?.copyWith(
                                color: WoussonColors.textMuted,
                              ),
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
        ),
      ),
    );
  }
}

/// « ou », entre deux filets.
class _Or extends StatelessWidget {
  const _Or({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        const Expanded(child: Divider(color: WoussonColors.border)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: WoussonSpacing.md),
          child: Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: WoussonColors.textMuted),
          ),
        ),
        const Expanded(child: Divider(color: WoussonColors.border)),
      ],
    );
  }
}

/// L'essai de quatorze jours, de la largeur du formulaire. Il mene a
/// l'inscription.
class _TrialCard extends StatelessWidget {
  const _TrialCard({required this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return Material(
      color: WoussonColors.blueLightest,
      borderRadius: WoussonRadius.largeBorder,
      child: InkWell(
        onTap: onTap,
        borderRadius: WoussonRadius.largeBorder,
        child: Padding(
          padding: const EdgeInsets.all(WoussonSpacing.md),
          child: Row(
            children: <Widget>[
              Container(
                width: 40,
                height: 40,
                decoration: const BoxDecoration(
                  color: WoussonColors.white,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.schedule_outlined,
                  size: 20,
                  color: WoussonColors.bluePrimary,
                ),
              ),
              const SizedBox(width: WoussonSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      context.l10n.signInTrialTitle,
                      style: text.titleSmall?.copyWith(
                        color: WoussonColors.bluePrimary,
                      ),
                    ),
                    const SizedBox(height: WoussonSpacing.xs),
                    Text(
                      context.l10n.signInTrialBody,
                      style: text.bodyMedium?.copyWith(
                        color: WoussonColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: WoussonSpacing.sm),
              const Icon(
                Icons.arrow_forward,
                size: 20,
                color: WoussonColors.bluePrimary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
