import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/i18n/l10n.dart';
import '../../../core/permissions/permissions.dart';
import '../../../shared/widgets/wousson_badge.dart';
import '../../../shared/widgets/wousson_empty_state.dart';
import '../../../shared/widgets/wousson_error_state.dart';
import '../../../shared/widgets/wousson_filter_bar.dart';
import '../../../shared/widgets/wousson_list_row.dart';
import '../../../shared/widgets/wousson_loader.dart';
import '../../../shared/widgets/wousson_text_field.dart';
import '../../insights/presentation/metric_widgets.dart' show formatAmount;
import '../domain/contact.dart';
import 'contact_form_sheet.dart';
import 'contacts_providers.dart';

enum _RoleFilter { all, customers, suppliers }

/// Le carnet des partenaires (ADR-049).
class ContactsScreen extends ConsumerStatefulWidget {
  const ContactsScreen({super.key});

  @override
  ConsumerState<ContactsScreen> createState() => _ContactsScreenState();
}

class _ContactsScreenState extends ConsumerState<ContactsScreen> {
  final _search = TextEditingController();
  _RoleFilter _role = _RoleFilter.all;
  bool _archived = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _keep(Contact c) =>
      c.isArchived == _archived &&
      switch (_role) {
        _RoleFilter.all => true,
        _RoleFilter.customers => c.isCustomer,
        _RoleFilter.suppliers => c.isSupplier,
      } &&
      c.matches(_search.text);

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final access = ref.watch(accessProvider);
    final canWrite = access.can(Permissions.contactsWrite);
    final contacts = ref.watch(contactsProvider);
    final unlinked = canWrite
        ? ref.watch(unlinkedCustomerNamesProvider).value ??
              const <UnlinkedCustomerName>[]
        : const <UnlinkedCustomerName>[];
    final filtered = _role != _RoleFilter.all || _archived;

    return Scaffold(
      body: Column(
        children: <Widget>[
          WoussonFilterBar(
            filters: <Widget>[
              WoussonFilterPill(
                icon: Icons.filter_list,
                label: switch (_role) {
                  _RoleFilter.all => l.ctcFilterAll,
                  _RoleFilter.customers => l.ctcFilterCustomers,
                  _RoleFilter.suppliers => l.ctcFilterSuppliers,
                },
                active: _role != _RoleFilter.all,
                onTap: () => setState(
                  () => _role = _RoleFilter
                      .values[(_role.index + 1) % _RoleFilter.values.length],
                ),
              ),
              WoussonFilterPill(
                icon: Icons.inventory_2_outlined,
                label: l.ctcFilterArchived,
                active: _archived,
                onTap: () => setState(() => _archived = !_archived),
              ),
            ],
            onReset: filtered
                ? () => setState(() {
                    _role = _RoleFilter.all;
                    _archived = false;
                  })
                : null,
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async {
                invalidateContacts(ref);
                await ref.read(contactsProvider.future);
              },
              child: ListView(
                padding: const EdgeInsets.all(WoussonSpacing.lg),
                children: <Widget>[
                  WoussonTextField.search(
                    label: l.ctcSearch,
                    controller: _search,
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: WoussonSpacing.md),
                  if (unlinked.isNotEmpty && !_archived) ...<Widget>[
                    _UnlinkedNames(names: unlinked),
                    const SizedBox(height: WoussonSpacing.lg),
                  ],
                  ...contacts.when(
                    loading: () => <Widget>[const WoussonLoader.inline()],
                    error: (error, _) => <Widget>[
                      WoussonErrorState(
                        title: l.ctcUnavailableTitle,
                        description: l.ctcUnavailableDescription,
                        details: '$error',
                        onRetry: () => invalidateContacts(ref),
                      ),
                    ],
                    data: (all) {
                      final list = all.where(_keep).toList();
                      if (list.isEmpty) {
                        return <Widget>[
                          WoussonEmptyState(
                            icon: Icons.contacts_outlined,
                            title: all.isEmpty ? l.ctcNone : l.ctcNoMatch,
                            description: all.isEmpty
                                ? l.ctcNoneDescription
                                : l.ctcNoMatchDescription,
                          ),
                        ];
                      }
                      return <Widget>[
                        for (final c in list) _ContactRow(contact: c),
                      ];
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: canWrite
          ? FloatingActionButton.extended(
              onPressed: () async {
                final created = await showContactFormSheet(context);
                if (created != null && context.mounted) {
                  await context.push<void>('/contacts/${created.id}');
                }
              },
              icon: const Icon(Icons.person_add_alt),
              label: Text(l.ctcNew),
            )
          : null,
    );
  }
}

class _ContactRow extends StatelessWidget {
  const _ContactRow({required this.contact});

  final Contact contact;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    return WoussonListRow(
      onTap: () => context.push('/contacts/${contact.id}'),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(contact.name, style: theme.textTheme.bodyLarge),
                if (contact.phone != null || contact.locality != null)
                  Text(
                    <String>[?contact.phone, ?contact.locality].join(', '),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: WoussonColors.textMuted,
                    ),
                  ),
              ],
            ),
          ),
          if (contact.isCustomer) WoussonBadge(label: l.ctcRoleCustomer),
          if (contact.isCustomer && contact.isSupplier)
            const SizedBox(width: WoussonSpacing.xs),
          if (contact.isSupplier) WoussonBadge(label: l.ctcRoleSupplier),
        ],
      ),
    );
  }
}

/// Noms écrits sur des ventes sans fiche : une fiche se crée d'un geste et
/// reprend ces ventes (ADR-049).
class _UnlinkedNames extends ConsumerWidget {
  const _UnlinkedNames({required this.names});

  final List<UnlinkedCustomerName> names;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final currency = ref.watch(workingCurrencyProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(l.ctcFoundInSales, style: theme.textTheme.titleSmall),
        const SizedBox(height: WoussonSpacing.xs),
        Text(
          l.ctcFoundInSalesHelp,
          style: theme.textTheme.bodySmall?.copyWith(
            color: WoussonColors.textMuted,
          ),
        ),
        const SizedBox(height: WoussonSpacing.sm),
        for (final n in names)
          WoussonListRow(
            onTap: () => showContactFormSheet(
              context,
              initialName: n.name,
              linkSalesNamed: n.name,
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(n.name, style: theme.textTheme.bodyLarge),
                      Text(
                        n.outstanding > 0
                            ? l.ctcSalesAndDue(
                                n.saleCount,
                                formatAmount(n.outstanding, currency),
                              )
                            : l.ctcSalesCount(n.saleCount),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: n.outstanding > 0
                              ? WoussonColors.redAccent
                              : WoussonColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.person_add_alt_outlined,
                  color: WoussonColors.bluePrimary,
                ),
              ],
            ),
          ),
      ],
    );
  }
}
