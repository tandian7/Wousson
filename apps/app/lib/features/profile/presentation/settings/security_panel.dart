import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/providers.dart';
import '../../../../app/theme/wousson_theme.dart';
import '../../../../core/errors/user_message.dart';
import '../../../../shared/widgets/wousson_button.dart';
import '../../../../shared/widgets/wousson_notification.dart';
import '../../../../shared/widgets/wousson_text_field.dart';
import 'settings_shared.dart';

/// Ce qui ouvre le compte.
///
/// LE MOT DE PASSE ACTUEL EST EXIGE. Sans lui, un poste laisse deverrouille
/// dix minutes suffirait a prendre le compte -- et en Guinee, un telephone
/// se prete.
///
/// L'ADRESSE NE CHANGE PAS TOUT DE SUITE. Un message part vers la NOUVELLE
/// adresse ; tant que son lien n'est pas ouvert, la connexion se fait avec
/// l'ancienne. C'est ce qui empeche de se verrouiller dehors avec une
/// faute de frappe.
///
/// DEUX PREUVES, DANS CET ORDRE : le mot de passe d'abord -- [_run]
/// re-authentifie avant d'envoyer quoi que ce soit -- puis l'acces a la
/// nouvelle boite. `secure_email_change_enabled` est donc a `false` : le
/// second courriel, vers l'ancienne adresse, ferait une troisieme preuve
/// dont personne n'a besoin, et c'est lui qui bloquait les changements a
/// une confirmation sur deux.
///
/// L'ATTENTE SE VOIT. Une demande envoyee et pas encore confirmee
/// n'apparaissait nulle part : le formulaire redevenait vide, comme avant
/// la demande, et l'utilisateur cherchait la panne du cote de son mot de
/// passe.
class SecurityPanel extends ConsumerStatefulWidget {
  const SecurityPanel({super.key});

  @override
  ConsumerState<SecurityPanel> createState() => _SecurityPanelState();
}

class _SecurityPanelState extends ConsumerState<SecurityPanel> {
  final _current = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _email = TextEditingController();

  static const int _minimumLength = 8;

  bool _busy = false;
  String? _error;
  String? _done;

  @override
  void dispose() {
    _current.dispose();
    _password.dispose();
    _confirm.dispose();
    _email.dispose();
    super.dispose();
  }

  bool get _canChangePassword =>
      _current.text.isNotEmpty &&
      _password.text.length >= _minimumLength &&
      _password.text == _confirm.text;

  bool get _canChangeEmail =>
      _current.text.isNotEmpty && _email.text.trim().contains('@');

  /// Verifie le mot de passe actuel, puis execute.
  ///
  /// LA VERIFICATION D'ABORD, ET SEPAREMENT. `updateUser` de GoTrue ne
  /// demande pas l'ancien mot de passe : sans ce controle explicite, un
  /// poste laisse deverrouille suffirait a changer l'adresse de connexion
  /// et a prendre le compte.
  Future<void> _run(Future<void> Function() action, String done) async {
    setState(() {
      _busy = true;
      _error = null;
      _done = null;
    });

    try {
      final verified = await ref
          .read(profileRepositoryProvider)
          .verifyPassword(_current.text);

      if (!verified) {
        if (!mounted) return;
        setState(() {
          _busy = false;
          _error = 'Le mot de passe actuel ne correspond pas.';
        });
        return;
      }

      await action();
      if (!mounted) return;
      setState(() {
        _busy = false;
        _done = done;
        _current.clear();
        _password.clear();
        _confirm.clear();
        _email.clear();
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = _explain(error);
      });
    }
  }

  /// Le refus le plus frequent merite sa phrase.
  String _explain(Object error) {
    final text = '$error'.toLowerCase();
    // GoTrue repond en anglais, et la meme phrase couvre l'absence et
    // l'erreur : dans les deux cas, c'est l'ancien mot de passe qui bloque.
    if (text.contains('current password') ||
        text.contains('invalid') ||
        text.contains('credentials')) {
      return 'Le mot de passe actuel ne correspond pas.';
    }
    return describeFailure(error, action: 'L operation a echoue.').message;
  }

