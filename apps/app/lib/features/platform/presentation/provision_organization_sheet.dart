import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/errors/user_message.dart';
import '../../../core/i18n/l10n.dart';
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
          action: context.l10n.platProvisionFailedAction,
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
            context.l10n.platOpenClient,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: WoussonSpacing.xs),
          Text(
            context.l10n.platProvisionIntro,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: WoussonColors.blueLight),
          ),
          const SizedBox(height: WoussonSpacing.lg),
          WoussonTextField(
            label: context.l10n.platOrganisationName,
            controller: _nameController,
            enabled: !_submitting,
            prefixIcon: Icons.apartment_outlined,
            hint: context.l10n.platOrgNameHint,
            validator: (value) => (value?.trim().isEmpty ?? true)
                ? context.l10n.platNameRequired
                : null,
          ),
          const SizedBox(height: WoussonSpacing.md),
          WoussonTextField(
            label: context.l10n.platFirstFarm,
            controller: _farmController,
            enabled: !_submitting,
            prefixIcon: Icons.warehouse_outlined,
            helper: context.l10n.platFirstFarmHelper,
          ),
          const SizedBox(height: WoussonSpacing.md),
          WoussonTextField(
            label: context.l10n.platSupervisorAddress,
            controller: _managerController,
            enabled: !_submitting,
            keyboardType: TextInputType.emailAddress,
            prefixIcon: Icons.person_outline,
            helper: context.l10n.platSupervisorAddressHelper,
            validator: (value) {
              final text = value?.trim() ?? '';
              if (text.isEmpty) return context.l10n.invEnterAddress;
              if (!text.contains('@') || text.length < 5) {
                return context.l10n.emailInvalid;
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
            label: context.l10n.platOpenTheClient,
            onPressed: _submit,
            loading: _submitting,
            expanded: true,
          ),
          const SizedBox(height: WoussonSpacing.sm),
          WoussonButton.secondary(
            label: context.l10n.cancel,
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
          context.l10n.platOrgOpened(created.organizationName),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: WoussonSpacing.md),
        WoussonNotification(
          tone: created.deliveredByEmail
              ? WoussonNotificationTone.success
              : WoussonNotificationTone.warning,
          message: created.deliveredByEmail
              ? context.l10n.platProvisionEmailSent(created.managerEmail)
              : deliveryFailureMessage(
                  created.deliveryProblem,
                  created.managerEmail,
                  context.l10n,
                ),
        ),
        // LE LIEN N'APPARAIT QU'EN CAS D'ECHEC : voir invite_member_sheet.
        if (!created.deliveredByEmail && created.acceptUrl != null) ...<Widget>[
          DeliveryNote(note: created.deliveryNote),
          const SizedBox(height: WoussonSpacing.md),
          Text(
            context.l10n.platLinkShownOnce,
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
              created.acceptUrl!,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontFamily: 'monospace',
                color: WoussonColors.bluePrimary,
              ),
            ),
          ),
          const SizedBox(height: WoussonSpacing.md),
          WoussonButton.primary(
            label: context.l10n.invCopyLink,
            icon: Icons.copy_outlined,
            expanded: true,
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: created.acceptUrl!));
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(context.l10n.invLinkCopied)),
              );
            },
          ),
        ],
        const SizedBox(height: WoussonSpacing.md),
        WoussonButton.secondary(
          label: context.l10n.invDone,
          expanded: true,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}
