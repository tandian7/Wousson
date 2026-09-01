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
/// L'ADRESSE NE CHANGE PAS TOUT DE SUITE. Un message de confirmation part
/// vers la NOUVELLE adresse ; tant qu'il n'est pas ouvert, la connexion se
/// fait avec l'ancienne. C'est GoTrue qui l'impose, et c'est ce qui empeche
/// de se verrouiller dehors avec une faute de frappe.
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
    if (text.contains('invalid') || text.contains('credentials')) {
      return 'Le mot de passe actuel ne correspond pas.';
    }
    return describeFailure(error, action: 'L operation a echoue.').message;
  }

  @override
  Widget build(BuildContext context) {
    final repository = ref.read(profileRepositoryProvider);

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
                    await auth.updatePassword(_password.text);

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
        const PanelSection(label: 'Appareils connectes'),

        // POUR CELUI QUI DOUTE SANS VOULOIR TOUT CHANGER. Un telephone
        // oublie chez un client, une session laissee ouverte sur un poste
        // partage : il n'y a pas toujours de mot de passe a changer, mais
        // il y a toujours une session a fermer.
        //
        // Le mot de passe actuel reste exige -- c'est `_run` qui le
        // verifie -- sans quoi un poste laisse deverrouille cinq minutes
        // suffirait a deconnecter quelqu'un de partout.
        WoussonButton.secondary(
          label: 'Deconnecter les autres appareils',
          // NI ICONE, NI LARGEUR IMPOSEE. Le contenu d'un bouton Wousson
          // est une Row a taille minimale : une icone plus ce libelle
          // deborde de quarante pixels sur un ecran de 390. Le libelle
          // complet dit mieux ce qui va se passer qu'une icone plus une
          // abreviation.
          expanded: true,
          loading: _busy,
          onPressed: _current.text.isNotEmpty && !_busy
              ? () => _run(
                  () => ref.read(authRepositoryProvider).signOutOtherSessions(),
                  'Les autres appareils sont deconnectes. Vous restez '
                  'connecte ici.',
                )
              : null,
        ),

        const SizedBox(height: WoussonSpacing.xl),
        const PanelSection(label: 'Changer l adresse de connexion'),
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
                  'adresse.',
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
