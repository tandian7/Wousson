import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../shared/widgets/brand/wousson_logo.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_loader.dart';
import '../../../shared/widgets/wousson_notification.dart';

/// Acceptation d'une invitation.
///
/// Dernier maillon de la chaine : l'invite arrive ici depuis le lien recu,
/// deja authentifie par le lien magique de Supabase.
///
/// Le jeton ne prouve rien a lui seul. `accept_invitation` verifie que
/// l'adresse du compte connecte correspond a celle invitee : sans ce
/// controle, quiconque intercepterait le lien rejoindrait l'organisation
/// sous sa propre identite.
class AcceptInvitationScreen extends ConsumerStatefulWidget {
  const AcceptInvitationScreen({required this.token, super.key});

  final String? token;

  @override
  ConsumerState<AcceptInvitationScreen> createState() =>
      _AcceptInvitationScreenState();
}

enum _Step { idle, working, joined, failed }

class _AcceptInvitationScreenState
    extends ConsumerState<AcceptInvitationScreen> {
  _Step _step = _Step.idle;
  String? _message;
  String? _organizationName;

  @override
  void initState() {
    super.initState();
    // L'utilisateur n'a rien a confirmer : il a deja clique sur le lien.
    WidgetsBinding.instance.addPostFrameCallback((_) => _accept());
  }

  Future<void> _accept() async {
    final token = widget.token;

    if (token == null || token.isEmpty) {
      setState(() {
        _step = _Step.failed;
        _message =
            'Ce lien est incomplet. Demandez une nouvelle invitation au '
            'responsable de votre ferme.';
      });
      return;
    }

    if (ref.read(authUserProvider).value == null) {
      setState(() {
        _step = _Step.failed;
        _message =
            'Connectez-vous d abord, puis rouvrez le lien recu par '
            'courriel.';
      });
      return;
    }

    setState(() {
      _step = _Step.working;
      _message = null;
    });

    try {
      final result = await ref
          .read(supabaseClientProvider)
          .rpc<Map<String, Object?>>(
            'accept_invitation',
            params: <String, Object?>{'p_token': token},
          );

      // Le contexte change : nouvelle organisation, nouveau role, nouveau
      // perimetre. Le routeur suivra tout seul.
      ref.invalidate(userContextProvider);
      final context = await ref.read(userContextProvider.future);

      if (!mounted) return;
      setState(() {
        _step = _Step.joined;
        _organizationName =
            context.organizationName ?? result['organization_id']?.toString();
      });
    } on supabase.PostgrestException catch (error) {
      if (!mounted) return;
      setState(() {
        _step = _Step.failed;
        // Les messages viennent de la fonction SQL et sont deja formules
        // pour un humain. On n'expose ni SQLSTATE ni trace.
        _message = switch (error.code) {
          '42501' =>
            'Cette invitation ne concerne pas ce compte, ou elle n existe '
                'plus. Verifiez que vous etes connecte avec l adresse '
                'invitee.',
          '22023' =>
            'Cette invitation a expire ou a deja ete utilisee. Demandez-en '
                'une nouvelle.',
          _ => 'L invitation n a pas pu etre acceptee.',
        };
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _step = _Step.failed;
        _message =
            'Serveur injoignable. Verifiez votre connexion et reessayez.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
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
                  ..._body(context),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _body(BuildContext context) {
    final theme = Theme.of(context);

    return switch (_step) {
      _Step.idle || _Step.working => const <Widget>[
        WoussonLoader(message: 'Verification de votre invitation'),
      ],

      _Step.joined => <Widget>[
        WoussonNotification.success(
          title: 'Bienvenue',
          message: _organizationName == null
              ? 'Vous avez rejoint votre organisation.'
              : 'Vous avez rejoint $_organizationName.',
        ),
        const SizedBox(height: WoussonSpacing.lg),
        WoussonButton.primary(
          label: 'Commencer',
          expanded: true,
          onPressed: () => context.go('/'),
        ),
      ],

      _Step.failed => <Widget>[
        WoussonNotification.error(
          title: 'Invitation non acceptee',
          message: _message ?? 'Une erreur est survenue.',
        ),
        const SizedBox(height: WoussonSpacing.md),
        Text(
          'Une invitation ne vaut que pour l adresse a laquelle elle a ete '
          'envoyee, et une seule fois.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(
            color: WoussonColors.blueLight,
          ),
        ),
        const SizedBox(height: WoussonSpacing.lg),
        WoussonButton.secondary(
          label: 'Continuer sans rejoindre',
          expanded: true,
          onPressed: () => context.go('/'),
        ),
      ],
    };
  }
}
