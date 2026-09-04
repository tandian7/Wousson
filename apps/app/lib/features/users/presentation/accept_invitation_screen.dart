import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../app/router.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../shared/widgets/brand/wousson_logo.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_loader.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../../../shared/widgets/wousson_text_field.dart';
import '../../profile/domain/user_profile.dart';
import '../domain/invitation.dart';
import 'member_labels.dart';
import 'users_providers.dart';

/// Premiere inscription, a partir d'une invitation.
///
/// CE N'EST PAS UN ECRAN DE CONNEXION, et la difference porte tout le
/// reste. Une invitation valide dit « cette personne a le droit de
/// rejoindre cette organisation avec ce role » ; elle ne dit pas « cette
/// personne a deja un compte utilisable ». Un compte cree par invitation
/// n'a ni nom ni mot de passe : le mener droit au tableau de bord le
/// laisserait dehors des l'expiration de la session du lien.
///
/// L'ECRAN LIT, PUIS ECRIT -- jamais l'inverse. `invitation_preview`
/// valide le jeton et decrit ce qui est propose ; rien n'est ecrit tant
/// que le formulaire n'est pas valide. Accepter des l'ouverture du lien
/// consommait l'invitation de quiconque fermait l'onglet.
///
/// LE JETON NE PROUVE RIEN A LUI SEUL. Les deux fonctions serveur exigent
/// une session, une adresse confirmee, et la meme adresse que celle
/// invitee. Et l'acceptation ne recoit QUE le jeton : l'organisation, la
/// ferme et le role sont relus depuis l'invitation, jamais recus du
/// navigateur.
class AcceptInvitationScreen extends ConsumerStatefulWidget {
  const AcceptInvitationScreen({required this.token, super.key});

  final String? token;

  @override
  ConsumerState<AcceptInvitationScreen> createState() =>
      _AcceptInvitationScreenState();
}

enum _Step {
  /// Lecture de l'invitation.
  reading,

  /// Compte a constituer : nom, mot de passe.
  onboarding,

  /// Compte deja constitue : il ne reste qu'a rejoindre.
  confirming,

  /// C'est fait.
  joined,

  /// Aucune session : le lien n'en a pas ouvert.
  signInFirst,

  failed,
}

