import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../../../shared/widgets/wousson_text_field.dart';
import '../domain/user_profile.dart';
import 'settings/settings_shared.dart';

/// Mon profil : ce qui n'est qu'a soi, et ce qui vient du serveur.
///
/// DEUX MOITIES QUI NE SE MELANGENT PAS. Le nom et le telephone
/// s'ecrivent : `profiles_update` borne l'ecriture a `id = auth.uid()`.
/// Le role et la ferme se lisent : ils viennent de
/// `current_user_context()`, resolus par le serveur, et se changent par
/// une invitation ou un rattachement -- jamais par ce formulaire.
class ProfilePanel extends ConsumerStatefulWidget {
  const ProfilePanel({super.key});

  @override
  ConsumerState<ProfilePanel> createState() => _ProfilePanelState();
}

class _ProfilePanelState extends ConsumerState<ProfilePanel> {
  final _lastName = TextEditingController();
  final _firstName = TextEditingController();
  final _phone = TextEditingController();

  /// Le profil deja charge dans les champs. Sert a ne pas ecraser une
  /// saisie en cours quand le provider se recalcule.
  String? _loadedFor;

  bool _saving = false;
  String? _error;
  bool _saved = false;

  @override
  void dispose() {
    _lastName.dispose();
    _firstName.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _fill(UserProfile profile) {
    if (_loadedFor == profile.id) return;
    _loadedFor = profile.id;
    _lastName.text = profile.lastName ?? '';
    _firstName.text = profile.firstName ?? '';
    _phone.text = profile.phone ?? '';
  }

  bool get _complete =>
      _lastName.text.trim().isNotEmpty && _firstName.text.trim().isNotEmpty;

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
      _saved = false;
    });

    try {
      await ref
          .read(profileRepositoryProvider)
          .updateIdentity(
            fullName: UserProfile.joinName(_firstName.text, _lastName.text),
            phone: _phone.text,
          );
      ref
        ..invalidate(userProfileProvider)
        ..invalidate(userContextProvider);

      if (!mounted) return;
      setState(() {
        _saving = false;
        _saved = true;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'L enregistrement a echoue. $error';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(userProfileProvider).value;
    final context$ = ref.watch(userContextProvider).value;

    if (profile != null) _fill(profile);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const PanelHeader(title: 'Mon profil'),

        const _Avatar(),
        const SizedBox(height: WoussonSpacing.lg),

        const PanelSection(label: 'Coordonnees'),
        WoussonTextField(
          controller: _lastName,
          label: 'Nom',
          enabled: !_saving,
          onChanged: (_) => setState(() => _saved = false),
        ),
        const SizedBox(height: WoussonSpacing.md),
        WoussonTextField(
          controller: _firstName,
          label: 'Prenom',
          enabled: !_saving,
          onChanged: (_) => setState(() => _saved = false),
        ),
        const SizedBox(height: WoussonSpacing.md),
        WoussonTextField(
          controller: _phone,
          label: 'Telephone',
          keyboardType: TextInputType.phone,
          enabled: !_saving,
          onChanged: (_) => setState(() => _saved = false),
        ),
        const SizedBox(height: WoussonSpacing.md),

        // L'ADRESSE DE CONNEXION N'EST PAS UNE COORDONNEE COMME LES
        // AUTRES. Elle ouvre le compte : la changer demande le mot de
        // passe, et passe donc par la rubrique Securite.
        ReadOnlyField(label: 'Adresse de connexion', value: context$?.email),

        if (_error != null) ...<Widget>[
          WoussonNotification.error(
            message: _error!,
            onDismiss: () => setState(() => _error = null),
          ),
          const SizedBox(height: WoussonSpacing.md),
        ],
        if (_saved) ...<Widget>[
          const WoussonNotification(
            tone: WoussonNotificationTone.success,
            message: 'Vos informations sont enregistrees.',
          ),
          const SizedBox(height: WoussonSpacing.md),
        ],

        // RIEN APRES LE BOUTON. Ce qui suivait -- role, organisation,
        // ferme rattachee -- se lisait sous une action d'ecriture, ce qui
        // laissait croire que « Enregistrer » les concernait aussi. Ils
        // viennent du serveur et ne se changent pas ici.
        WoussonButton.primary(
          label: 'Enregistrer les modifications',
          loading: _saving,
          onPressed: _complete && !_saving ? _save : null,
        ),
      ],
    );
  }
}

/// La photo de profil.
///
/// TODO(PRODUCTION): le depot d'une photo demande deux choses qui
/// n'existent pas. Un bucket `avatars` PRIVE avec ses policies -- le
/// bucket `justificatifs` est cloisonne par organisation, ce qui ne
/// convient pas a une donnee personnelle qu'un membre emporte s'il change
/// d'organisation. Et une dependance de selection d'image, a demander
/// avant de l'ajouter.
///
/// En attendant, l'initiale. Elle identifie deja dans une liste, et ne
/// promet rien.
class _Avatar extends ConsumerWidget {
  const _Avatar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final userContext = ref.watch(userContextProvider).value;
    final initial = (userContext?.fullName ?? userContext?.email ?? '?')
        .characters
        .first
        .toUpperCase();

    return CircleAvatar(
      radius: 32,
      backgroundColor: WoussonColors.blueLightest,
      child: Text(
        initial,
        style: theme.textTheme.headlineSmall?.copyWith(
          color: WoussonColors.bluePrimary,
        ),
      ),
    );
  }
}
