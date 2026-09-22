import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/auth/auth_repository.dart';
import '../../../core/i18n/l10n.dart';
import '../../../shared/widgets/wousson_notification.dart';
import 'settings_screen.dart';

/// Changer son adresse de connexion ou son mot de passe.
///
/// LES DEUX OPERATIONS LES PLUS SENSIBLES DU PRODUIT. Qui les obtient
/// obtient le compte : l'adresse de connexion deplace le point d'entree, le
/// mot de passe en change la serrure.
///
/// RE-AUTHENTIFICATION OBLIGATOIRE. Le mot de passe actuel est demande
/// avant tout changement. Sans cela, un telephone deverrouille pose sur une
/// table pendant dix minutes suffirait a prendre le compte, et en Guinee,
/// l'appareil est souvent partage.
///
/// LE CHANGEMENT D'ADRESSE N'EST PAS IMMEDIAT, et l'ecran le dit. Un
/// message de confirmation part vers la NOUVELLE adresse ; tant qu'il n'est
/// pas ouvert, la connexion se fait toujours avec l'ancienne. Taire ce
/// delai laisserait l'utilisateur se croire enferme dehors.
///
/// PERSONNE N'OUVRE CETTE FEUILLE. `SecurityPanel` porte les deux memes
/// operations dans l'ecran Parametres, et c'est lui qui est cable. Ce
/// fichier reste au meme niveau que lui, une copie laissee en arriere
/// reviendrait un jour avec le defaut qu'on vient de corriger.
///
/// UNE OPERATION A LA FOIS. Changer l'adresse ET le mot de passe dans le
/// meme envoi rend l'echec illisible : lequel des deux a echoue, et dans
/// quel etat est le compte ?
class AccountSettingsSheet extends ConsumerStatefulWidget {
  const AccountSettingsSheet({super.key});

  @override
  ConsumerState<AccountSettingsSheet> createState() =>
      _AccountSettingsSheetState();
}

enum _Operation { email, password }

class _AccountSettingsSheetState extends ConsumerState<AccountSettingsSheet> {
  final TextEditingController _current = TextEditingController();
  final TextEditingController _email = TextEditingController();
  final TextEditingController _password = TextEditingController();

  _Operation _operation = _Operation.password;
  bool _saving = false;
  String? _error;
  String? _done;

  @override
  void initState() {
    super.initState();
    _email.text = ref.read(authUserProvider).value?.email ?? '';

    // Le bouton reflete l'etat des champs a chaque frappe. Sans cela il
    // resterait desactive jusqu'a ce qu'autre chose reconstruise la
    // feuille, et l'utilisateur croirait le formulaire casse.
    for (final controller in <TextEditingController>[
      _current,
      _email,
      _password,
    ]) {
      controller.addListener(_onFieldChanged);
    }
  }

  void _onFieldChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    for (final controller in <TextEditingController>[
      _current,
      _email,
      _password,
    ]) {
      controller
        ..removeListener(_onFieldChanged)
        ..dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    // Lus avant les appels : la feuille peut avoir change de langue ou
    // disparu quand la reponse arrive.
    final l10n = context.l10n;
    setState(() {
      _saving = true;
      _error = null;
      _done = null;
    });

    final repository = ref.read(profileRepositoryProvider);

    try {
      // RE-AUTHENTIFICATION D'ABORD. Rien n'est tente tant que le mot de
      // passe actuel n'a pas ete verifie.
      final verified = await repository.verifyPassword(_current.text);
      if (!mounted) return;
      if (!verified) {
        setState(() => _error = context.l10n.passwordCurrentWrong);
        return;
      }

      switch (_operation) {
        case _Operation.email:
          // Le mot de passe repart avec la demande : c'est le SERVEUR qui
          // le verifie, sans ouvrir de session. Voir ADR-017.
          final result = await ref
              .read(authRepositoryProvider)
              .requestEmailChange(
                email: _email.text.trim(),
                currentPassword: _current.text,
              );
          setState(() {
            switch (result) {
              case EmailChangeRequested(:final pendingEmail):
                _done = l10n.emailConfirmationSentUntilOpened(pendingEmail);
              case EmailChangePasswordRefused():
                _error = l10n.passwordCurrentWrong;
              case EmailChangeAddressRefused(:final reason):
                _error = reason;
              case EmailChangeRequestUnavailable(:final reason):
                _error = reason;
            }
          });
        case _Operation.password:
          await ref
              .read(authRepositoryProvider)
              .updatePassword(_password.text, currentPassword: _current.text);
          setState(() => _done = l10n.passwordChanged);
      }

      _current.clear();
      _password.clear();
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = l10n.commonOperationFailedCheckNetwork;
        });
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  bool get _canSubmit {
    if (_current.text.isEmpty) return false;
    return switch (_operation) {
      _Operation.email => _email.text.trim().isNotEmpty,
      // Huit caracteres : la regle de Supabase Auth par defaut. La verifier
      // ici evite un aller-retour reseau pour un refus previsible.
      _Operation.password => _password.text.length >= 8,
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: EdgeInsets.only(
        left: WoussonSpacing.lg,
        right: WoussonSpacing.lg,
        top: WoussonSpacing.lg,
        bottom: MediaQuery.of(context).viewInsets.bottom + WoussonSpacing.lg,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              context.l10n.accountSettingsTitle,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: WoussonSpacing.md),

            SegmentedButton<_Operation>(
              segments: <ButtonSegment<_Operation>>[
                ButtonSegment<_Operation>(
                  value: _Operation.password,
                  label: Text(context.l10n.accountSegmentPassword),
                ),
                ButtonSegment<_Operation>(
                  value: _Operation.email,
                  label: Text(context.l10n.accountSegmentAddress),
                ),
              ],
              selected: <_Operation>{_operation},
              showSelectedIcon: false,
              onSelectionChanged: _saving
                  ? null
                  : (choice) => setState(() {
                      _operation = choice.first;
                      _error = null;
                      _done = null;
                    }),
            ),
            const SizedBox(height: WoussonSpacing.lg),

            SettingsField(
              controller: _current,
              label: context.l10n.passwordCurrent,
              obscure: true,
              enabled: !_saving,
            ),

            if (_operation == _Operation.email)
              SettingsField(
                controller: _email,
                label: context.l10n.emailNewSignIn,
                hint: context.l10n.emailConfirmationHint,
                enabled: !_saving,
              )
            else
              SettingsField(
                controller: _password,
                label: context.l10n.passwordNew,
                hint: context.l10n.passwordMinEight,
                obscure: true,
                enabled: !_saving,
              ),

            if (_error != null) ...<Widget>[
              WoussonNotification.error(message: _error!),
              const SizedBox(height: WoussonSpacing.md),
            ],
            if (_done != null) ...<Widget>[
              WoussonNotification(
                tone: WoussonNotificationTone.success,
                message: _done!,
              ),
              const SizedBox(height: WoussonSpacing.md),
            ],

            SettingsSaveButton(
              label: _operation == _Operation.email
                  ? context.l10n.emailChange
                  : context.l10n.passwordChange,
              saving: _saving,
              onPressed: _canSubmit ? _submit : null,
            ),
          ],
        ),
      ),
    );
  }
}
