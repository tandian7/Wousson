import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/errors/user_message.dart';
import '../../../core/i18n/l10n.dart';
import '../../../core/permissions/roles.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../../../shared/widgets/wousson_text_field.dart';
import '../../users/presentation/duty_picker.dart';
import 'onboarding_frame.dart';

/// Creer son organisation et sa premiere ferme (ADR-023).
///
/// L'ELEVEUR FAIT TOUT LUI-MEME JUSQU'A PREUVE DU CONTRAIRE : les quatre
/// blocs sont coches (ADR-027). Il decoche ce qu'un gestionnaire fera, et
/// l'invitera ensuite depuis Utilisateurs.
///
/// SON NOM D'ABORD, PREREMPLI. Un compte qui a servi ailleurs garde le nom
/// de son profil ; sans ce champ, chaque saisie aurait porte celui d'une
/// autre personne.
///
/// UNE CREATION, MEME APRES DEUX APPUIS. L'identifiant d'operation est tire
/// une fois par ecran : une reponse perdue suivie d'un nouvel appui rend
/// l'organisation deja creee au lieu d'en ouvrir une seconde.
class CreateOrganizationScreen extends ConsumerStatefulWidget {
  const CreateOrganizationScreen({super.key});

  @override
  ConsumerState<CreateOrganizationScreen> createState() =>
      _CreateOrganizationScreenState();
}

class _CreateOrganizationScreenState
    extends ConsumerState<CreateOrganizationScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _fullNameController = TextEditingController(
    text: ref.read(userContextProvider).value?.fullName ?? '',
  );
  final _nameController = TextEditingController();
  final _farmController = TextEditingController();
  final String _operationId = const Uuid().v4();

  Set<MemberDuty> _duties = MemberDuty.values.toSet();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _fullNameController.dispose();
    _nameController.dispose();
    _farmController.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      await ref
          .read(signupRepositoryProvider)
          .createOwnOrganization(
            fullName: _fullNameController.text,
            name: _nameController.text,
            farmName: _farmController.text,
            duties: _duties,
            operationId: _operationId,
          );
      // Le contexte porte l'appartenance : le routeur mene a l'accueil.
      ref.invalidate(userContextProvider);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = describeFailure(
          error,
          action: context.l10n.onboardingCreateFailedAction,
        ).message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    String? required(String? value) => (value?.trim().isEmpty ?? true)
        ? context.l10n.onboardingFieldRequired
        : null;

    return OnboardingFrame(
      children: <Widget>[
        Text(
          context.l10n.onboardingTitle,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: WoussonSpacing.xs),
        Text(
          context.l10n.onboardingHint,
          textAlign: TextAlign.center,
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: WoussonColors.textMuted),
        ),
        const SizedBox(height: WoussonSpacing.lg),
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              WoussonTextField(
                label: context.l10n.onboardingFullName,
                controller: _fullNameController,
                enabled: !_busy,
                textInputAction: TextInputAction.next,
                prefixIcon: Icons.person_outline,
                validator: required,
              ),
              const SizedBox(height: WoussonSpacing.md),
              WoussonTextField(
                label: context.l10n.onboardingOrganizationName,
                controller: _nameController,
                enabled: !_busy,
                textInputAction: TextInputAction.next,
                prefixIcon: Icons.apartment_outlined,
                validator: required,
              ),
              const SizedBox(height: WoussonSpacing.md),
              WoussonTextField(
                label: context.l10n.onboardingFarmName,
                controller: _farmController,
                enabled: !_busy,
                textInputAction: TextInputAction.done,
                prefixIcon: Icons.warehouse_outlined,
                validator: required,
              ),
              const SizedBox(height: WoussonSpacing.lg),
              DutyPicker(
                selected: _duties,
                onChanged: _busy
                    ? null
                    : (duties) => setState(() => _duties = duties),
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
                label: context.l10n.onboardingCreate,
                loading: _busy,
                expanded: true,
                onPressed: _busy ? null : _create,
              ),
              const SizedBox(height: WoussonSpacing.sm),
              Center(
                child: TextButton(
                  onPressed: _busy
                      ? null
                      : () => ref.read(authRepositoryProvider).signOut(),
                  child: Text(context.l10n.commonSignOut),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
