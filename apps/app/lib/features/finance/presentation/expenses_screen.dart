import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/errors/user_message.dart';
import '../../../core/i18n/l10n.dart';
import '../../../core/permissions/permissions.dart';
import '../../../shared/widgets/wousson_badge.dart';
import '../../../shared/widgets/wousson_empty_state.dart';
import '../../../shared/widgets/wousson_error_state.dart';
import '../../../shared/widgets/wousson_filter_bar.dart';
import '../../../shared/widgets/wousson_icon.dart';
import '../../../shared/widgets/wousson_list_row.dart';
import '../../../shared/widgets/wousson_loader.dart';
import '../../farms/presentation/current_farm_guard.dart';
import '../../insights/presentation/insights_providers.dart';
import '../../insights/presentation/metric_widgets.dart' show formatAmount;
import '../../insights/presentation/period_selector.dart';
import '../../inventory/presentation/inventory_providers.dart'
    show invalidateStock;
import '../domain/finance.dart';
import '../domain/period_closure.dart';
import 'expense_sheet.dart';
import 'finance_providers.dart';
import 'justificatifs_sheet.dart';
import 'period_total.dart';

/// Depenses de la ferme.
///
/// CE QUI FIGE UNE LIGNE EST LA CLOTURE DE SON MOIS (ADR-016), pas son
/// statut. Tant que le mois est ouvert, une depense confirmee se corrige et
/// s'annule ; une fois le mois arrete par le responsable, la ligne ne
/// repond plus au toucher et la carte dit pourquoi.
///
/// LE STATUT RESTE VISIBLE parce qu'il dit autre chose : un brouillon ne
/// compte dans aucune marge, une annulee en est sortie. Ce sont deux
/// informations distinctes, et les confondre ferait chercher une correction
/// impossible ou croire figee une ligne qui ne l'est pas.
class ExpensesScreen extends ConsumerWidget {
  const ExpensesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return CurrentFarmGuard(
      builder: (context, farmId) => _ExpensesBody(farmId: farmId),
    );
  }
}

/// Ouvre sur « Toutes » ; le filtre se fait cote serveur.
class _ExpensesBody extends ConsumerStatefulWidget {
  const _ExpensesBody({required this.farmId});

  final String farmId;

  @override
  ConsumerState<_ExpensesBody> createState() => _ExpensesBodyState();
}

class _ExpensesBodyState extends ConsumerState<_ExpensesBody> {
  ExpenseScope _scope = ExpenseScope.all;
  bool _withoutProof = false;

  bool get _filtered => _scope != ExpenseScope.all || _withoutProof;

