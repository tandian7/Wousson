import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/i18n/l10n.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../../../shared/widgets/wousson_text_field.dart';
import '../data/signup_repository.dart';
import 'onboarding_frame.dart';

/// Creer son compte, sans passer par l'equipe Wousson (ADR-023).
///
/// UNE ADRESSE, UN MOT DE PASSE, UNE CASE. Les documents juridiques ne
/// s'affichent pas ici, a la demande du produit : ils restent sur le site
/// public et dans le profil. Le serveur enregistre la version acceptee.
///
/// Le nom de la ferme vient
/// apres la confirmation : demander tout d'un coup a quelqu'un qui n'a pas
/// encore prouve son adresse ferait saisir deux fois celui dont le
/// courriel se perd.
///
/// LA REPONSE NE DIT JAMAIS SI L'ADRESSE AVAIT DEJA UN COMPTE. Le serveur
/// repond pareil dans les deux cas, et l'ecran aussi.
class SignUpScreen extends ConsumerStatefulWidget {
  const SignUpScreen({super.key});

  @override
  ConsumerState<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends ConsumerState<SignUpScreen> {
  static const int _longueurMinimale = 8;

  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _accepted = false;
  bool _obscure = true;
  bool _submitting = false;
  String? _error;

  /// L'adresse a laquelle le courriel est parti. Non nulle : c'est fait.
  String? _sentTo;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (!_accepted) {
      setState(() => _error = context.l10n.signupAcceptRequired);
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    final email = _emailController.text.trim();
    final result = await ref
        .read(signupRepositoryProvider)
        .requestSignup(email: email, password: _passwordController.text);
    if (!mounted) return;

    setState(() {
      _submitting = false;
      switch (result) {
        case SignupRequested():
          _sentTo = email;
        case SignupTermsOutdated():
          _accepted = false;
          _error = context.l10n.signupTermsOutdated;
        case SignupRefused(:final reason):
          _error = reason;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final sent = _sentTo;
    if (sent != null) {
      return OnboardingFrame(
        children: <Widget>[
          WoussonNotification.success(
            title: context.l10n.signupSentTitle,
            message: context.l10n.signupSentMessage(sent),
          ),
          const SizedBox(height: WoussonSpacing.lg),
          WoussonButton.secondary(
            label: context.l10n.authBackToSignIn,
            expanded: true,
            onPressed: () => context.go('/sign-in'),
          ),
        ],
      );
    }

    final hint = Theme.of(
      context,
    ).textTheme.bodySmall?.copyWith(color: WoussonColors.textMuted);

    return OnboardingFrame(
      children: <Widget>[
        Text(
          context.l10n.signupTitle,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: WoussonSpacing.xs),
        Text(
          context.l10n.signupTrialHint,
          textAlign: TextAlign.center,
          style: hint,
        ),
        const SizedBox(height: WoussonSpacing.lg),
        Form(
          key: _formKey,
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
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
                    if (!text.contains('@')) return context.l10n.emailInvalid;
                    return null;
                  },
                ),
                const SizedBox(height: WoussonSpacing.md),
                WoussonTextField(
                  label: context.l10n.passwordLabel,
                  controller: _passwordController,
                  enabled: !_submitting,
                  obscureText: _obscure,
                  textInputAction: TextInputAction.done,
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
                  validator: (value) => (value?.length ?? 0) < _longueurMinimale
                      ? context.l10n.signupPasswordTooShort(_longueurMinimale)
                      : null,
                ),
                const SizedBox(height: WoussonSpacing.md),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: _accepted,
                  onChanged: _submitting
                      ? null
                      : (value) => setState(() => _accepted = value ?? false),
                  title: Text(
                    context.l10n.signupAcceptTerms,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
                if (_error != null) ...<Widget>[
                  const SizedBox(height: WoussonSpacing.md),
                  WoussonNotification.error(
                    message: _error!,
                    onDismiss: () => setState(() => _error = null),
                  ),
                ],
                const SizedBox(height: WoussonSpacing.md),
                // DESACTIVE TANT QUE LA CASE N'EST PAS COCHEE. Le serveur
                // refuse de toute facon une inscription sans les conditions
                // en vigueur : le bouton ne fait que le dire plus tot.
                WoussonButton.primary(
                  label: context.l10n.signupButton,
                  loading: _submitting,
                  expanded: true,
                  onPressed: _submitting || !_accepted ? null : _submit,
                ),
                const SizedBox(height: WoussonSpacing.sm),
                Center(
                  child: TextButton(
                    onPressed: _submitting
                        ? null
                        : () => context.go('/sign-in'),
                    child: Text(context.l10n.signupHaveAccount),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
