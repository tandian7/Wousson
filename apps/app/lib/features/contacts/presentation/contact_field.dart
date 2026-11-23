import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/i18n/l10n.dart';
import '../../../core/permissions/permissions.dart';
import '../../../shared/widgets/wousson_text_field.dart';
import '../domain/contact.dart';
import 'contact_form_sheet.dart';
import 'contacts_providers.dart';

enum ContactRole { customer, supplier }

/// Choisir un client ou un fournisseur dans le carnet, ou taper un nom.
///
/// Sans fiche choisie, [nameController] garde le nom tapé : une vente
/// payée comptant n'en exige pas (ADR-049). Les suggestions s'affichent
/// sous le champ, pareil sur le Web et sur téléphone.
class ContactField extends ConsumerStatefulWidget {
  const ContactField({
    required this.role,
    required this.label,
    required this.selected,
    required this.onSelected,
    required this.nameController,
    this.helper,
    this.enabled = true,
    super.key,
  });

  final ContactRole role;
  final String label;
  final String? helper;
  final Contact? selected;
  final ValueChanged<Contact?> onSelected;
  final TextEditingController nameController;
  final bool enabled;

  @override
  ConsumerState<ContactField> createState() => _ContactFieldState();
}

class _ContactFieldState extends ConsumerState<ContactField> {
  static const int _maxSuggestions = 5;
  bool _focused = false;

  List<Contact> _suggestions(List<Contact> all) {
    final query = widget.nameController.text;
    if (foldForSearch(query).isEmpty) return const <Contact>[];
    return all
        .where((c) => !c.isArchived && c.matches(query))
        .take(_maxSuggestions)
        .toList();
  }

  Future<void> _create() async {
    final created = await showContactFormSheet(
      context,
      initialName: widget.nameController.text.trim(),
      customer: widget.role == ContactRole.customer,
      supplier: widget.role == ContactRole.supplier,
    );
    if (created != null) _choose(created);
  }

  void _choose(Contact contact) {
    widget.nameController.text = contact.name;
    FocusScope.of(context).unfocus();
    widget.onSelected(contact);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final selected = widget.selected;

    if (selected != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            widget.label,
            style: Theme.of(
              context,
            ).textTheme.labelSmall?.copyWith(color: WoussonColors.textMuted),
          ),
          const SizedBox(height: WoussonSpacing.xs),
          InputChip(
            avatar: const Icon(Icons.person_outline, size: 18),
            label: Text(
              selected.phone == null
                  ? selected.name
                  : '${selected.name}, ${selected.phone}',
            ),
            onDeleted: widget.enabled
                ? () {
                    widget.nameController.clear();
                    widget.onSelected(null);
                  }
                : null,
            deleteButtonTooltipMessage: l.ctcUnlink,
          ),
        ],
      );
    }

    final all = ref.watch(contactsProvider).value ?? const <Contact>[];
    final suggestions = _focused ? _suggestions(all) : const <Contact>[];
    final canCreate = ref.watch(accessProvider).can(Permissions.contactsWrite);
    final typed = widget.nameController.text.trim();

    return Focus(
      onFocusChange: (f) => setState(() => _focused = f),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          WoussonTextField(
            label: widget.label,
            helper: widget.helper,
            controller: widget.nameController,
            prefixIcon: Icons.search,
            enabled: widget.enabled,
            onChanged: (_) => setState(() {}),
          ),
          // Sur le Web, un clic hors du champ lui retire le focus avant que
          // la suggestion ne reçoive le clic : la liste compte comme le champ.
          if (_focused && typed.isNotEmpty)
            TextFieldTapRegion(
              child: Card(
                margin: const EdgeInsets.only(top: WoussonSpacing.xs),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    for (final c in suggestions)
                      ListTile(
                        dense: true,
                        leading: const Icon(Icons.person_outline),
                        title: Text(c.name),
                        subtitle: c.phone == null ? null : Text(c.phone!),
                        onTap: () => _choose(c),
                      ),
                    if (canCreate)
                      ListTile(
                        dense: true,
                        leading: const Icon(Icons.person_add_alt_outlined),
                        title: Text(l.ctcCreateNamed(typed)),
                        onTap: _create,
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