  @override
  Widget build(BuildContext context) {
    final farmId = widget.farmId;
    final window = ref.watch(focusedWindowProvider);
    final query = ExpenseListQuery(farmId, window, _scope, _withoutProof);
    final expenses = ref.watch(expensesProvider(query));
    final canWrite = ref.watch(accessProvider).can(Permissions.expensesCreate);
    final closures = ref.watch(closureCalendarProvider(farmId));

    final header = <Widget>[
      PeriodTotal(totals: ref.watch(expenseTotalsProvider(query))),
      const SizedBox(height: WoussonSpacing.md),
    ];

    // LA BARRE RESTE EN TETE, HORS DU DEFILEMENT, dans tous les etats. Un
    // mois vide ne doit pas retirer le moyen d'aller voir le precedent.
    return Scaffold(
      body: Column(
        children: <Widget>[
          PeriodFilterBar(
            extra: <Widget>[
              _ScopeFilter(
                value: _scope,
                onChanged: (scope) => setState(() => _scope = scope),
              ),
              WoussonFilterPill(
                icon: Icons.receipt_long_outlined,
                label: context.l10n.filterWithoutProof,
                active: _withoutProof,
                onTap: () => setState(() => _withoutProof = !_withoutProof),
              ),
            ],
            onReset: _filtered
                ? () => setState(() {
                    _scope = ExpenseScope.all;
                    _withoutProof = false;
                  })
                : null,
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async {
                ref
                  ..invalidate(expensesProvider(query))
                  ..invalidate(expenseTotalsProvider(query));
                await ref.read(expensesProvider(query).future);
              },
              child: ListView(
                padding: const EdgeInsets.all(WoussonSpacing.lg),
                children: <Widget>[
                  ...header,
                  ...expenses.when(
                    loading: () => <Widget>[const WoussonLoader.inline()],
                    error: (error, _) => <Widget>[
                      WoussonErrorState(
                        title: context.l10n.finExpUnavailableTitle,
                        description: context.l10n.finExpUnavailableDescription,
                        details: '$error',
                        onRetry: () => ref.invalidate(expensesProvider(query)),
                      ),
                    ],
                    data: (list) => list.isEmpty
                        ? <Widget>[
                            WoussonEmptyState(
                              icon: Icons.filter_alt_outlined,
                              glyph: _filtered ? null : WoussonGlyph.depenses,
                              title: _withoutProof
                                  ? context.l10n.finExpAllHaveProof
                                  : switch (_scope) {
                                      ExpenseScope.chicks =>
                                        context.l10n.finExpNoneChicks,
                                      ExpenseScope.layers =>
                                        context.l10n.finExpNoneLayers,
                                      ExpenseScope.shared =>
                                        context.l10n.finExpNoneShared,
                                      ExpenseScope.all =>
                                        context.l10n.finExpNone,
                                    },
                              description: _filtered
                                  ? context.l10n.finExpOthersInAll
                                  : context.l10n.finExpNoneDescription,
                            ),
                          ]
                        : <Widget>[
                            for (final expense in list)
                              _ExpenseCard(
                                expense: expense,
                                farmId: farmId,
                                canWrite: canWrite,
                                monthClosed: closures.isClosed(
                                  expense.incurredOn,
                                ),
                              ),
                          ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: canWrite
          ? FloatingActionButton.extended(
              onPressed: () => _open(context, farmId),
              icon: const Icon(Icons.add),
              label: Text(context.l10n.finExpShort),
            )
          : null,
    );
  }

  static void _open(BuildContext context, String farmId, {Expense? existing}) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => ExpenseSheet(farmId: farmId, existing: existing),
    );
  }
}

class _ExpenseCard extends ConsumerWidget {
  const _ExpenseCard({
    required this.expense,
    required this.farmId,
    required this.canWrite,
    required this.monthClosed,
  });

  final Expense expense;
  final String farmId;
  final bool canWrite;

  /// Le mois de la depense a ete arrete par le responsable.
  final bool monthClosed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final editable = canWrite && expense.isEditable && !monthClosed;

    return WoussonListRow(
      // Une ligne qu'on ne peut plus corriger ne repond pas au toucher,
      // plutot que d'ouvrir un formulaire qui refuserait d'enregistrer.
      onTap: editable
          ? () => _ExpensesBodyState._open(context, farmId, existing: expense)
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  _title(expense, context.l10n),
                  style: theme.textTheme.bodyLarge,
                ),
              ),
              Text(
                formatAmount(expense.amount, expense.currency),
                style: theme.textTheme.titleMedium?.copyWith(
                  color: WoussonColors.bluePrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: WoussonSpacing.xs),
          Row(
            children: <Widget>[
              Text(
                _shortDate(expense.incurredOn),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: WoussonColors.textMuted,
                ),
              ),
              if (expense.supplier != null) ...<Widget>[
                Text(
                  ', ${expense.supplier}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: WoussonColors.textMuted,
                  ),
                ),
              ],
              const Spacer(),
              // Hors du toucher de la ligne : une dépense d'un mois clos
              // ne s'ouvre plus, mais ses pièces se consultent et s'ajoutent.
              if (expense.attachmentCount > 0 || canWrite) ...<Widget>[
                InkWell(
                  borderRadius: BorderRadius.circular(WoussonRadius.control),
                  onTap: () => showJustificatifsSheet(
                    context,
                    expense: expense,
                    canWrite: canWrite,
                    monthClosed: monthClosed,
                  ),
                  child: Tooltip(
                    message: context.l10n.finProofOpen,
                    child: Padding(
                      padding: const EdgeInsets.all(WoussonSpacing.xs),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            expense.attachmentCount > 0
                                ? Icons.attach_file
                                : Icons.add_a_photo_outlined,
                            size: 16,
                            color: WoussonColors.textMuted,
                          ),
                          if (expense.attachmentCount > 0)
                            Text(
                              '${expense.attachmentCount}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: WoussonColors.textMuted,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: WoussonSpacing.sm),
              ],
              WoussonBadge(
                label: expense.status.labelIn(context.l10n),
                tone: switch (expense.status) {
                  FinancialStatus.confirmed => WoussonBadgeTone.positive,
                  FinancialStatus.cancelled ||
                  FinancialStatus.reversed => WoussonBadgeTone.neutral,
                  FinancialStatus.draft => WoussonBadgeTone.pending,
                },
              ),
              if (canWrite && expense.isEditable && !monthClosed)
                _ExpenseMenu(expense: expense, farmId: farmId),
            ],
          ),

          // LE MOIS CLOS SE DIT, il ne se devine pas a l'absence de
          // reaction au toucher. Sans cette ligne, le gestionnaire croit
          // a une panne et reessaie.
          if (monthClosed) ...<Widget>[
            const SizedBox(height: WoussonSpacing.xs),
            Row(
              children: <Widget>[
                const Icon(
                  Icons.lock_outline,
                  size: 14,
                  color: WoussonColors.textMuted,
                ),
                const SizedBox(width: WoussonSpacing.xs),
                Text(
                  context.l10n.finMonthClosed(formatMonth(expense.incurredOn)),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: WoussonColors.textMuted,
                  ),
                ),
              ],
            ),
          ],
          if (expense.description != null) ...<Widget>[
            const SizedBox(height: WoussonSpacing.xs),
            Text(
              expense.description!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: WoussonColors.neutralInk,
              ),
            ),
          ],
        ],
      ),
    );
  }

