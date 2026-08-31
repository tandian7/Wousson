import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

import '../../../app/providers.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../shared/widgets/brand/wousson_logo.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_loader.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../../../shared/widgets/wousson_text_field.dart';
import '../../profile/domain/user_profile.dart';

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

enum _Step { idle, working, profile, joined, failed }

class _AcceptInvitationScreenState
    extends ConsumerState<AcceptInvitationScreen> {
  _Step _step = _Step.idle;
  String? _message;
  String? _organizationName;

  final _lastName = TextEditingController();
  final _firstName = TextEditingController();
  final _phone = TextEditingController();

  bool _savingProfile = false;
  String? _profileError;

  @override
  void dispose() {
    _lastName.dispose();
    _firstName.dispose();
    _phone.dispose();
    super.dispose();
  }

  bool get _identityComplete =>
      _lastName.text.trim().isNotEmpty && _firstName.text.trim().isNotEmpty;

  /// Enregistre l'identite, puis ouvre l'application.
  ///
  /// UN ECHEC N'ENFERME PERSONNE. L'appartenance est deja acquise : si
  /// l'ecriture du profil rate, on le dit et on laisse entrer. Bloquer ici
  /// couterait l'acces pour une ligne de texte.
  Future<void> _saveProfile() async {
    setState(() {
      _savingProfile = true;
      _profileError = null;
    });

    try {
      await ref
          .read(profileRepositoryProvider)
          .updateIdentity(
            fullName: UserProfile.joinName(_firstName.text, _lastName.text),
            phone: _phone.text,
          );
      ref.invalidate(userProfileProvider);
      ref.invalidate(userContextProvider);
    } on Object {
      if (!mounted) return;
      setState(() {
        _savingProfile = false;
        _profileError =
            'Vos informations n ont pas pu etre enregistrees. Vous pourrez '
            'les saisir depuis Parametres.';
      });
      return;
    }

    if (!mounted) return;
    setState(() {
      _savingProfile = false;
      _step = _Step.joined;
    });
  }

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

      // Le nom deja connu sert de valeur de depart : reinvite, on ne
      // redemande pas ce qui est renseigne.
      final profile = await ref.read(userProfileProvider.future);
      if (!mounted) return;

      _lastName.text = profile?.lastName ?? '';
      _firstName.text = profile?.firstName ?? '';
      _phone.text = profile?.phone ?? '';

      setState(() {
        _step = _Step.profile;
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
    return switch (_step) {
      _Step.idle || _Step.working => const <Widget>[
        WoussonLoader(message: 'Verification de votre invitation'),
      ],

      _Step.profile => <Widget>[
        WoussonNotification.success(
          title: 'Bienvenue',
          message: _organizationName == null
              ? 'Vous avez rejoint votre organisation.'
              : 'Vous avez rejoint $_organizationName.',
        ),
        const SizedBox(height: WoussonSpacing.lg),
        Text(
          'Vos informations',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: WoussonSpacing.md),
        WoussonTextField(
          controller: _lastName,
          label: 'Nom',
          enabled: !_savingProfile,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: WoussonSpacing.md),
        WoussonTextField(
          controller: _firstName,
          label: 'Prenom',
          enabled: !_savingProfile,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: WoussonSpacing.md),
        WoussonTextField(
          controller: _phone,
          label: 'Telephone',
          keyboardType: TextInputType.phone,
          enabled: !_savingProfile,
        ),
        if (_profileError != null) ...<Widget>[
          const SizedBox(height: WoussonSpacing.md),
          WoussonNotification.error(message: _profileError!),
        ],
        const SizedBox(height: WoussonSpacing.lg),
        WoussonButton.primary(
          label: 'Continuer',
          expanded: true,
          loading: _savingProfile,
          // Nom et prenom identifient chaque saisie aupres de l'equipe :
          // c'est ici qu'on les obtient, ou jamais.
          onPressed: _identityComplete && !_savingProfile ? _saveProfile : null,
        ),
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
