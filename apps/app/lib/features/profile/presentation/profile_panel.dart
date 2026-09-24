import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/errors/user_message.dart';
import '../../../core/i18n/l10n.dart';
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
/// une invitation ou un rattachement, jamais par ce formulaire.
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
        ..invalidate(serverUserContextProvider);

      if (!mounted) return;
      setState(() {
        _saving = false;
        _saved = true;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = describeFailure(
          error,
          action: context.l10n.commonSaveFailedAction,
        ).message;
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
        PanelHeader(title: context.l10n.navMyProfile),

        const _Avatar(),
        const SizedBox(height: WoussonSpacing.lg),

        PanelSection(label: context.l10n.profileContactDetails),
        WoussonTextField(
          controller: _lastName,
          label: context.l10n.commonLastName,
          enabled: !_saving,
          onChanged: (_) => setState(() => _saved = false),
        ),
        const SizedBox(height: WoussonSpacing.md),
        WoussonTextField(
          controller: _firstName,
          label: context.l10n.commonFirstName,
          enabled: !_saving,
          onChanged: (_) => setState(() => _saved = false),
        ),
        const SizedBox(height: WoussonSpacing.md),
        WoussonTextField(
          controller: _phone,
          label: context.l10n.commonPhone,
          keyboardType: TextInputType.phone,
          enabled: !_saving,
          onChanged: (_) => setState(() => _saved = false),
        ),
        const SizedBox(height: WoussonSpacing.md),

        // L'ADRESSE DE CONNEXION N'EST PAS UNE COORDONNEE COMME LES
        // AUTRES. Elle ouvre le compte : la changer demande le mot de
        // passe, et passe donc par la rubrique Securite.
        ReadOnlyField(
          label: context.l10n.profileSignInAddress,
          value: context$?.email,
        ),

        if (_error != null) ...<Widget>[
          WoussonNotification.error(
            message: _error!,
            onDismiss: () => setState(() => _error = null),
          ),
          const SizedBox(height: WoussonSpacing.md),
        ],
        if (_saved) ...<Widget>[
          WoussonNotification(
            tone: WoussonNotificationTone.success,
            message: context.l10n.profileSaved,
          ),
          const SizedBox(height: WoussonSpacing.md),
        ],

        // RIEN APRES LE BOUTON. Ce qui suivait, role, organisation,
        // ferme rattachee, se lisait sous une action d'ecriture, ce qui
        // laissait croire que « Enregistrer » les concernait aussi. Ils
        // viennent du serveur et ne se changent pas ici.
        WoussonButton.primary(
          label: context.l10n.commonSaveChanges,
          loading: _saving,
          onPressed: _complete && !_saving ? _save : null,
        ),
      ],
    );
  }
}

/// L'URL temporaire de la photo du compte, ou `null` s'il n'y en a pas.
///
/// SEPAREE DU PROFIL parce qu'elle expire. Le profil se lit une fois et
/// reste ; une URL signee vaut une heure, et doit pouvoir etre redemandee
/// sans relire le profil entier.
final avatarUrlProvider = FutureProvider<String?>((ref) async {
  final profile = await ref.watch(userProfileProvider.future);
  return ref.watch(profileRepositoryProvider).avatarUrl(profile?.avatarPath);
});

/// La photo de profil : on la depose, on la remplace, on la retire.
///
/// L'INITIALE RESTE LE DEFAUT, et ce n'est pas un pis-aller. Elle
/// identifie deja dans une liste, elle ne coute aucun octet sur une
/// connexion guineenne, et elle ne promet rien.
///
/// LA PHOTO EST REDIMENSIONNEE AVANT L'ENVOI. Un telephone recent produit
/// des images de plusieurs megaoctets ; le bucket en refuse deux, et un
/// portrait s'affiche dans un cercle de soixante-quatre pixels. Envoyer
/// l'original ferait payer une minute de reseau pour rien.
class _Avatar extends ConsumerStatefulWidget {
  const _Avatar();

  @override
  ConsumerState<_Avatar> createState() => _AvatarState();
}

class _AvatarState extends ConsumerState<_Avatar> {
  bool _busy = false;
  String? _error;

  Future<void> _pick() async {
    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 85,
      );

      // Choix annule : ce n'est pas une erreur, et rien ne doit s'afficher.
      if (picked == null) {
        if (mounted) setState(() => _busy = false);
        return;
      }

      final bytes = await picked.readAsBytes();
      final extension = picked.name.split('.').last;

      await ref
          .read(profileRepositoryProvider)
          .uploadAvatar(bytes: bytes, extension: extension);

      ref
        ..invalidate(userProfileProvider)
        ..invalidate(avatarUrlProvider);

      if (!mounted) return;
      setState(() => _busy = false);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = _explain(error);
      });
    }
  }

  Future<void> _remove() async {
    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      await ref.read(profileRepositoryProvider).removeAvatar();
      ref
        ..invalidate(userProfileProvider)
        ..invalidate(avatarUrlProvider);

      if (!mounted) return;
      setState(() => _busy = false);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = _explain(error);
      });
    }
  }

  /// Les deux refus previsibles meritent leur phrase.
  String _explain(Object error) {
    final text = '$error'.toLowerCase();
    if (text.contains('exceeded') || text.contains('too large')) {
      return context.l10n.profilePhotoTooHeavy;
    }
    if (text.contains('mime') || text.contains('type')) {
      return context.l10n.profilePhotoFormat;
    }
    return describeFailure(
      error,
      action: context.l10n.profilePhotoFailedAction,
    ).message;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final userContext = ref.watch(userContextProvider).value;
    final url = ref.watch(avatarUrlProvider).value;

    final initial = (userContext?.fullName ?? userContext?.email ?? '?')
        .characters
        .first
        .toUpperCase();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            CircleAvatar(
              radius: 32,
              backgroundColor: WoussonColors.blueLightest,
              foregroundImage: url == null ? null : NetworkImage(url),
              // L'initiale reste dessous : elle s'affiche pendant le
              // chargement de l'image, et si celui-ci echoue.
              child: Text(
                initial,
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: WoussonColors.bluePrimary,
                ),
              ),
            ),
            const SizedBox(width: WoussonSpacing.md),
            WoussonButton.secondary(
              label: url == null
                  ? context.l10n.profilePhotoAdd
                  : context.l10n.profilePhotoChange,
              icon: Icons.photo_camera_outlined,
              loading: _busy,
              onPressed: _busy ? null : _pick,
            ),
            if (url != null) ...<Widget>[
              const SizedBox(width: WoussonSpacing.sm),
              IconButton(
                tooltip: context.l10n.profilePhotoRemove,
                onPressed: _busy ? null : _remove,
                icon: const Icon(
                  Icons.delete_outline,
                  color: WoussonColors.blueLight,
                ),
              ),
            ],
          ],
        ),
        if (_error != null) ...<Widget>[
          const SizedBox(height: WoussonSpacing.md),
          WoussonNotification.error(
            message: _error!,
            onDismiss: () => setState(() => _error = null),
          ),
        ],
      ],
    );
  }
}