  static String _shortDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}/${date.year}';
}

/// Annuler une depense, ou la retablir.
///
/// « ANNULER » EST LE « SUPPRIMER » DE CE PRODUIT. La ligne quitte tous les
/// totaux et reste au journal, barree, avec qui l'a annulee : une
/// transaction financiere ne s'efface pas (`docs/finance-billing.md`).
///
/// « RETABLIR » EXISTE PARCE QUE L'ANNULATION EST UN CLIC. Sans lui, une
/// erreur de manipulation couterait une ressaisie complete, justificatif
/// compris.
class _ExpenseMenu extends ConsumerStatefulWidget {
  const _ExpenseMenu({required this.expense, required this.farmId});

  final Expense expense;
  final String farmId;

  @override
  ConsumerState<_ExpenseMenu> createState() => _ExpenseMenuState();
}

class _ExpenseMenuState extends ConsumerState<_ExpenseMenu> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final cancelled = widget.expense.status == FinancialStatus.cancelled;

    if (_busy) {
      return const Padding(
        padding: EdgeInsets.all(WoussonSpacing.sm),
        child: SizedBox(
          width: 16,
          height: 16,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }

    return PopupMenuButton<_ExpenseAction>(
      tooltip: context.l10n.finActions,
      icon: const Icon(
        Icons.more_vert,
        size: 20,
        color: WoussonColors.textMuted,
      ),
      onSelected: _run,
      itemBuilder: (context) => <PopupMenuEntry<_ExpenseAction>>[
        PopupMenuItem<_ExpenseAction>(
          value: _ExpenseAction.edit,
          child: Text(context.l10n.finCorrect),
        ),
        // Un achat d'aliment annule a deja rendu son stock : le retablir
        // ferait rentrer une marchandise ressortie (ADR-036).
        if (cancelled && !widget.expense.isStockPurchase)
          PopupMenuItem<_ExpenseAction>(
            value: _ExpenseAction.restore,
            child: Text(context.l10n.finRestore),
          )
        else if (!cancelled)
          PopupMenuItem<_ExpenseAction>(
            value: _ExpenseAction.cancel,
            child: Text(context.l10n.finExpCancel),
          ),
      ],
    );
  }

  Future<void> _cancelPurchase() async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => const _CancelPurchaseDialog(),
    );
    if (reason == null || !mounted) return;

    setState(() => _busy = true);
    try {
      await ref
          .read(financeRepositoryProvider)
          .cancelFeedPurchase(
            widget.expense,
            reason: reason,
            operationId: const Uuid().v4(),
          );
      ref
        ..invalidate(expensesProvider)
        ..invalidate(expenseTotalsProvider)
        ..invalidate(financeMetricsProvider)
        ..invalidate(productionCostProvider);
      invalidateStock(ref, widget.farmId);
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            describeFailure(
              error,
              action: context.l10n.finExpUpdateFailedAction,
            ).message,
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _run(_ExpenseAction action) async {
    if (action == _ExpenseAction.edit) {
      _ExpensesBodyState._open(
        context,
        widget.farmId,
        existing: widget.expense,
      );
      return;
    }

    if (action == _ExpenseAction.cancel && widget.expense.isStockPurchase) {
      await _cancelPurchase();
      return;
    }

    if (action == _ExpenseAction.cancel) {
      final accepted = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(context.l10n.finExpCancelQuestion),
          content: Text(context.l10n.finExpCancelExplanation),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(context.l10n.finGoBack),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(context.l10n.finExpCancel),
            ),
          ],
        ),
      );
      if (accepted != true) return;
    }

    if (!mounted) return;
    setState(() => _busy = true);

    final repository = ref.read(financeRepositoryProvider);

    try {
      await switch (action) {
        _ExpenseAction.cancel => repository.cancelExpense(widget.expense),
        _ExpenseAction.restore => repository.restoreExpense(widget.expense),
        _ExpenseAction.edit => Future<void>.value(),
      };
      ref
        ..invalidate(expensesProvider)
        ..invalidate(expenseTotalsProvider)
        ..invalidate(financeMetricsProvider)
        ..invalidate(productionCostProvider);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            describeFailure(
              error,
              action: context.l10n.finExpUpdateFailedAction,
            ).message,
          ),
        ),
      );
    }
  }
}

