import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../../../shared/widgets/wousson_text_field.dart';
import '../../livestock/domain/livestock_event.dart' show productionDay;
import '../data/finance_repository.dart';
import '../domain/finance.dart';
import 'finance_providers.dart';

/// Saisie ou reprise d'une depense.
///
/// BROUILLON D'ABORD, CONFIRMATION ENSUITE. Une depense confirmee entre dans
/// la marge et le cout par alveole, et PostgreSQL la fige : la policy
/// `expenses_update` exige `status = 'draft'`. Le gestionnaire a donc un
/// moment pour relire avant que le chiffre ne compte.
///
/// La meme feuille sert a creer et a corriger. Un ecran separe pour la
/// reprise dupliquerait les memes champs et les memes controles, avec une
/// chance de les faire diverger.
class ExpenseSheet extends ConsumerStatefulWidget {
  const ExpenseSheet({required this.farmId, this.existing, super.key});

  final String farmId;

  /// Depense a reprendre. `null` pour une nouvelle saisie.
  final Expense? existing;

  @override
  ConsumerState<ExpenseSheet> createState() => _ExpenseSheetState();
}

class _ExpenseSheetState extends ConsumerState<ExpenseSheet> {
  late final _amountController = TextEditingController(
    text: widget.existing?.amount.toStringAsFixed(0) ?? '',
  );
  late final _supplierController = TextEditingController(
    text: widget.existing?.supplier ?? '',
  );
  late final _descriptionController = TextEditingController(
    text: widget.existing?.description ?? '',
  );

  late ExpenseCategory _category =
      widget.existing?.category ?? ExpenseCategory.feed;
  late DateTime _incurredOn = widget.existing?.incurredOn ?? DateTime.now();

  bool _submitting = false;
  String? _error;

  bool get _isEditing => widget.existing != null;

