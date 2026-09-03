import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/errors/user_message.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../../../shared/widgets/wousson_text_field.dart';
import '../domain/platform_organization.dart';
import 'organizations_screen.dart';

/// Identite legale d'un client, saisie par l'equipe Wousson.
///
/// POURQUOI PAS LE RESPONSABLE. Ces huit champs s'impriment sur chaque
/// facture, chaque recu et chaque bon. Un NIF change apres coup ne corrige
/// pas les pieces deja remises au client ni deposees a la banque : il les
/// contredit. L'ouverture du compte est le bon moment, et c'est Wousson qui
/// l'ouvre (`organizations_update` n'est pas ouverte au client).
///
/// AUCUN CHAMP N'EST OBLIGATOIRE ICI. Un client peut etre ouvert avant
/// d'avoir son RCCM. C'est l'emission d'une piece qui exige les quatre
/// mentions, et l'application le dit alors clairement au responsable.
class LegalIdentitySheet extends ConsumerStatefulWidget {
  const LegalIdentitySheet({required this.organization, super.key});

  final PlatformOrganization organization;

  @override
  ConsumerState<LegalIdentitySheet> createState() => _LegalIdentitySheetState();
}

class _LegalIdentitySheetState extends ConsumerState<LegalIdentitySheet> {
  late final Map<String, TextEditingController> _controllers = {
    'legal_name': TextEditingController(text: widget.organization.legalName),
    'legal_form': TextEditingController(text: widget.organization.legalForm),
    'tax_id': TextEditingController(text: widget.organization.taxId),
    'trade_register': TextEditingController(
      text: widget.organization.tradeRegister,
    ),
    'tax_regime': TextEditingController(text: widget.organization.taxRegime),
    'address': TextEditingController(text: widget.organization.address),
    'phone': TextEditingController(text: widget.organization.phone),
    'contact_email': TextEditingController(
      text: widget.organization.contactEmail,
    ),
  };

  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      await ref
          .read(platformRepositoryProvider)
          .updateLegalIdentity(
            organizationId: widget.organization.id,
            changes: <String, String?>{
              for (final entry in _controllers.entries)
                entry.key: entry.value.text,
            },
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
          action: 'L identite legale n a pas pu etre enregistree.',
        ).message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: EdgeInsets.only(
        left: WoussonSpacing.lg,
        top: WoussonSpacing.lg,
        right: WoussonSpacing.lg,
        bottom: MediaQuery.viewInsetsOf(context).bottom + WoussonSpacing.lg,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text('Identite legale', style: theme.textTheme.titleMedium),
            const SizedBox(height: WoussonSpacing.xs),
            Text(
              'Ces mentions s impriment en tete des factures, des recus et '
              'des bons de ${widget.organization.name}. Tant que la raison '
              'sociale, le NIF, le RCCM et l adresse manquent, le client ne '
              'peut emettre aucune piece.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: WoussonColors.blueLight,
              ),
            ),
            const SizedBox(height: WoussonSpacing.lg),

            WoussonTextField(
              label: 'Raison sociale',
              helper: 'Telle qu elle figure au RCCM.',
              controller: _controllers['legal_name']!,
              enabled: !_submitting,
            ),
            const SizedBox(height: WoussonSpacing.md),

            WoussonTextField(
              label: 'Forme juridique',
              helper: 'Entreprise individuelle, SARLU, SARL, GIE.',
              controller: _controllers['legal_form']!,
              enabled: !_submitting,
            ),
            const SizedBox(height: WoussonSpacing.md),

            WoussonTextField(
              label: 'NIF',
              helper: 'Numero d identification fiscale.',
              controller: _controllers['tax_id']!,
              enabled: !_submitting,
            ),
            const SizedBox(height: WoussonSpacing.md),

            WoussonTextField(
              label: 'RCCM',
              controller: _controllers['trade_register']!,
              enabled: !_submitting,
            ),
            const SizedBox(height: WoussonSpacing.md),

            WoussonTextField(
              label: 'Regime fiscal',
              helper: 'Tel que le centre des impots l a notifie.',
              controller: _controllers['tax_regime']!,
              enabled: !_submitting,
            ),
            const SizedBox(height: WoussonSpacing.md),

            WoussonTextField(
              label: 'Adresse',
              controller: _controllers['address']!,
              enabled: !_submitting,
            ),
            const SizedBox(height: WoussonSpacing.md),

            WoussonTextField(
              label: 'Telephone',
              controller: _controllers['phone']!,
              enabled: !_submitting,
            ),
            const SizedBox(height: WoussonSpacing.md),

            WoussonTextField(
              label: 'Courriel',
              controller: _controllers['contact_email']!,
              enabled: !_submitting,
            ),

            if (_error != null) ...<Widget>[
              const SizedBox(height: WoussonSpacing.md),
              WoussonNotification.error(
                message: _error!,
                onDismiss: () => setState(() => _error = null),
              ),
            ],

            const SizedBox(height: WoussonSpacing.xl),
            WoussonButton.action(
              label: 'Enregistrer',
              icon: Icons.check,
              expanded: true,
              loading: _submitting,
              onPressed: _submitting ? null : _submit,
            ),
          ],
        ),
      ),
    );
  }
}
