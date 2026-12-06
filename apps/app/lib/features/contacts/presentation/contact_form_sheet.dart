import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/errors/user_message.dart';
import '../../../core/i18n/l10n.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../../../shared/widgets/wousson_text_field.dart';
import '../domain/contact.dart';
import 'contacts_providers.dart';

/// Crée ou corrige une fiche. Rend la fiche enregistrée, ou `null`.
///
/// [linkSalesNamed] : la fiche reprend les ventes sans fiche de ce nom
/// (ADR-049).
Future<Contact?> showContactFormSheet(
  BuildContext context, {
  Contact? existing,
  String? initialName,
  String? initialPhone,
  bool customer = true,
  bool supplier = false,
  String? linkSalesNamed,
}) => showModalBottomSheet<Contact>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => _ContactFormSheet(
    existing: existing,
    initialName: initialName,
    initialPhone: initialPhone,
    customer: customer,
    supplier: supplier,
    linkSalesNamed: linkSalesNamed,
  ),
);

class _ContactFormSheet extends ConsumerStatefulWidget {
  const _ContactFormSheet({
    required this.existing,
    required this.initialName,
    required this.initialPhone,
    required this.customer,
    required this.supplier,
    required this.linkSalesNamed,
  });

  final Contact? existing;
  final String? initialName;
  final String? initialPhone;
  final bool customer;
  final bool supplier;
  final String? linkSalesNamed;

  @override
  ConsumerState<_ContactFormSheet> createState() => _ContactFormSheetState();
}

class _ContactFormSheetState extends ConsumerState<_ContactFormSheet> {
  late final _name = TextEditingController(
    text: widget.existing?.name ?? widget.initialName ?? '',
  );
  late final _phone = TextEditingController(
    text: widget.existing?.phone ?? widget.initialPhone ?? '',
  );
  late final _locality = TextEditingController(
    text: widget.existing?.locality ?? '',
  );
  late final _notes = TextEditingController(text: widget.existing?.notes ?? '');
  late bool _customer = widget.existing?.isCustomer ?? widget.customer;
  late bool _supplier = widget.existing?.isSupplier ?? widget.supplier;

  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _locality.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _submit(String? dialCode) async {
    final l = context.l10n;
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = l.ctcEnterName);
      return;
    }
    if (!isPhoneInputValid(_phone.text, dialCode: dialCode)) {
      setState(() => _error = l.ctcPhoneInvalid);
      return;
    }
    if (!_customer && !_supplier) {
      setState(() => _error = l.ctcChooseRole);
      return;
    }
    final organizationId = ref.read(userContextProvider).value?.organizationId;
    if (organizationId == null) {
      setState(() => _error = l.prodOrgUnknown);
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    final repository = ref.read(contactsRepositoryProvider);
    final phone = normalizePhone(_phone.text, dialCode: dialCode);
    try {
      final existing = widget.existing;
      final saved = existing == null
          ? await repository.create(
              organizationId: organizationId,
              name: name,
              phone: phone,
              locality: _locality.text,
              notes: _notes.text,
              isCustomer: _customer,
              isSupplier: _supplier,
            )
          : await repository.update(
              existing,
              name: name,
              phone: phone,
              locality: _locality.text,
              notes: _notes.text,
              isCustomer: _customer,
              isSupplier: _supplier,
            );

      final linkName = widget.linkSalesNamed;
      if (linkName != null) {
        await repository.attachSalesByName(saved.id, linkName);
      }

      invalidateContacts(ref, contactId: saved.id);
      if (!mounted) return;
      Navigator.of(context).pop(saved);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = describeFailure(error, action: l.ctcSaveFailed).message;
      });
    }
  }

  /// Une autre fiche porte déjà ce numéro : on prévient, sans bloquer.
  Contact? _samePhone(List<Contact> all, String? dialCode) {
    final phone = normalizePhone(_phone.text, dialCode: dialCode);
    if (phone == null) return null;
    for (final c in all) {
      if (c.phone == phone && c.id != widget.existing?.id) return c;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final dialCode = ref.watch(organizationDialCodeProvider).value;
    final twin = _samePhone(
      ref.watch(contactsProvider).value ?? const <Contact>[],
      dialCode,
    );

    return Padding(
      padding: EdgeInsets.only(
        left: WoussonSpacing.lg,
        right: WoussonSpacing.lg,
        bottom: MediaQuery.viewInsetsOf(context).bottom + WoussonSpacing.lg,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              widget.existing == null ? l.ctcNew : l.ctcEdit,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: WoussonSpacing.lg),
            WoussonTextField(
              label: l.commonLastName,
              controller: _name,
              enabled: !_submitting,
            ),
            const SizedBox(height: WoussonSpacing.md),
            WoussonTextField(
              label: l.commonPhone,
              helper: dialCode == null
                  ? l.ctcPhoneHelperNoCode
                  : l.ctcPhoneHelper('+$dialCode'),
              controller: _phone,
              keyboardType: TextInputType.phone,
              enabled: !_submitting,
              onChanged: (_) => setState(() {}),
            ),
            if (twin != null) ...<Widget>[
              const SizedBox(height: WoussonSpacing.sm),
              WoussonNotification(
                tone: WoussonNotificationTone.warning,
                message: l.ctcPhoneShared(twin.name),
              ),
            ],
            const SizedBox(height: WoussonSpacing.md),
            WoussonTextField(
              label: l.ctcLocality,
              controller: _locality,
              enabled: !_submitting,
            ),
            const SizedBox(height: WoussonSpacing.md),
            WoussonTextField(
              label: l.ctcNotes,
              controller: _notes,
              enabled: !_submitting,
              maxLines: 3,
            ),
            const SizedBox(height: WoussonSpacing.md),
            Wrap(
              spacing: WoussonSpacing.sm,
              children: <Widget>[
                FilterChip(
                  label: Text(l.ctcRoleCustomer),
                  selected: _customer,
                  onSelected: _submitting
                      ? null
                      : (v) => setState(() => _customer = v),
                ),
                FilterChip(
                  label: Text(l.ctcRoleSupplier),
                  selected: _supplier,
                  onSelected: _submitting
                      ? null
                      : (v) => setState(() => _supplier = v),
                ),
              ],
            ),
            if (widget.linkSalesNamed != null) ...<Widget>[
              const SizedBox(height: WoussonSpacing.md),
              Text(
                l.ctcLinksSalesNamed(widget.linkSalesNamed!),
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: WoussonColors.textMuted),
              ),
            ],
            if (_error != null) ...<Widget>[
              const SizedBox(height: WoussonSpacing.md),
              WoussonNotification.error(
                message: _error!,
                onDismiss: () => setState(() => _error = null),
              ),
            ],
            const SizedBox(height: WoussonSpacing.lg),
            WoussonButton.primary(
              label: l.ctcSave,
              icon: Icons.check,
              expanded: true,
              loading: _submitting,
              onPressed: _submitting ? null : () => _submit(dialCode),
            ),
          ],
        ),
      ),
    );
  }
}
