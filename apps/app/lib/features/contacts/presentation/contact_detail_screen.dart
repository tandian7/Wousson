import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/errors/user_message.dart';
import '../../../core/i18n/l10n.dart';
import '../../../core/permissions/permissions.dart';
import '../../../shared/widgets/wousson_badge.dart';
import '../../../shared/widgets/wousson_card.dart';
import '../../../shared/widgets/wousson_error_state.dart';
import '../../../shared/widgets/wousson_list_row.dart';
import '../../../shared/widgets/wousson_loader.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../../exports/presentation/export_actions.dart';
import '../../finance/domain/finance.dart';
import '../../insights/presentation/metric_widgets.dart' show formatAmount;
import '../domain/contact.dart';
import 'contact_form_sheet.dart';
import 'contacts_providers.dart';
import 'reminder_button.dart';

/// La page d'une fiche (ADR-049). Chaque chiffre se calcule à la lecture.
class ContactDetailScreen extends ConsumerWidget {
  const ContactDetailScreen({required this.contactId, super.key});

  final String contactId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    return ref
        .watch(contactProvider(contactId))
        .when(
          loading: () => const WoussonLoader(),
          error: (error, _) => WoussonErrorState(
            title: l.ctcUnavailableTitle,
            description: l.ctcUnavailableDescription,
            details: '$error',
            onRetry: () => ref.invalidate(contactProvider(contactId)),
          ),
          data: (contact) => _Body(contact: contact),
        );
  }
}

class _Body extends ConsumerStatefulWidget {
  const _Body({required this.contact});

  final Contact contact;

  @override
  ConsumerState<_Body> createState() => _BodyState();
}

enum _Action { edit, archive, restore, merge, delete }

class _BodyState extends ConsumerState<_Body> {
  String? _error;
  bool _busy = false;

  Contact get _c => widget.contact;

