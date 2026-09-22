import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/i18n/l10n.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../domain/user_profile.dart';
import 'settings_screen.dart';

/// Modifier son profil.
///
/// ECRIT DANS `profiles`, donc sous RLS : `profiles_update` borne
/// l'ecriture a `id = auth.uid()`. Personne ne renomme personne.
///
/// Prenom et nom sont saisis separement puis joints : `profiles` ne porte
/// qu'une colonne de nom.
///
/// EXIGE LE RESEAU (ADR-008). Le bouton attend la reponse de PostgreSQL, et
/// ce qu'il confirme est acquis. Sans reseau, l'echec est dit, jamais
/// masque en « enregistre ».
class ProfileIdentitySheet extends ConsumerStatefulWidget {
  const ProfileIdentitySheet({super.key});

  @override
  ConsumerState<ProfileIdentitySheet> createState() =>
      _ProfileIdentitySheetState();
}

class _ProfileIdentitySheetState extends ConsumerState<ProfileIdentitySheet> {
  late final TextEditingController _firstName;
  late final TextEditingController _lastName;
  late final TextEditingController _phone;

  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final profile = ref.read(userProfileProvider).value;
    _firstName = TextEditingController(text: profile?.firstName ?? '');
    _lastName = TextEditingController(text: profile?.lastName ?? '');
    _phone = TextEditingController(text: profile?.phone ?? '');
  }

  @override
  void dispose() {
    _firstName.dispose();
    _lastName.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      await ref
          .read(profileRepositoryProvider)
          .updateIdentity(
            fullName: UserProfile.joinName(_firstName.text, _lastName.text),
            phone: _phone.text,
          );

      // Le profil est relu : l'ecran d'ou vient cette feuille affiche la
      // valeur ecrite, pas celle qu'on croit avoir ecrite.
      ref.invalidate(userProfileProvider);
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = context.l10n.commonSaveFailedCheckNetwork;
        });
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: EdgeInsets.only(
        left: WoussonSpacing.lg,
        right: WoussonSpacing.lg,
        top: WoussonSpacing.lg,
        // Le clavier ne doit pas recouvrir le bouton d'enregistrement.
        bottom: MediaQuery.of(context).viewInsets.bottom + WoussonSpacing.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(context.l10n.profileTitle, style: theme.textTheme.titleMedium),
          const SizedBox(height: WoussonSpacing.lg),

          SettingsField(
            controller: _lastName,
            label: context.l10n.commonLastName,
            enabled: !_saving,
          ),
          SettingsField(
            controller: _firstName,
            label: context.l10n.commonFirstName,
            enabled: !_saving,
          ),
          SettingsField(
            controller: _phone,
            label: context.l10n.commonPhone,
            enabled: !_saving,
          ),

          if (_error != null) ...<Widget>[
            WoussonNotification.error(message: _error!),
            const SizedBox(height: WoussonSpacing.md),
          ],

          SettingsSaveButton(
            label: context.l10n.commonSave,
            saving: _saving,
            onPressed: _save,
          ),
        ],
      ),
    );
  }
}
