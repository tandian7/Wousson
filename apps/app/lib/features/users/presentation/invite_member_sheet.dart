import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/permissions/roles.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../../../shared/widgets/wousson_text_field.dart';
import '../data/users_repository.dart';
import '../domain/invitation.dart';
import 'member_labels.dart';
import 'users_providers.dart';

/// Formulaire d'invitation.
///
/// Deux temps : la saisie, puis le lien. Le lien est TOUJOURS affiche, meme
/// quand le courriel est parti : le SMTP par defaut de Supabase plafonne a
/// quelques envois par heure, et un responsable qui ne peut pas transmettre
/// l'invitation autrement serait bloque sans comprendre pourquoi.
class InviteMemberSheet extends ConsumerStatefulWidget {
  const InviteMemberSheet({super.key});

  @override
  ConsumerState<InviteMemberSheet> createState() => _InviteMemberSheetState();
}

class _InviteMemberSheetState extends ConsumerState<InviteMemberSheet> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();

  OrgRole _role = OrgRole.fieldAgent;
  bool _submitting = false;
  String? _error;
  IssuedInvitation? _issued;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final issued = await ref
          .read(usersRepositoryProvider)
          .invite(email: _emailController.text.trim(), role: _role);

      if (!mounted) return;
      setState(() {
        _submitting = false;
        _issued = issued;
      });
      ref.invalidate(organizationInvitationsProvider);
    } on InvitationFailure catch (failure) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = failure.message;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = 'L invitation n a pas pu etre creee. $error';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: WoussonSpacing.lg,
        right: WoussonSpacing.lg,
        top: WoussonSpacing.lg,
        bottom: MediaQuery.viewInsetsOf(context).bottom + WoussonSpacing.lg,
      ),
      child: SingleChildScrollView(
        child: _issued == null ? _buildForm(context) : _buildResult(context),
      ),
    );
  }

  Widget _buildForm(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            'Inviter un membre',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: WoussonSpacing.lg),
          WoussonTextField(
            label: 'Adresse e-mail',
            controller: _emailController,
            enabled: !_submitting,
            keyboardType: TextInputType.emailAddress,
            prefixIcon: Icons.mail_outline,
            validator: (value) {
              final text = value?.trim() ?? '';
              if (text.isEmpty) return 'Saisissez une adresse.';
              if (!text.contains('@') || text.length < 5) {
                return 'Cette adresse ne semble pas valide.';
              }
              return null;
            },
          ),
          const SizedBox(height: WoussonSpacing.md),
          Text('Role', style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: WoussonSpacing.xs),
          SegmentedButton<OrgRole>(
            segments: <ButtonSegment<OrgRole>>[
              for (final role in OrgRole.values)
                ButtonSegment<OrgRole>(
                  value: role,
                  label: Text(roleLabel(role)),
                ),
            ],
            selected: <OrgRole>{_role},
            showSelectedIcon: false,
            onSelectionChanged: _submitting
                ? null
                : (selection) => setState(() => _role = selection.first),
          ),
          if (_error != null) ...<Widget>[
            const SizedBox(height: WoussonSpacing.md),
            WoussonNotification.error(
              message: _error!,
              onDismiss: () => setState(() => _error = null),
            ),
          ],
          const SizedBox(height: WoussonSpacing.lg),
          WoussonButton.primary(
            label: 'Envoyer l invitation',
            onPressed: _submit,
            loading: _submitting,
            expanded: true,
          ),
          const SizedBox(height: WoussonSpacing.sm),
          WoussonButton.secondary(
            label: 'Annuler',
            onPressed: _submitting ? null : () => Navigator.of(context).pop(),
            expanded: true,
          ),
        ],
      ),
    );
  }

  Widget _buildResult(BuildContext context) {
    final issued = _issued!;
    final link = issued.acceptUrl ?? issued.token;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          'Invitation creee',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: WoussonSpacing.md),
        WoussonNotification(
          tone: issued.deliveredByEmail
              ? WoussonNotificationTone.success
              : WoussonNotificationTone.warning,
          message: issued.deliveredByEmail
              ? 'Un courriel a ete envoye a ${issued.email}.'
              : 'Le courriel n a pas pu partir. Transmettez le lien '
                    'ci-dessous a ${issued.email}.',
        ),
        const SizedBox(height: WoussonSpacing.md),
        Text(
          'Ce lien ne sera plus affiche. Il expire le '
          '${issued.expiresAt.toLocal().toString().split(' ').first} et ne '
          'fonctionne que pour ${issued.email}.',
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: WoussonColors.blueLight),
        ),
        const SizedBox(height: WoussonSpacing.sm),
        Container(
          padding: const EdgeInsets.all(WoussonSpacing.sm),
          decoration: BoxDecoration(
            color: WoussonColors.blueLightest,
            borderRadius: WoussonRadius.controlBorder,
            border: Border.all(color: WoussonColors.blueLight2),
          ),
          child: SelectableText(
            link,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              fontFamily: 'monospace',
              color: WoussonColors.bluePrimary,
            ),
          ),
        ),
        const SizedBox(height: WoussonSpacing.md),
        WoussonButton.primary(
          label: 'Copier le lien',
          icon: Icons.copy_outlined,
          expanded: true,
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: link));
            if (!context.mounted) return;
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(const SnackBar(content: Text('Lien copie')));
          },
        ),
        const SizedBox(height: WoussonSpacing.sm),
        WoussonButton.secondary(
          label: 'Terminer',
          expanded: true,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}
