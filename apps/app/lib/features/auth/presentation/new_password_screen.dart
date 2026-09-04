import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/errors/user_message.dart';
import '../../../shared/widgets/brand/wousson_logo.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../../../shared/widgets/wousson_text_field.dart';

/// Choix d'un nouveau mot de passe.
///
/// On arrive ici par le lien recu par courriel. Ce lien ouvre une session :
/// c'est elle qui autorise le changement, et c'est pourquoi le mot de passe
/// ACTUEL n'est pas demande -- c'est justement celui qu'on a oublie.
///
/// Sans session, l'ecran ne propose rien. Le lien a expire, ou quelqu'un est
/// arrive ici par l'URL : dans les deux cas il n'y a rien a changer.
class NewPasswordScreen extends ConsumerStatefulWidget {
  const NewPasswordScreen({super.key});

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
          action:
              'Le mot de passe n a pas pu etre change. Le lien a peut-etre '
              'expire : demandez-en un nouveau.',
        ).message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(authUserProvider);

    return Scaffold(
      body: SafeArea(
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
                  if (session.isLoading)
                    const Center(child: CircularProgressIndicator())
                  else if (session.value == null)
                    ..._expired(context)
                  else if (_done)
                    ..._success(context)
                  else
                    ..._form(context),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _expired(BuildContext context) => <Widget>[
    const WoussonNotification.error(
      title: 'Lien invalide',
      message:
          'Ce lien a expire ou a deja servi. Demandez-en un nouveau depuis '
          'l ecran de connexion.',
    ),
    const SizedBox(height: WoussonSpacing.lg),
    WoussonButton.primary(
      label: 'Retour a la connexion',
      expanded: true,
      onPressed: () => context.go('/sign-in'),
    ),
  ];

  List<Widget> _success(BuildContext context) => <Widget>[
    const WoussonNotification.success(
      title: 'Mot de passe change',
      message: 'Vous pouvez desormais vous connecter avec.',
    ),
    const SizedBox(height: WoussonSpacing.lg),
    WoussonButton.primary(
      label: 'Continuer',
      expanded: true,
      onPressed: () => context.go('/'),
    ),
  ];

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
              'Nouveau mot de passe',
              style: theme.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: WoussonSpacing.xs),
            Text(
              'Choisissez un mot de passe d au moins $_minimumLength '
              'caracteres.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: WoussonColors.blueLight,
              ),
            ),
            const SizedBox(height: WoussonSpacing.lg),

            WoussonTextField(
              label: 'Nouveau mot de passe',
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
                tooltip: _obscure ? 'Afficher' : 'Masquer',
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
              validator: (value) {
                final text = value ?? '';
                if (text.length < _minimumLength) {
                  return '$_minimumLength caracteres au minimum.';
                }
                return null;
              },
            ),
            const SizedBox(height: WoussonSpacing.md),

            WoussonTextField(
              label: 'Confirmer',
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
                  : 'Les deux saisies ne correspondent pas.',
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
              label: 'Enregistrer',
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
