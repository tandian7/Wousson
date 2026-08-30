import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/permissions/permissions.dart';
import '../../../shared/widgets/wousson_badge.dart';
import '../../../shared/widgets/wousson_card.dart';
import '../../../shared/widgets/wousson_empty_state.dart';
import '../../../shared/widgets/wousson_error_state.dart';
import '../../../shared/widgets/wousson_loader.dart';
import '../../farms/presentation/current_farm_guard.dart';
import '../../insights/presentation/metric_widgets.dart' show formatAmount;
import '../domain/finance.dart';
import 'expense_sheet.dart';
import 'finance_providers.dart';

/// Depenses de la ferme.
///
/// DEUX ETATS VISIBLES, et la distinction est la raison d'etre de l'ecran :
/// un brouillon se reprend, une depense confirmee est figee et compte dans
/// la marge. Les afficher pareil laisserait croire qu'on peut encore
/// corriger un chiffre qui est deja entre dans un resultat.
class ExpensesScreen extends ConsumerWidget {
  const ExpensesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return CurrentFarmGuard(
      builder: (context, farmId) => _ExpensesBody(farmId: farmId),
    );
  }
}

class _ExpensesBody extends ConsumerWidget {
  const _ExpensesBody({required this.farmId});

  final String farmId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final expenses = ref.watch(expensesProvider(farmId));
    final canWrite = ref.watch(accessProvider).can(Permissions.financeCreate);

    return Scaffold(
      body: expenses.when(
        loading: () => const WoussonLoader(message: 'Chargement des depenses'),
        error: (error, _) => WoussonErrorState(
          title: 'Depenses indisponibles',
          description:
              'Les depenses n ont pas pu etre lues. Verifiez votre connexion, '
              'puis reessayez.',
          details: '$error',
          onRetry: () => ref.invalidate(expensesProvider(farmId)),
        ),
        data: (list) {
          if (list.isEmpty) {
            return WoussonEmptyState(
              icon: Icons.payments_outlined,
              title: 'Aucune depense',
              description:
                  'Aliment, sante animale, personnel : ce que la ferme paie. '
                  'C est ce qui donne le cout de production par alveole.',
              actionLabel: canWrite ? 'Enregistrer une depense' : null,
              onAction: canWrite ? () => _open(context, farmId) : null,
            );
          }

          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(expensesProvider(farmId));
              await ref.read(expensesProvider(farmId).future);
            },
            child: ListView.builder(
              padding: const EdgeInsets.all(WoussonSpacing.lg),
              itemCount: list.length,
              itemBuilder: (context, index) => _ExpenseCard(
                expense: list[index],
                farmId: farmId,
                canWrite: canWrite,
              ),
            ),
          );
        },
      ),
      floatingActionButton: canWrite
          ? FloatingActionButton.extended(
              onPressed: () => _open(context, farmId),
              icon: const Icon(Icons.add),
              label: const Text('Depense'),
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

class _ExpenseCard extends StatelessWidget {
  const _ExpenseCard({
    required this.expense,
    required this.farmId,
    required this.canWrite,
  });

  final Expense expense;
  final String farmId;
  final bool canWrite;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final editable = canWrite && expense.isEditable;

    return Padding(
      padding: const EdgeInsets.only(bottom: WoussonSpacing.sm),
      child: WoussonCard(
        // Seul un brouillon s'ouvre. Une depense confirmee ne repond pas au
        // toucher, plutot que d'ouvrir un formulaire qui refuserait
        // d'enregistrer.
        onTap: editable
            ? () => _ExpensesBody._open(context, farmId, existing: expense)
            : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    expense.category.label,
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
                    ' · ${expense.supplier}',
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
                  tone: expense.status == FinancialStatus.confirmed
                      ? WoussonBadgeTone.positive
                      : WoussonBadgeTone.pending,
                ),
              ],
            ),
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
