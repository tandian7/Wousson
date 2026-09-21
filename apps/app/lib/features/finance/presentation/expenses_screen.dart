import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/errors/user_message.dart';
import '../../../core/permissions/permissions.dart';
import '../../../shared/widgets/wousson_badge.dart';
import '../../../shared/widgets/wousson_card.dart';
import '../../../shared/widgets/wousson_empty_state.dart';
import '../../../shared/widgets/wousson_error_state.dart';
import '../../../shared/widgets/wousson_loader.dart';
import '../../farms/presentation/current_farm_guard.dart';
import '../../insights/presentation/metric_widgets.dart' show formatAmount;
import '../domain/finance.dart';
import '../domain/period_closure.dart';
import 'expense_sheet.dart';
import 'finance_providers.dart';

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

/// LE GLOBAL D'ABORD, LE DETAIL ENSUITE. « Toutes » est le filtre
/// d'ouverture : l'eleveur lit ce que la ferme paie avant de le
/// decomposer. Le filtre se fait cote serveur, pour ne pas decomposer une
/// liste deja plafonnee (ADR-021).
class _ExpensesBody extends ConsumerStatefulWidget {
  const _ExpensesBody({required this.farmId});

  final String farmId;

  @override
  ConsumerState<_ExpensesBody> createState() => _ExpensesBodyState();
}

class _ExpensesBodyState extends ConsumerState<_ExpensesBody> {
  ExpenseScope _scope = ExpenseScope.all;