enum _ExpenseAction { edit, cancel, restore }

/// Annuler un achat d'aliment : une fois, avec sa justification, et le
/// stock rend ce que l'achat a fait entrer. Refuse si c'est consomme.
class _CancelPurchaseDialog extends StatefulWidget {
  const _CancelPurchaseDialog();

  @override
  State<_CancelPurchaseDialog> createState() => _CancelPurchaseDialogState();
}

class _CancelPurchaseDialogState extends State<_CancelPurchaseDialog> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.l10n.finExpCancelQuestion),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(context.l10n.finFeedCancelExplanation),
          const SizedBox(height: WoussonSpacing.md),
          TextField(
            controller: _reason,
            maxLines: 2,
            decoration: InputDecoration(
              labelText: context.l10n.stkJustification,
              helperText: context.l10n.stkJustificationRequired,
            ),
            onChanged: (_) => setState(() {}),
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.l10n.finGoBack),
        ),
        FilledButton(
          onPressed: _reason.text.trim().isEmpty
              ? null
              : () => Navigator.of(context).pop(_reason.text.trim()),
          child: Text(context.l10n.finExpCancel),
        ),
      ],
    );
  }
}

/// Nature de la depense, suivie de sa categorie si elle n'est pas commune.
String _title(Expense expense, AppLocalizations l) {
  final category = expense.livestockCategory;
  return category == null
      ? expense.category.labelIn(l)
      : '${expense.category.labelIn(l)}, ${category.manyIn(l)}';
}

/// La categorie d'animal, en pastille. Elle dit « Categorie » tant qu'elle
/// ne filtre rien, et le nom du filtre des qu'elle filtre.
class _ScopeFilter extends StatelessWidget {
  const _ScopeFilter({required this.value, required this.onChanged});

  final ExpenseScope value;
  final ValueChanged<ExpenseScope> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    return WoussonFilterPill(
      icon: Icons.filter_list,
      label: value == ExpenseScope.all
          ? l10n.filterCategoryTitle
          : value.labelIn(l10n),
      active: value != ExpenseScope.all,
      onTap: () async {
        final chosen = await showModalBottomSheet<ExpenseScope>(
          context: context,
          showDragHandle: true,
          builder: (context) => SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: WoussonSpacing.lg,
                  ),
                  child: Text(
                    l10n.filterCategoryTitle,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                const SizedBox(height: WoussonSpacing.sm),
                for (final scope in ExpenseScope.values)
                  ListTile(
                    title: Text(scope.labelIn(l10n)),
                    trailing: scope == value
                        ? const Icon(
                            Icons.check,
                            color: WoussonColors.bluePrimary,
                          )
                        : null,
                    onTap: () => Navigator.of(context).pop(scope),
                  ),
                const SizedBox(height: WoussonSpacing.sm),
              ],
            ),
          ),
        );
        if (chosen != null) onChanged(chosen);
      },
    );
  }
}
