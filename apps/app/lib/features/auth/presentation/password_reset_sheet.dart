import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/auth/auth_repository.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../../../shared/widgets/wousson_text_field.dart';

/// Demande de reinitialisation du mot de passe.
///
/// LA MEME REPONSE DANS TOUS LES CAS. Que l'adresse existe ou non,
/// l'utilisateur lit « si un compte existe pour cette adresse, un lien
/// vient de partir ». Distinguer les deux ferait de cet ecran un annuaire :
/// on saisirait des adresses jusqu'a trouver celles qui repondent.
///
/// C'est la meme regle que l'ecran de connexion, qui ne dit jamais si c'est
/// l'adresse ou le mot de passe qui est faux.
///
/// Une seule exception : le quota d'envoi atteint se dit. L'utilisateur doit
/// savoir qu'il attendra, sinon il redemande dix fois.
class PasswordResetSheet extends ConsumerStatefulWidget {
  const PasswordResetSheet({this.email = '', super.key});

  /// Adresse deja saisie sur l'ecran de connexion, reprise telle quelle.
  final String email;

  @override
  ConsumerState<PasswordResetSheet> createState() => _PasswordResetSheetState();
}

class _PasswordResetSheetState extends ConsumerState<PasswordResetSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _controller = TextEditingController(
    text: widget.email,
  );

  bool _submitting = false;
  bool _sent = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _submitting = true;
      _error = null;
    });

    final result = await ref
        .read(authRepositoryProvider)
        .requestPasswordReset(_controller.text);

    if (!mounted) return;
    setState(() {
      _submitting = false;
      switch (result) {
        case PasswordResetRequested():
          _sent = true;
        case PasswordResetUnavailable(:final reason):
          _error = reason;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: WoussonSpacing.lg,
        right: WoussonSpacing.lg,
        top: WoussonSpacing.lg,
        bottom: MediaQuery.viewInsetsOf(context).bottom + WoussonSpacing.lg,
      ),
      child: SingleChildScrollView(
        child: _sent ? _buildSent(context) : _buildForm(context),
      ),
    );
  }

  Widget _buildForm(BuildContext context) {
    final theme = Theme.of(context);

    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text('Mot de passe oublié', style: theme.textTheme.titleMedium),
          const SizedBox(height: WoussonSpacing.xs),
          Text(
            'Saisissez l’adresse de votre compte. Vous recevrez un lien pour '
            'choisir un nouveau mot de passe.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: WoussonColors.blueLight,
            ),
          ),
          const SizedBox(height: WoussonSpacing.lg),

          WoussonTextField(
            label: 'Adresse e-mail',
            controller: _controller,
            enabled: !_submitting,
            autofocus: widget.email.isEmpty,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            prefixIcon: Icons.mail_outline,
            autofillHints: const <String>[AutofillHints.email],
            onSubmitted: (_) => _submit(),
            validator: (value) {
              final text = value?.trim() ?? '';
              if (text.isEmpty) return 'Saisissez votre adresse.';
              if (!text.contains('@') || text.length < 5) {
                return 'Cette adresse ne semble pas valide.';
              }
              return null;
            },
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
            label: 'Envoyer le lien',
            onPressed: _submit,
            loading: _submitting,
            expanded: true,
          ),
          const SizedBox(height: WoussonSpacing.sm),
          WoussonButton.secondary(
            label: 'Annuler',
            onPressed: _submitting ? null : () => Navigator.of(context).pop(),
            expanded: true,
          ),
        ],
      ),
    );
  }

  Widget _buildSent(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text('Vérifiez vos courriels', style: theme.textTheme.titleMedium),
        const SizedBox(height: WoussonSpacing.md),
        WoussonNotification(
          // Formulation conditionnelle, et c'est le point : elle ne confirme
          // pas que le compte existe.
          message:
              'Si un compte existe pour ${_controller.text.trim()}, un lien '
              'vient d’y être envoyé. Il expire au bout d’une heure.',
        ),
        const SizedBox(height: WoussonSpacing.md),
        Text(
          'Le courriel peut mettre quelques minutes à arriver, et finir dans '
          'les indesirables.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: WoussonColors.blueLight,
          ),
        ),
        const SizedBox(height: WoussonSpacing.lg),
        WoussonButton.primary(
          label: 'Terminer',
          expanded: true,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}
