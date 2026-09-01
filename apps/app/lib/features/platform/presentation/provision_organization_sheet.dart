import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/errors/user_message.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../../../shared/widgets/wousson_text_field.dart';
import '../../users/presentation/invite_member_sheet.dart';
import '../domain/platform_organization.dart';
import 'organizations_screen.dart';

/// Ouverture d'un client.
///
/// Trois choses en une : l'organisation, sa premiere ferme, et
/// l'invitation de son responsable. Le serveur les cree dans une seule
/// transaction. Une organisation sans responsable serait un cul-de-sac :
/// seul un responsable peut inviter, il n'y en aurait donc jamais.
class ProvisionOrganizationSheet extends ConsumerStatefulWidget {
  const ProvisionOrganizationSheet({super.key});

  @override
  ConsumerState<ProvisionOrganizationSheet> createState() =>
      _ProvisionOrganizationSheetState();
}

class _ProvisionOrganizationSheetState
    extends ConsumerState<ProvisionOrganizationSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _farmController = TextEditingController();
  final _managerController = TextEditingController();

  bool _submitting = false;
  String? _error;
  ProvisionedOrganization? _created;

  @override
  void dispose() {
    _nameController.dispose();
    _farmController.dispose();
    _managerController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final created = await ref
          .read(platformRepositoryProvider)
          .provisionOrganization(
            name: _nameController.text.trim(),
            managerEmail: _managerController.text.trim(),
            farmName: _farmController.text.trim().isEmpty
                ? null
                : _farmController.text.trim(),
          );

      if (!mounted) return;
      setState(() {
        _submitting = false;
        _created = created;
      });
      ref.invalidate(platformOrganizationsProvider);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = describeFailure(
          error,
          action: 'L organisation n a pas pu etre creee.',
        ).message;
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
        child: _created == null ? _buildForm(context) : _buildResult(context),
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
            'Ouvrir un client',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: WoussonSpacing.xs),
          Text(
            'L organisation, sa premiere ferme et l invitation de son '
            'responsable sont creees ensemble.',
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: WoussonColors.blueLight),
          ),
          const SizedBox(height: WoussonSpacing.lg),
          WoussonTextField(
            label: 'Nom de l organisation',
            controller: _nameController,
            enabled: !_submitting,
            prefixIcon: Icons.apartment_outlined,
            hint: 'Ferme avicole de Coyah',
            validator: (value) => (value?.trim().isEmpty ?? true)
                ? 'Le nom est obligatoire.'
                : null,
          ),
          const SizedBox(height: WoussonSpacing.md),
          WoussonTextField(
            label: 'Premiere ferme',
            controller: _farmController,
            enabled: !_submitting,
            prefixIcon: Icons.warehouse_outlined,
            helper: 'Facultatif. Le responsable pourra en creer d autres.',
          ),
          const SizedBox(height: WoussonSpacing.md),
          WoussonTextField(
            label: 'Adresse du responsable',
            controller: _managerController,
            enabled: !_submitting,
            keyboardType: TextInputType.emailAddress,
            prefixIcon: Icons.person_outline,
            helper: 'Il recevra une invitation et gerera son equipe.',
            validator: (value) {
              final text = value?.trim() ?? '';
              if (text.isEmpty) return 'Saisissez une adresse.';
              if (!text.contains('@') || text.length < 5) {
                return 'Cette adresse ne semble pas valide.';
              }
              return null;
            },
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
            label: 'Ouvrir le client',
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
    final created = _created!;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          '${created.organizationName} est ouverte',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: WoussonSpacing.md),
        WoussonNotification(
          tone: created.deliveredByEmail
              ? WoussonNotificationTone.success
              : WoussonNotificationTone.warning,
          message: created.deliveredByEmail
              ? 'Un courriel a ete envoye a ${created.managerEmail}. Il '
                    'contient le lien pour rejoindre son organisation comme '
                    'responsable.'
              : deliveryFailureMessage(
                  created.deliveryProblem,
                  created.managerEmail,
                ),
        ),
        // LE LIEN N'APPARAIT QU'EN CAS D'ECHEC : voir invite_member_sheet.
        if (!created.deliveredByEmail) ...<Widget>[
          DeliveryNote(note: created.deliveryNote),
          const SizedBox(height: WoussonSpacing.md),
          Text(
            'Ce lien ne sera plus affiche.',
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
              created.acceptUrl ?? created.invitationToken,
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
              await Clipboard.setData(
                ClipboardData(
                  text: created.acceptUrl ?? created.invitationToken,
                ),
              );
              if (!context.mounted) return;
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(const SnackBar(content: Text('Lien copie')));
            },
          ),
        ],
        const SizedBox(height: WoussonSpacing.md),
        WoussonButton.secondary(
          label: 'Terminer',
          expanded: true,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}
