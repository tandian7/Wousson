import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/wousson_colors.dart';
import '../../../../app/theme/wousson_theme.dart';
import '../../../../core/errors/user_message.dart';
import '../../../../core/i18n/l10n.dart';
import '../../../../shared/widgets/wousson_button.dart';
import '../../../../shared/widgets/wousson_error_state.dart';
import '../../../../shared/widgets/wousson_loader.dart';
import '../../../../shared/widgets/wousson_notification.dart';
import '../../../documents/domain/legal_identity.dart';
import '../../../documents/presentation/document_providers.dart';
import '../settings_screen.dart' show SettingsField;
import 'settings_shared.dart';

/// La fiche de l'entreprise, telle qu'elle s'imprime en tete des pieces
/// (ADR-043).
///
/// LE RESPONSABLE LA TIENT. Une mention absente s'imprime « Xxxxx »
/// (ADR-029) ; chaque changement est journalise par le serveur, ce qui
/// repond a « quel NIF portait la facture de mars ».
class CompanyPanel extends ConsumerStatefulWidget {
  const CompanyPanel({super.key});

  @override
  ConsumerState<CompanyPanel> createState() => _CompanyPanelState();
}

class _CompanyPanelState extends ConsumerState<CompanyPanel> {
  final _legalName = TextEditingController();
  final _legalForm = TextEditingController();
  final _taxId = TextEditingController();
  final _tradeRegister = TextEditingController();
  final _taxRegime = TextEditingController();
  final _address = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();

  /// L'organisation deja chargee : un rechargement n'ecrase pas une
  /// saisie en cours.
  String? _loadedFor;
  bool _saving = false;
  bool _saved = false;
  String? _error;

  List<TextEditingController> get _all => <TextEditingController>[
    _legalName,
    _legalForm,
    _taxId,
    _tradeRegister,
    _taxRegime,
    _address,
    _phone,
    _email,
  ];

  @override
  void dispose() {
    for (final controller in _all) {
      controller.dispose();
    }
    super.dispose();
  }

  void _load(LegalIdentity identity) {
    if (_loadedFor == identity.organizationId) return;
    _loadedFor = identity.organizationId;
    _legalName.text = identity.legalName ?? '';
    _legalForm.text = identity.legalForm ?? '';
    _taxId.text = identity.taxId ?? '';
    _tradeRegister.text = identity.tradeRegister ?? '';
    _taxRegime.text = identity.taxRegime ?? '';
    _address.text = identity.address ?? '';
    _phone.text = identity.phone ?? '';
    _email.text = identity.contactEmail ?? '';
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _saved = false;
      _error = null;
    });
    try {
      await ref
          .read(documentsRepositoryProvider)
          .updateLegalIdentity(
            legalName: _legalName.text,
            legalForm: _legalForm.text,
            taxId: _taxId.text,
            tradeRegister: _tradeRegister.text,
            taxRegime: _taxRegime.text,
            address: _address.text,
            phone: _phone.text,
            contactEmail: _email.text,
          );
      // Les champs portent deja ce qui vient d'etre enregistre. Les
      // recharger relirait l'ancienne fiche, que le provider sert encore
      // pendant sa relecture : le formulaire se viderait.
      ref.invalidate(legalIdentityProvider);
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
    final l = context.l10n;
    final identity = ref.watch(legalIdentityProvider);

    return identity.when(
      loading: () => WoussonLoader(message: l.companyLoading),
      error: (error, _) => WoussonErrorState(
        title: l.companyUnavailable,
        description: l.companyUnavailableDescription,
        details: '$error',
        onRetry: () => ref.invalidate(legalIdentityProvider),
      ),
      data: (value) {
        if (value == null) return const SizedBox.shrink();
        _load(value);
        final missing = value.missingIn(l);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            PanelHeader(title: l.companyTitle),
            Text(
              l.companyHint,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: WoussonColors.textMuted),
            ),
            const SizedBox(height: WoussonSpacing.md),
            if (missing.isNotEmpty) ...<Widget>[
              WoussonNotification(
                tone: WoussonNotificationTone.warning,
                message: l.companyMissing(missing.join(', ')),
              ),
              const SizedBox(height: WoussonSpacing.md),
            ],
            PanelSection(label: l.companySectionIdentity),
            SettingsField(
              controller: _legalName,
              label: l.companyLegalName,
              enabled: !_saving,
            ),
            SettingsField(
              controller: _legalForm,
              label: l.companyLegalForm,
              hint: l.companyLegalFormHint,
              enabled: !_saving,
            ),
            SettingsField(
              controller: _taxId,
              label: l.companyTaxId,
              enabled: !_saving,
            ),
            SettingsField(
              controller: _tradeRegister,
              label: l.companyTradeRegister,
              enabled: !_saving,
            ),
            SettingsField(
              controller: _taxRegime,
              label: l.companyTaxRegime,
              enabled: !_saving,
            ),
            PanelSection(label: l.companySectionContact),
            SettingsField(
              controller: _address,
              label: l.companyAddress,
              enabled: !_saving,
            ),
            SettingsField(
              controller: _phone,
              label: l.companyPhone,
              enabled: !_saving,
            ),
            SettingsField(
              controller: _email,
              label: l.companyEmail,
              enabled: !_saving,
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
                message: l.companySaved,
              ),
              const SizedBox(height: WoussonSpacing.md),
            ],
            WoussonButton.primary(
              label: l.commonSaveChanges,
              loading: _saving,
              onPressed: _saving ? null : _save,
            ),
          ],
        );
      },
    );
  }
}