  @override
  Widget build(BuildContext context) {
    final repository = ref.read(profileRepositoryProvider);

    // L'identite vient du jeton courant. `pendingEmail` y apparait des que
    // le changement est demande, et disparait quand les deux confirmations
    // sont faites.
    final user = ref.watch(authUserProvider).value;
    final current = user?.email;
    final pending = user?.pendingEmail;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const PanelHeader(title: 'Securite'),

        WoussonTextField(
          controller: _current,
          label: 'Mot de passe actuel',
          obscureText: true,
          enabled: !_busy,
          onChanged: (_) => setState(() {}),
        ),

        const SizedBox(height: WoussonSpacing.xl),
        const PanelSection(label: 'Changer le mot de passe'),
        WoussonTextField(
          controller: _password,
          label: 'Nouveau mot de passe',
          helper: '$_minimumLength caracteres au minimum.',
          obscureText: true,
          enabled: !_busy,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: WoussonSpacing.md),
        WoussonTextField(
          controller: _confirm,
          label: 'Confirmer le nouveau mot de passe',
          // La confirmation existe pour attraper une faute de frappe avant
          // qu'elle ne ferme le compte, pas pour faire joli.
          helper: _confirm.text.isNotEmpty && _confirm.text != _password.text
              ? 'Les deux saisies different.'
              : null,
          obscureText: true,
          enabled: !_busy,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: WoussonSpacing.md),
        WoussonButton.primary(
          label: 'Changer le mot de passe',
          loading: _busy,
          onPressed: _canChangePassword && !_busy
              ? () => _run(
                  () async {
                    final auth = ref.read(authRepositoryProvider);

                    // LE SERVEUR REVEUT L'ANCIEN, MEME APRES [_run]. La
                    // verification faite ici ne vaut que pour nous ; GoTrue
                    // exige `current_password` dans l'appel lui-meme, et
                    // refusait l'ecriture en anglais dans le cas contraire.
                    await auth.updatePassword(
                      _password.text,
                      currentPassword: _current.text,
                    );

                    // CHANGER SON MOT DE PASSE, C'EST REPRENDRE LA MAIN.
                    // GoTrue ne ferme pas les autres sessions de lui-meme :
                    // sans cet appel, quelqu'un qui change son mot de passe
                    // parce qu'il le croit compromis laisserait l'intrus
                    // connecte. On ne le suppose pas, on le fait.
                    await auth.signOutOtherSessions();
                  },
                  'Votre mot de passe est change et les autres appareils sont '
                  'deconnectes. Vous restez connecte ici.',
                )
              : null,
        ),

        const SizedBox(height: WoussonSpacing.xl),
        const PanelSection(label: 'Changer l adresse de connexion'),

        // CE QUI MANQUAIT LE JOUR OU QUELQU'UN S'EST RETROUVE BLOQUE.
        // Un changement a moitie confirme ne se voit nulle part : l'ecran
        // affichait le meme formulaire vide qu'avant la demande, et
        // l'utilisateur cherchait la panne du cote de son mot de passe.
        if (pending != null) ...<Widget>[
          WoussonNotification(
            tone: WoussonNotificationTone.warning,
            title: 'Changement d adresse en attente',
            message:
                'Ouvrez le lien de confirmation envoye a $pending. Tant qu il '
                'n est pas ouvert, connectez-vous avec '
                '${current ?? 'votre adresse actuelle'}.',
          ),
          const SizedBox(height: WoussonSpacing.md),
        ],

        WoussonTextField(
          controller: _email,
          label: 'Nouvelle adresse',
          keyboardType: TextInputType.emailAddress,
          enabled: !_busy,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: WoussonSpacing.md),
        WoussonButton.secondary(
          label: 'Changer l adresse',
          loading: _busy,
          onPressed: _canChangeEmail && !_busy
              ? () => _run(
                  () => repository.updateEmail(_email.text.trim()),
                  'Un message de confirmation est parti vers la nouvelle '
                  'adresse. Ouvrez son lien pour terminer. Jusque-la, vous '
                  'vous connectez avec votre adresse actuelle.',
                )
              : null,
        ),

        if (_error != null) ...<Widget>[
          const SizedBox(height: WoussonSpacing.md),
          WoussonNotification.error(
            message: _error!,
            onDismiss: () => setState(() => _error = null),
          ),
        ],
        if (_done != null) ...<Widget>[
          const SizedBox(height: WoussonSpacing.md),
          WoussonNotification(
            tone: WoussonNotificationTone.success,
            message: _done!,
            onDismiss: () => setState(() => _done = null),
          ),
        ],
      ],
    );
  }
}