class _AcceptInvitationScreenState
    extends ConsumerState<AcceptInvitationScreen> {
  /// Combien de temps on attend que la session du lien s'etablisse.
  static const Duration _sessionWait = Duration(seconds: 15);

  /// Meme regle que `minimum_password_length` cote serveur. La saisie la
  /// rappelle ; c'est GoTrue qui la fait respecter.
  static const int _minimumPassword = 8;

  _Step _step = _Step.reading;
  InvitationRefusal? _refusal;
  InvitationPreview? _invitation;
  String? _organizationJoined;

  /// La lecture ne part qu'une fois, quoi qu'il arrive au flux de session
  /// ensuite.
  bool _started = false;
  Timer? _patience;

  final _lastName = TextEditingController();
  final _firstName = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _passwordAgain = TextEditingController();

  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    // Une session qui n'arrive jamais ne doit pas laisser un chargement
    // sans fin : au bout du compte, on propose de se connecter.
    _patience = Timer(_sessionWait, () {
      if (mounted && !_started) setState(() => _step = _Step.signInFirst);
    });
  }

  @override
  void dispose() {
    _patience?.cancel();
    _lastName.dispose();
    _firstName.dispose();
    _phone.dispose();
    _password.dispose();
    _passwordAgain.dispose();
    super.dispose();
  }

  /// Les deux saisies de mot de passe different-elles ?
  ///
  /// Une faute de frappe sur un mot de passe qu'on ne relit pas fermerait
  /// le compte de quelqu'un qui n'a aucune autre cle.
  bool get _passwordsDiffer =>
      _passwordAgain.text.isNotEmpty && _passwordAgain.text != _password.text;

  bool get _formComplete =>
      _lastName.text.trim().isNotEmpty &&
      _firstName.text.trim().isNotEmpty &&
      _password.text.length >= _minimumPassword &&
      _passwordAgain.text == _password.text;

  /// Lit l'invitation. N'ecrit rien.
  Future<void> _read({required bool signedIn}) async {
    final token = widget.token;

    if (token == null || token.isEmpty) {
      setState(() {
        _step = _Step.failed;
        _refusal = InvitationRefusal.unknownOrOtherAccount;
      });
      return;
    }

    if (!signedIn) {
      setState(() => _step = _Step.signInFirst);
      return;
    }

    try {
      final invitation = await ref
          .read(usersRepositoryProvider)
          .previewInvitation(token);
      if (!mounted) return;

      // Le nom deja connu sert de valeur de depart.
      //
      // LU AU DEPOT, PAS AU PROVIDER. `userProfileProvider` n'est observe
      // par personne sur cet ecran hors coquille : le lire par `.future`
      // le cree, le laisse sans auditeur, et Riverpod le jette avant
      // qu'il n'ait repondu. L'attente ne se terminait jamais.
      final profile = await _knownProfile();
      if (!mounted) return;

      _firstName.text = profile?.firstName ?? '';
      _lastName.text = profile?.lastName ?? '';
      _phone.text = profile?.phone ?? '';

      setState(() {
        _invitation = invitation;
        _step = invitation.profileComplete
            ? _Step.confirming
            : _Step.onboarding;
      });
    } on InvitationNotAccepted catch (refus) {
      if (!mounted) return;
      setState(() {
        _step = _Step.failed;
        _refusal = refus.reason;
      });
    }
  }

  /// Identite deja enregistree, ou `null`. Une lecture ratee n'empeche
  /// pas de saisir : elle laisse simplement les champs vides.
  Future<UserProfile?> _knownProfile() async {
    try {
      return await ref.read(profileRepositoryProvider).current();
    } on Object {
      return null;
    }
  }

  /// Constitue le compte, puis rejoint l'organisation.
  ///
  /// L'ORDRE N'EST PAS INDIFFERENT. Le mot de passe d'abord -- c'est lui
  /// qui permet de revenir -- puis l'identite, puis seulement
  /// l'acceptation. Une invitation ne doit pas etre consommee par un
  /// parcours interrompu avant d'aboutir : tant que `accept_invitation`
  /// n'a pas repondu, elle reste `pending` et le lien reste bon.
  Future<void> _submit() async {
    setState(() {
      _submitting = true;
      _error = null;
    });

    if (_step == _Step.onboarding) {
      try {
        await ref.read(authRepositoryProvider).updatePassword(_password.text);
      } on Object {
        _stop(
          'Votre mot de passe n a pas pu etre enregistre. Reessayez : c est '
          'lui qui vous permettra de revenir.',
        );
        return;
      }

      try {
        await ref
            .read(profileRepositoryProvider)
            .updateIdentity(
              fullName: UserProfile.joinName(_firstName.text, _lastName.text),
              phone: _phone.text,
            );
      } on Object {
        _stop(
          'Votre nom n a pas pu etre enregistre. Reessayez : c est lui qui '
          'signera vos saisies aupres de votre equipe.',
        );
        return;
      }
    }

    try {
      final accepted = await ref
          .read(usersRepositoryProvider)
          .acceptInvitation(widget.token!);

      // Le contexte change : nouvelle organisation, nouveau role, nouveau
      // perimetre. Le routeur suivra tout seul.
      ref
        ..invalidate(userContextProvider)
        ..invalidate(userProfileProvider);

      if (!mounted) return;
      setState(() {
        _submitting = false;
        _step = _Step.joined;
        _organizationJoined = accepted.organizationName;
      });
    } on InvitationNotAccepted catch (refus) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _step = _Step.failed;
        _refusal = refus.reason;
      });
    }
  }

  void _stop(String message) {
    if (!mounted) return;
    setState(() {
      _submitting = false;
      _error = message;
    });
  }

  /// Ce que l'invite doit faire, pas seulement ce qui a rate.
  static String _explain(InvitationRefusal reason) => switch (reason) {
    InvitationRefusal.unknownOrOtherAccount =>
      'Cette invitation ne concerne pas ce compte, ou elle n existe plus. '
          'Verifiez que vous etes connecte avec l adresse invitee.',
    InvitationRefusal.expired =>
      'Cette invitation a expire. Demandez-en une nouvelle au responsable '
          'de votre organisation.',
    InvitationRefusal.alreadyUsed =>
      'Cette invitation a deja ete utilisee. Vous etes sans doute deja '
          'membre : connectez-vous simplement.',
    InvitationRefusal.otherOrganization =>
      'Ce compte appartient deja a une autre organisation. Faites-vous '
          'retirer de celle-ci, ou utilisez une autre adresse.',
    InvitationRefusal.unavailable =>
      'Serveur injoignable. Verifiez votre connexion et reessayez.',
  };

  @override
  Widget build(BuildContext context) {
    // LA SESSION S'OBSERVE, ELLE NE SE CONSTATE PAS.
    //
    // C'ETAIT LA PANNE. Cet ecran lisait `authUserProvider.value` dans un
    // callback de fin de premiere image, alors que le flux de session
    // n'avait pas encore emis -- il emet dans une micro-tache, et les
    // callbacks de fin d'image passent avant. La valeur etait donc `null`
    // pour TOUT LE MONDE, session valide comprise : l'invite lisait
    // « connectez-vous d'abord », son seul bouton le deposait sur
    // l'accueil, et il y trouvait « Aucun acces » sans avoir jamais
    // rejoint quoi que ce soit.
    //
    // `watch` plutot que `read` : c'est aussi ce qui tient le provider
    // vivant le temps de la lecture.
    final session = ref.watch(authUserProvider);
    if (!_started && !session.isLoading) {
      _started = true;
      _patience?.cancel();
      final signedIn = session.value != null;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _read(signedIn: signedIn),
      );
    }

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

  /// Ce qu'on propose de rejoindre : organisation, role, ferme.
  ///
  /// L'invite doit reconnaitre ce qu'il accepte AVANT de l'accepter.
  /// « Vous avez rejoint votre organisation », affiche apres coup, ne lui
  /// laissait rien a verifier.
  Widget _offer() {
    final invitation = _invitation!;
    final lines = <String>[
      if (invitation.organizationName != null) invitation.organizationName!,
      roleLabel(invitation.role),
      if (invitation.farmName != null) invitation.farmName!,
    ];

    // Ton neutre par defaut : ce n'est ni un succes ni un echec, c'est ce
    // qu'on lui propose.
    return WoussonNotification(
      title: 'Votre invitation',
      message: lines.join(' - '),
    );
  }

  /// L'adresse vient de l'invitation. Elle ne se saisit pas : la changer
  /// ferait de l'invitation celle de quelqu'un d'autre, et le serveur la
  /// refuserait de toute facon.
  Widget _invitedEmail(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'Adresse',
          style: theme.textTheme.labelMedium?.copyWith(
            color: WoussonColors.blueLight,
          ),
        ),
        const SizedBox(height: WoussonSpacing.xs),
        Text(_invitation!.email, style: theme.textTheme.bodyLarge),
      ],
    );
  }

  List<Widget> _body(BuildContext context) {
    return switch (_step) {
      _Step.reading => const <Widget>[
        WoussonLoader(message: 'Verification de votre invitation'),
      ],

      // Le lien n'a pas ouvert de session : deja consomme par un antivirus
      // de messagerie, ou ouvert dans un autre navigateur. L'INVITATION,
      // ELLE, RESTE BONNE -- on emmene donc le jeton jusqu'a la connexion,
      // et le routeur ramene ici juste apres.
      _Step.signInFirst => <Widget>[
        WoussonNotification.error(
          title: 'Connexion requise',
          message:
              'Ce lien n a pas ouvert de session. Connectez-vous avec l '
              'adresse invitee : votre invitation vous attend.',
        ),
        const SizedBox(height: WoussonSpacing.lg),
        if (widget.token != null && widget.token!.isNotEmpty)
          WoussonButton.primary(
            label: 'Se connecter',
            expanded: true,
            onPressed: () => context.go(signInWithInvitation(widget.token!)),
          ),
      ],

      _Step.onboarding => <Widget>[
        _offer(),
        const SizedBox(height: WoussonSpacing.lg),
        Text(
          'Creer votre compte',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: WoussonSpacing.md),
        _invitedEmail(context),
        const SizedBox(height: WoussonSpacing.md),
        WoussonTextField(
          controller: _firstName,
          label: 'Prenom',
          enabled: !_submitting,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: WoussonSpacing.md),
        WoussonTextField(
          controller: _lastName,
          label: 'Nom',
          enabled: !_submitting,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: WoussonSpacing.md),
        WoussonTextField(
          controller: _phone,
          label: 'Telephone',
          helper: 'Facultatif.',
          keyboardType: TextInputType.phone,
          enabled: !_submitting,
        ),
        const SizedBox(height: WoussonSpacing.md),
        WoussonTextField(
          controller: _password,
          label: 'Mot de passe',
          helper:
              '$_minimumPassword caracteres au minimum. C est lui qui vous '
              'permettra de revenir.',
          obscureText: true,
          enabled: !_submitting,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: WoussonSpacing.md),
        WoussonTextField(
          controller: _passwordAgain,
          label: 'Confirmer le mot de passe',
          helper: _passwordsDiffer ? 'Les deux saisies different.' : null,
          obscureText: true,
          enabled: !_submitting,
          onChanged: (_) => setState(() {}),
        ),
        if (_error != null) ...<Widget>[
          const SizedBox(height: WoussonSpacing.md),
          WoussonNotification.error(message: _error!),
        ],
        const SizedBox(height: WoussonSpacing.lg),
        WoussonButton.primary(
          label: 'Creer mon compte',
          expanded: true,
          loading: _submitting,
          onPressed: _formComplete && !_submitting ? _submit : null,
        ),
      ],

      // Compte deja constitue : ni nom ni mot de passe a redemander. Il
      // reste l'invitation a accepter, et elle seule.
      _Step.confirming => <Widget>[
        _offer(),
        const SizedBox(height: WoussonSpacing.md),
        _invitedEmail(context),
        if (_error != null) ...<Widget>[
          const SizedBox(height: WoussonSpacing.md),
          WoussonNotification.error(message: _error!),
        ],
        const SizedBox(height: WoussonSpacing.lg),
        WoussonButton.primary(
          label: 'Rejoindre',
          expanded: true,
          loading: _submitting,
          onPressed: _submitting ? null : _submit,
        ),
      ],

      _Step.joined => <Widget>[
        WoussonNotification.success(
          title: 'Bienvenue',
          message: _organizationJoined == null
              ? 'Vous avez rejoint votre organisation.'
              : 'Vous avez rejoint $_organizationJoined.',
        ),
        const SizedBox(height: WoussonSpacing.lg),
        WoussonButton.primary(
          label: 'Ouvrir mon espace',
          expanded: true,
          onPressed: () => context.go(AppRoutes.root),
        ),
      ],

      _Step.failed => <Widget>[
        WoussonNotification.error(
          title: 'Invitation non acceptee',
          message: _explain(_refusal ?? InvitationRefusal.unavailable),
        ),
        const SizedBox(height: WoussonSpacing.lg),
        WoussonButton.secondary(
          label: 'Aller a la connexion',
          expanded: true,
          onPressed: () => context.go(AppRoutes.signIn),
        ),
      ],
    };
  }
}