  @override
  void dispose() {
    _amountController.dispose();
    _supplierController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  double? get _amount => double.tryParse(
    _amountController.text.trim().replaceAll(' ', '').replaceAll(',', '.'),
  );

  Future<void> _submit({required bool confirm}) async {
    final amount = _amount;
    if (amount == null || amount <= 0) {
      setState(() => _error = 'Indiquez le montant de la depense.');
      return;
    }

    final userContext = ref.read(userContextProvider).value;
    final organizationId = userContext?.organizationId;
    if (organizationId == null) {
      setState(() => _error = 'Votre organisation n a pas pu etre determinee.');
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    final repository = ref.read(financeRepositoryProvider);
    final supplier = _supplierController.text.trim();
    final description = _descriptionController.text.trim();

    try {
      final existing = widget.existing;
      if (existing == null) {
        final created = await repository.createExpense(
          organizationId: organizationId,
          farmId: widget.farmId,
          category: _category,
          amount: amount,
          currency: ref.read(workingCurrencyProvider),
          incurredOn: _incurredOn,
          supplier: supplier.isEmpty ? null : supplier,
          description: description.isEmpty ? null : description,
        );
        if (confirm) await repository.confirmExpense(created);
      } else {
        final updated = await repository.updateExpense(
          existing,
          category: _category,
          amount: amount,
          incurredOn: _incurredOn,
          supplier: supplier.isEmpty ? null : supplier,
          description: description.isEmpty ? null : description,
        );
        if (confirm) await repository.confirmExpense(updated);
      }

      ref.invalidate(expensesProvider(widget.farmId));

      if (!mounted) return;
      Navigator.of(context).pop();
    } on FinanceEntryLocked catch (locked) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = locked.message;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = 'La depense n a pas pu etre enregistree. $error';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currency = ref.watch(workingCurrencyProvider);

    return Padding(
      padding: EdgeInsets.only(
        left: WoussonSpacing.lg,
        right: WoussonSpacing.lg,
        top: WoussonSpacing.lg,
        bottom: MediaQuery.viewInsetsOf(context).bottom + WoussonSpacing.lg,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              _isEditing ? 'Reprendre la depense' : 'Nouvelle depense',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: WoussonSpacing.lg),

            Text(
              'CATEGORIE',
              style: theme.textTheme.labelSmall?.copyWith(
                color: WoussonColors.blueLight,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: WoussonSpacing.sm),
            Wrap(
              spacing: WoussonSpacing.sm,
              runSpacing: WoussonSpacing.sm,
              children: <Widget>[
                for (final category in ExpenseCategory.values)
                  ChoiceChip(
                    label: Text(category.label),
                    selected: _category == category,
                    onSelected: _submitting
                        ? null
                        : (_) => setState(() => _category = category),
                  ),
              ],
            ),
            const SizedBox(height: WoussonSpacing.lg),

            WoussonTextField.number(
              label: 'Montant ($currency)',
              controller: _amountController,
              enabled: !_submitting,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: WoussonSpacing.md),

            WoussonTextField(
              label: 'Fournisseur',
              helper: 'Facultatif.',
              controller: _supplierController,
              enabled: !_submitting,
            ),
            const SizedBox(height: WoussonSpacing.md),

            WoussonTextField(
              label: 'Description',
              helper: 'Ce que couvre la depense.',
              controller: _descriptionController,
              maxLines: 2,
              enabled: !_submitting,
            ),
            const SizedBox(height: WoussonSpacing.md),

            _DateField(
              label: 'Date de la depense',
              value: _incurredOn,
              enabled: !_submitting,
              onPicked: (d) => setState(() => _incurredOn = d),
            ),

            if (_error != null) ...<Widget>[
              const SizedBox(height: WoussonSpacing.md),
              WoussonNotification.error(
                message: _error!,
                onDismiss: () => setState(() => _error = null),
              ),
            ],

            const SizedBox(height: WoussonSpacing.xl),

            // DEUX SORTIES, et la difference compte. « Enregistrer » laisse
            // un brouillon reprenable ; « Confirmer » le fige et le fait
            // entrer dans la marge. Un seul bouton obligerait a choisir
            // entre figer trop tot et ne jamais figer.
            WoussonButton.primary(
              label: 'Enregistrer en brouillon',
              expanded: true,
              loading: _submitting,
              onPressed: _submitting || (_amount ?? 0) <= 0
                  ? null
                  : () => _submit(confirm: false),
            ),
            const SizedBox(height: WoussonSpacing.sm),
            WoussonButton.action(
              label: 'Enregistrer et confirmer',
              icon: Icons.lock_outline,
              expanded: true,
              onPressed: _submitting || (_amount ?? 0) <= 0
                  ? null
                  : () => _submit(confirm: true),
            ),
            const SizedBox(height: WoussonSpacing.sm),
            Text(
              'Une depense confirmee entre dans la marge et ne se modifie '
              'plus.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: WoussonColors.blueLight,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Champ de date, partage par les feuilles financieres.
class _DateField extends StatelessWidget {
  const _DateField({
    required this.label,
    required this.value,
    required this.enabled,
    required this.onPicked,
  });

  final String label;
  final DateTime value;
  final bool enabled;
  final ValueChanged<DateTime> onPicked;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return InkWell(
      onTap: enabled ? () => _pick(context) : null,
      borderRadius: WoussonRadius.controlBorder,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: WoussonSpacing.sm),
        child: Row(
          children: <Widget>[
            Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
            Text(
              '${value.day.toString().padLeft(2, '0')}/'
              '${value.month.toString().padLeft(2, '0')}/${value.year}',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: WoussonColors.bluePrimary,
              ),
            ),
            const SizedBox(width: WoussonSpacing.sm),
            const Icon(
              Icons.calendar_today_outlined,
              size: 18,
              color: WoussonColors.blueLight,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pick(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: value,
      // Un an en arriere : au-dela, c'est un exercice comptable clos, et la
      // saisie serait presque toujours une faute de frappe.
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now(),
    );
    if (picked != null) onPicked(productionDay(picked));
  }
}

/// Reutilise par les autres feuilles financieres.
typedef FinanceDateField = _DateField;