  Future<void> _run(_Action action) async {
    final l = context.l10n;
    final repository = ref.read(contactsRepositoryProvider);
    setState(() => _error = null);

    try {
      switch (action) {
        case _Action.edit:
          await showContactFormSheet(context, existing: _c);
          return;
        case _Action.archive || _Action.restore:
          setState(() => _busy = true);
          await repository.setArchived(
            _c.id,
            archived: action == _Action.archive,
          );
        case _Action.merge:
          final absorbed = await _pickToMerge();
          if (absorbed == null || !mounted) return;
          final ok = await _confirm(l.ctcMergeConfirm(absorbed.name, _c.name));
          if (!ok) return;
          setState(() => _busy = true);
          await repository.merge(keepId: _c.id, absorbId: absorbed.id);
          invalidateContacts(ref, contactId: absorbed.id);
        case _Action.delete:
          final ok = await _confirm(l.ctcDeleteConfirm(_c.name));
          if (!ok) return;
          setState(() => _busy = true);
          await repository.delete(_c.id);
          invalidateContacts(ref);
          if (mounted) context.pop();
          return;
      }
      invalidateContacts(ref, contactId: _c.id);
      if (mounted) setState(() => _busy = false);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        // Une fiche rattachée est retenue par sa clé étrangère.
        _error = action == _Action.delete && '$error'.contains('23503')
            ? l.ctcDeleteLinked
            : describeFailure(error, action: l.ctcSaveFailed).message;
      });
    }
  }

  Future<bool> _confirm(String message) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          content: Text(message),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(MaterialLocalizations.of(context).okButtonLabel),
            ),
          ],
        ),
      ) ??
      false;

  Future<Contact?> _pickToMerge() async {
    final all = await ref.read(contactsProvider.future);
    if (!mounted) return null;
    final others = all.where((c) => c.id != _c.id).toList();
    return showModalBottomSheet<Contact>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: WoussonSpacing.lg,
              ),
              child: Text(
                context.l10n.ctcMergePick(_c.name),
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            for (final c in others)
              ListTile(
                title: Text(c.name),
                subtitle: c.phone == null ? null : Text(c.phone!),
                onTap: () => Navigator.of(context).pop(c),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final access = ref.watch(accessProvider);
    final canWrite = access.can(Permissions.contactsWrite);
    final canManage = access.can(Permissions.contactsManage);

    return ListView(
      padding: const EdgeInsets.all(WoussonSpacing.lg),
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(_c.name, style: theme.textTheme.headlineSmall),
                  const SizedBox(height: WoussonSpacing.xs),
                  Wrap(
                    spacing: WoussonSpacing.xs,
                    runSpacing: WoussonSpacing.xs,
                    children: <Widget>[
                      if (_c.isCustomer) WoussonBadge(label: l.ctcRoleCustomer),
                      if (_c.isSupplier) WoussonBadge(label: l.ctcRoleSupplier),
                      if (_c.isArchived)
                        WoussonBadge(
                          label: l.ctcArchived,
                          tone: WoussonBadgeTone.pending,
                        ),
                    ],
                  ),
                ],
              ),
            ),
            if (_busy)
              const Padding(
                padding: EdgeInsets.all(WoussonSpacing.sm),
                child: SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              )
            else if (canWrite || canManage)
              PopupMenuButton<_Action>(
                tooltip: l.finActions,
                onSelected: _run,
                itemBuilder: (context) => <PopupMenuEntry<_Action>>[
                  if (canWrite)
                    PopupMenuItem(value: _Action.edit, child: Text(l.ctcEdit)),
                  if (canManage && !_c.isArchived)
                    PopupMenuItem(
                      value: _Action.archive,
                      child: Text(l.ctcArchive),
                    ),
                  if (canManage && _c.isArchived)
                    PopupMenuItem(
                      value: _Action.restore,
                      child: Text(l.ctcRestore),
                    ),
                  if (canManage)
                    PopupMenuItem(
                      value: _Action.merge,
                      child: Text(l.ctcMerge),
                    ),
                  if (canManage)
                    PopupMenuItem(
                      value: _Action.delete,
                      child: Text(l.ctcDelete),
                    ),
                ],
              ),
          ],
        ),
        if (_c.phone != null || _c.locality != null) ...<Widget>[
          const SizedBox(height: WoussonSpacing.sm),
          Text(
            <String>[?_c.phone, ?_c.locality].join(', '),
            style: theme.textTheme.bodyMedium,
          ),
        ],
        if (_c.notes != null) ...<Widget>[
          const SizedBox(height: WoussonSpacing.sm),
          Text(
            _c.notes!,
            style: theme.textTheme.bodySmall?.copyWith(
              color: WoussonColors.textMuted,
            ),
          ),
        ],
        if (_error != null) ...<Widget>[
          const SizedBox(height: WoussonSpacing.md),
          WoussonNotification.error(
            message: _error!,
            onDismiss: () => setState(() => _error = null),
          ),
        ],
        if (_c.isCustomer) ...<Widget>[
          const SizedBox(height: WoussonSpacing.lg),
          _CustomerSection(contactId: _c.id),
        ],
        if (_c.isSupplier) ...<Widget>[
          const SizedBox(height: WoussonSpacing.lg),
          _SupplierSection(contactId: _c.id),
        ],
      ],
    );
  }
}

class _CustomerSection extends ConsumerWidget {
  const _CustomerSection({required this.contactId});

