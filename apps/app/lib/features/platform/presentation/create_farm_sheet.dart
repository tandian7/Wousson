import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/wousson_theme.dart';
import '../../../core/errors/user_message.dart';
import '../../../core/i18n/l10n.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../../../shared/widgets/wousson_text_field.dart';
import 'organizations_screen.dart';

/// Ajoute une ferme a une organisation depuis la console Wousson.
///
/// Cette operation ne donne aucun acces aux donnees d'exploitation a
/// l'equipe plateforme. Le depot ecrit seulement la structure (`farms`) et
/// la policy PostgreSQL `farms_insert` exige `app.is_platform_admin()`.
class CreateFarmSheet extends ConsumerStatefulWidget {
  const CreateFarmSheet({
    required this.organizationId,
    required this.organizationName,
    super.key,
  });

  final String organizationId;
  final String organizationName;

  @override
  ConsumerState<CreateFarmSheet> createState() => _CreateFarmSheetState();
}

class _CreateFarmSheetState extends ConsumerState<CreateFarmSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      await ref
          .read(platformRepositoryProvider)
          .createFarm(
            organizationId: widget.organizationId,
            name: _nameController.text.trim(),
          );
      ref.invalidate(platformOrganizationsProvider);

      if (!mounted) return;
      Navigator.of(context).pop();
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = describeFailure(
          error,
          action: context.l10n.platFarmCreateFailedAction,
        ).message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: WoussonSpacing.lg,
        top: WoussonSpacing.lg,
        right: WoussonSpacing.lg,
        bottom: MediaQuery.viewInsetsOf(context).bottom + WoussonSpacing.lg,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                context.l10n.platNewFarm,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: WoussonSpacing.xs),
              Text(
                widget.organizationName,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: WoussonSpacing.lg),
              WoussonTextField(
                label: context.l10n.platFarmName,
                controller: _nameController,
                enabled: !_submitting,
                prefixIcon: Icons.agriculture_outlined,
                validator: (value) => (value?.trim().isEmpty ?? true)
                    ? context.l10n.platFarmNameRequired
                    : null,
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
                label: context.l10n.platCreateFarm,
                icon: Icons.add_business_outlined,
                expanded: true,
                loading: _submitting,
                onPressed: _submitting ? null : _submit,
              ),
              const SizedBox(height: WoussonSpacing.sm),
              WoussonButton.secondary(
                label: context.l10n.cancel,
                expanded: true,
                onPressed: _submitting
                    ? null
                    : () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
