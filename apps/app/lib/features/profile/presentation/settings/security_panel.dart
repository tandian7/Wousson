import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/providers.dart';
import '../../../../app/theme/wousson_theme.dart';
import '../../../../core/auth/auth_repository.dart';
import '../../../../core/errors/user_message.dart';
import '../../../../core/i18n/l10n.dart';
import '../../../../shared/widgets/wousson_button.dart';
import '../../../../shared/widgets/wousson_notification.dart';
import '../../../../shared/widgets/wousson_text_field.dart';
import '../../../whatsapp/presentation/whatsapp_section.dart';
import 'account_deletion_section.dart';
import 'settings_shared.dart';

/// Ce qui ouvre le compte.
///
/// LE MOT DE PASSE ACTUEL EST EXIGE. Sans lui, un poste laisse deverrouille
/// dix minutes suffirait a prendre le compte, et en Guinee, un telephone
/// se prete.
///
/// L'ADRESSE NE CHANGE PAS TOUT DE SUITE. Un message part vers la NOUVELLE
/// adresse ; tant que son lien n'est pas ouvert, la connexion se fait avec
/// l'ancienne. C'est ce qui empeche de se verrouiller dehors avec une
/// faute de frappe.
///
/// DEUX PREUVES, DANS CET ORDRE : le mot de passe d'abord, puis l'acces a
/// la nouvelle boite. Pour l'adresse, c'est le SERVEUR qui verifie le mot
/// de passe, `request-email-change` le fait sans ouvrir de session, la ou
/// [_run] en ouvrait une a chaque tentative. Voir ADR-017.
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
  /// UN SEUL APPELANT DESORMAIS : le changement de mot de passe. Le
  /// changement d'adresse passe par [_changeEmail], ou c'est le serveur qui
  /// verifie, cette methode-ci OUVRE une session pour verifier, et
  /// remplacait donc les jetons de l'appareil a chaque tentative.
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
          _error = context.l10n.passwordCurrentMismatch;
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

  /// Demande le changement d'adresse.
  ///
  /// NE PASSE PAS PAR [_run], et c'est deliberé : la re-authentification y
  /// est faite par le serveur, dans le meme appel. Verifier ici en plus
  /// ouvrirait une session pour rien.
  Future<void> _changeEmail() async {
    setState(() {
      _busy = true;
      _error = null;
      _done = null;
    });

    final result = await ref
        .read(authRepositoryProvider)
        .requestEmailChange(
          email: _email.text.trim(),
          currentPassword: _current.text,
        );

    if (!mounted) return;

    setState(() {
      _busy = false;
      switch (result) {
        case EmailChangeRequested(:final pendingEmail):
          _done = context.l10n.emailConfirmationSentOpenLink(pendingEmail);
          _current.clear();
          _email.clear();
        case EmailChangePasswordRefused():
          _error = context.l10n.passwordCurrentMismatch;
        case EmailChangeAddressRefused(:final reason):
          _error = reason;
        case EmailChangeRequestUnavailable(:final reason):
          _error = reason;
      }
    });
  }

  /// Le refus le plus frequent merite sa phrase.
  String _explain(Object error) {
    final text = '$error'.toLowerCase();
    // GoTrue repond en anglais, et la meme phrase couvre l'absence et
    // l'erreur : dans les deux cas, c'est l'ancien mot de passe qui bloque.
    if (text.contains('current password') ||
        text.contains('invalid') ||
        text.contains('credentials')) {
      return context.l10n.passwordCurrentMismatch;
    }
    return describeFailure(
      error,
      action: context.l10n.commonOperationFailedAction,
    ).message;
  }

  @override
  Widget build(BuildContext context) {
    // L'identite vient du jeton courant. `pendingEmail` y apparait des que
    // le changement est demande, et disparait quand la bascule a eu lieu.
    final user = ref.watch(authUserProvider).value;
    final current = user?.email;
    final pending = user?.pendingEmail;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        PanelHeader(title: context.l10n.securityTitle),

        WoussonTextField(
          controller: _current,
          label: context.l10n.passwordCurrent,
          obscureText: true,
          enabled: !_busy,
          onChanged: (_) => setState(() {}),
        ),

        const SizedBox(height: WoussonSpacing.xl),
        PanelSection(label: context.l10n.passwordChange),
        WoussonTextField(
          controller: _password,
          label: context.l10n.passwordNew,
          helper: context.l10n.newPasswordTooShort(_minimumLength),
          obscureText: true,
          enabled: !_busy,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: WoussonSpacing.md),
        WoussonTextField(
          controller: _confirm,
          label: context.l10n.passwordConfirmNew,
          // La confirmation existe pour attraper une faute de frappe avant
          // qu'elle ne ferme le compte, pas pour faire joli.
          helper: _confirm.text.isNotEmpty && _confirm.text != _password.text
              ? context.l10n.passwordEntriesDiffer
              : null,
          obscureText: true,
          enabled: !_busy,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: WoussonSpacing.md),
        WoussonButton.primary(
          label: context.l10n.passwordChange,
          loading: _busy,
          onPressed: _canChangePassword && !_busy
              ? () => _run(() async {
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
                }, context.l10n.passwordChangedOthersSignedOut)
              : null,
        ),

        const SizedBox(height: WoussonSpacing.xl),
        PanelSection(label: context.l10n.emailChangeSection),

        // CE QUI MANQUAIT LE JOUR OU QUELQU'UN S'EST RETROUVE BLOQUE.
        // Un changement a moitie confirme ne se voit nulle part : l'ecran
        // affichait le meme formulaire vide qu'avant la demande, et
        // l'utilisateur cherchait la panne du cote de son mot de passe.
        if (pending != null) ...<Widget>[
          WoussonNotification(
            tone: WoussonNotificationTone.warning,
            title: context.l10n.emailPendingTitle,
            message: context.l10n.emailPendingMessage(
              pending,
              current ?? context.l10n.emailYourCurrentAddress,
            ),
          ),
          const SizedBox(height: WoussonSpacing.md),
        ],

        WoussonTextField(
          controller: _email,
          label: context.l10n.emailNew,
          keyboardType: TextInputType.emailAddress,
          enabled: !_busy,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: WoussonSpacing.md),
        WoussonButton.secondary(
          label: context.l10n.emailChange,
          loading: _busy,
          onPressed: _canChangeEmail && !_busy ? _changeEmail : null,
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

        const WhatsappSection(),
        const AccountDeletionSection(),
      ],
    );
  }
}