  final String contactId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final summary = ref.watch(contactSummaryProvider(contactId));
    final sales = ref.watch(contactSalesProvider(contactId));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(l.ctcAsCustomer, style: theme.textTheme.titleMedium),
        const SizedBox(height: WoussonSpacing.sm),
        summary.when(
          loading: () => const WoussonLoader.inline(),
          error: (_, _) =>
              WoussonNotification.error(message: l.ctcUnavailableDescription),
          data: (farms) {
            // Sans vente, le reste dû vaut zéro et la relance reste
            // visible, éteinte : rien à réclamer (ADR-050).
            final due = farms.any((f) => f.outstanding > 0);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (farms.isEmpty) ...<Widget>[
                  Text(
                    l.ctcNoSales,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: WoussonColors.textMuted,
                    ),
                  ),
                  _Fact(
                    label: l.ctcOutstanding,
                    value: formatAmount(0, ref.watch(workingCurrencyProvider)),
                  ),
                  const SizedBox(height: WoussonSpacing.sm),
                ],
                for (final f in farms) _FarmSummaryCard(summary: f),
                ReminderButton(contactId: contactId, nothingDue: !due),
                if (due) ...<Widget>[
                  LastReminderLine(contactId: contactId),
                  _StatementAction(contactId: contactId),
                ],
              ],
            );
          },
        ),
        const SizedBox(height: WoussonSpacing.md),
        ...sales.when(
          loading: () => <Widget>[],
          error: (_, _) => <Widget>[],
          data: (list) => <Widget>[
            if (list.isNotEmpty)
              Text(l.ctcSalesHistory, style: theme.textTheme.titleSmall),
            for (final s in list)
              WoussonListRow(
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        '${formatDay(s.occurredOn)}, ${s.type.labelIn(l)}',
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                    Text(
                      formatAmount(s.totalAmount, s.currency),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        decoration: s.status == FinancialStatus.cancelled
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// Le relevé a besoin du nom et du téléphone de la fiche.
class _StatementAction extends ConsumerWidget {
  const _StatementAction({required this.contactId});

  final String contactId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final contact = ref.watch(contactProvider(contactId)).value;
    if (contact == null) return const SizedBox.shrink();
    return StatementButton(
      contactId: contactId,
      customerName: contact.name,
      customerPhone: contact.phone,
    );
  }
}

class _FarmSummaryCard extends StatelessWidget {
  const _FarmSummaryCard({required this.summary});

  final ContactFarmSummary summary;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final s = summary;
    final average = s.averageTrayPrice;
    return Padding(
      padding: const EdgeInsets.only(bottom: WoussonSpacing.sm),
      child: WoussonCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(s.farmName, style: theme.textTheme.titleSmall),
            const SizedBox(height: WoussonSpacing.xs),
            _Fact(
              label: l.ctcOutstanding,
              value: formatAmount(s.outstanding, s.currency),
              alert: s.outstanding > 0,
            ),
            _Fact(
              label: l.ctcTotalBought,
              value: formatAmount(s.totalBought, s.currency),
            ),
            if (s.lastSaleOn != null)
              _Fact(label: l.ctcLastSale, value: formatDay(s.lastSaleOn!)),
            if (average != null)
              _Fact(
                label: l.ctcAverageTrayPrice,
                value: formatAmount(average, s.currency),
              ),
          ],
        ),
      ),
    );
  }
}

class _SupplierSection extends ConsumerWidget {
  const _SupplierSection({required this.contactId});

  final String contactId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final prices = ref.watch(supplierFeedPricesProvider(contactId)).value;
    final expenses = ref.watch(contactExpensesProvider(contactId)).value;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(l.ctcAsSupplier, style: theme.textTheme.titleMedium),
        const SizedBox(height: WoussonSpacing.sm),
        for (final p in prices ?? const <SupplierFeedPrice>[])
          Padding(
            padding: const EdgeInsets.only(bottom: WoussonSpacing.sm),
            child: WoussonCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(p.itemName, style: theme.textTheme.titleSmall),
                  _Fact(
                    label: l.ctcAveragePricePer(p.unit),
                    value: formatAmount(p.averagePrice, p.currency),
                  ),
                  _Fact(
                    label: l.ctcLastPricePer(p.unit),
                    value: formatAmount(p.lastPrice, p.currency),
                  ),
                ],
              ),
            ),
          ),
        if (expenses != null && expenses.isEmpty)
          Text(
            l.ctcNoExpenses,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: WoussonColors.textMuted,
            ),
          ),
        for (final e in expenses ?? const <Expense>[])
          WoussonListRow(
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    '${formatDay(e.incurredOn)}, ${e.category.labelIn(l)}',
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
                Text(
                  formatAmount(e.amount, e.currency),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    decoration: e.status == FinancialStatus.cancelled
                        ? TextDecoration.lineThrough
                        : null,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.label, required this.value, this.alert = false});

  final String label;
  final String value;
  final bool alert;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: WoussonSpacing.xs),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: WoussonColors.textMuted,
              ),
            ),
          ),
          Text(
            value,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: alert ? WoussonColors.redAccent : null,
            ),
          ),
        ],
      ),
    );
  }
}

String formatDay(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