  @override
  Widget build(BuildContext context) {
    final farmId = widget.farmId;
    final query = ExpenseListQuery(farmId, _scope);
    final expenses = ref.watch(expensesProvider(query));
    final canWrite = ref.watch(accessProvider).can(Permissions.financeCreate);
    final closures = ref.watch(closureCalendarProvider(farmId));

    return Scaffold(
      body: expenses.when(
        loading: () => const WoussonLoader(message: 'Chargement des dépenses'),
        error: (error, _) => WoussonErrorState(
          title: 'Dépenses indisponibles',
          description:
              'Les dépenses n’ont pas pu être lues. Vérifiez votre connexion, '
              'puis réessayez.',
          details: '$error',
          onRetry: () => ref.invalidate(expensesProvider(query)),
        ),
        data: (list) {
          final filter = _ScopeFilter(
            value: _scope,
            onChanged: (scope) => setState(() => _scope = scope),
          );

          if (list.isEmpty && _scope != ExpenseScope.all) {
            return ListView(
              padding: const EdgeInsets.all(WoussonSpacing.lg),
              children: <Widget>[
                filter,
                const SizedBox(height: WoussonSpacing.xl),
                WoussonEmptyState(
                  icon: Icons.filter_alt_outlined,
                  title: switch (_scope) {
                    ExpenseScope.chicks => 'Aucune dépense poussins',
                    ExpenseScope.layers => 'Aucune dépense pondeuses',
                    ExpenseScope.shared => 'Aucune dépense commune',
                    ExpenseScope.all => 'Aucune dépense',
                  },
                  description:
                      'Les autres dépenses de la ferme restent dans « Toutes ».',
                ),
              ],
            );
          }

          if (list.isEmpty) {
            return WoussonEmptyState(
              icon: Icons.payments_outlined,
              title: 'Aucune dépense',
              description:
                  'Aliment, santé animale, personnel : ce que la ferme paie. '
                  'C’est ce qui donne le coût de production par alvéole.',
              actionLabel: canWrite ? 'Enregistrer une dépense' : null,
              onAction: canWrite ? () => _open(context, farmId) : null,
            );
          }

          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(expensesProvider(query));
              await ref.read(expensesProvider(query).future);
            },
            child: ListView.builder(
              padding: const EdgeInsets.all(WoussonSpacing.lg),
              itemCount: list.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: WoussonSpacing.md),
                    child: filter,
                  );
                }
                final expense = list[index - 1];
                return _ExpenseCard(
                  expense: expense,
                  farmId: farmId,
                  canWrite: canWrite,
                  monthClosed: closures.isClosed(expense.incurredOn),
                );
              },
            ),
          );
        },
      ),
      floatingActionButton: canWrite
          ? FloatingActionButton.extended(
              onPressed: () => _open(context, farmId),
              icon: const Icon(Icons.add),
              label: const Text('Dépense'),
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

    return Padding(
      padding: const EdgeInsets.only(bottom: WoussonSpacing.sm),
      child: WoussonCard(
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
                    _title(expense),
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
                    color: WoussonColors.blueLight,
                  ),
                ),
                if (expense.supplier != null) ...<Widget>[
                  Text(
                    ', ${expense.supplier}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: WoussonColors.blueLight,
                    ),
                  ),
                ],
                const Spacer(),
                if (expense.attachmentCount > 0) ...<Widget>[
                  const Icon(
                    Icons.attach_file,
                    size: 14,
                    color: WoussonColors.blueLight,
                  ),
                  Text(
                    '${expense.attachmentCount}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: WoussonColors.blueLight,
                    ),
                  ),
                  const SizedBox(width: WoussonSpacing.sm),
                ],
                WoussonBadge(
                  label: expense.status.label,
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
                    color: WoussonColors.blueLight,
                  ),
                  const SizedBox(width: WoussonSpacing.xs),
                  Text(
                    '${formatMonth(expense.incurredOn)} est clôturé',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: WoussonColors.blueLight,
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
      tooltip: 'Actions',
      icon: const Icon(
        Icons.more_vert,
        size: 20,
        color: WoussonColors.blueLight,
      ),
      onSelected: _run,
      itemBuilder: (context) => <PopupMenuEntry<_ExpenseAction>>[
        PopupMenuItem<_ExpenseAction>(
          value: _ExpenseAction.edit,
          child: const Text('Corriger'),
        ),
        if (cancelled)
          const PopupMenuItem<_ExpenseAction>(
            value: _ExpenseAction.restore,
            child: Text('Rétablir'),
          )
        else
          const PopupMenuItem<_ExpenseAction>(
            value: _ExpenseAction.cancel,
            child: Text('Annuler la dépense'),
          ),
      ],
    );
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

    if (action == _ExpenseAction.cancel) {
      final accepted = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Annuler cette dépense ?'),
          content: const Text(
            'Elle sortira de la marge et du coût par alvéole. Elle restera '
            'visible dans la liste, barrée : une dépense ne s’efface pas.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Revenir'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Annuler la dépense'),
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
      ref.invalidate(expensesProvider);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            describeFailure(
              error,
              action: 'La dépense n’a pas pu être modifiée.',
            ).message,
          ),
        ),
      );
    }
  }
}

enum _ExpenseAction { edit, cancel, restore }

/// Nature de la depense, et a qui elle se rattache quand ce n'est pas a
/// toute la ferme. « Commune » ne s'ecrit pas : c'est le cas courant, et
/// l'ecrire sur chaque ligne noierait les deux autres.
String _title(Expense expense) {
  final category = expense.livestockCategory;
  return category == null
      ? expense.category.label
      : '${expense.category.label} · ${category.label}';
}

class _ScopeFilter extends StatelessWidget {
  const _ScopeFilter({required this.value, required this.onChanged});

  final ExpenseScope value;
  final ValueChanged<ExpenseScope> onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: SegmentedButton<ExpenseScope>(
        segments: <ButtonSegment<ExpenseScope>>[
          for (final scope in ExpenseScope.values)
            ButtonSegment<ExpenseScope>(value: scope, label: Text(scope.label)),
        ],
        selected: <ExpenseScope>{value},
        showSelectedIcon: false,
        onSelectionChanged: (choice) => onChanged(choice.first),
      ),
    );
  }
}
