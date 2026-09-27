import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/errors/user_message.dart';
import '../../../core/i18n/l10n.dart';
import '../../../core/money/currency.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_date_field.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../../../shared/widgets/wousson_text_field.dart';
import '../../insights/presentation/insights_providers.dart'
    show financeMetricsProvider, productionCostProvider;
import '../../livestock/domain/livestock_category.dart';
import '../../livestock/presentation/category_choice.dart';
import '../data/finance_repository.dart';
import '../domain/finance.dart';
import '../domain/period_closure.dart';
import 'finance_providers.dart';

/// Saisie ou reprise d'une depense.
///
/// BROUILLON D'ABORD, CONFIRMATION ENSUITE. Une depense confirmee entre dans
/// la marge et le cout par alveole ; le gestionnaire a donc un moment pour
/// relire avant que le chiffre ne compte.
///
/// CONFIRMER NE FIGE PLUS (ADR-016). C'est la cloture du mois qui fige, et
/// elle appartient au responsable. Une depense confirmee reste donc
/// reprenable ici tant que son mois est ouvert, et la feuille refuse
/// d'envoyer vers un mois clos, plutot que de laisser le serveur le dire
/// apres coup.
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
    text: switch (widget.existing) {
      final e? => amountInputText(e.amount, e.currency),
      null => '',
    },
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

  /// Commune (`null`) par defaut : c'est le seul choix jamais faux.
  late LivestockCategory? _livestock = widget.existing?.livestockCategory;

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
      setState(() => _error = context.l10n.finExpEnterAmount);
      return;
    }

    final userContext = ref.read(userContextProvider).value;
    final organizationId = userContext?.organizationId;
    if (organizationId == null) {
      setState(() => _error = context.l10n.prodOrgUnknown);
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
          livestockCategory: _livestock,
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
          livestockCategory: (value: _livestock),
        );
        if (confirm) await repository.confirmExpense(updated);
      }

      ref
        ..invalidate(expensesProvider)
        ..invalidate(expenseTotalsProvider)
        ..invalidate(financeMetricsProvider)
        ..invalidate(productionCostProvider);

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
        _error = describeFailure(
          error,
          action: context.l10n.finExpSaveFailedAction,
        ).message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currency = ref.watch(workingCurrencyProvider);

    // Dit avant l'envoi, pas apres. Le serveur refusera de toute facon ;
    // l'annoncer ici evite de saisir une depense entiere pour apprendre
    // ensuite qu'elle n'a nulle part ou aller.
    final closedMonth = ref
        .watch(closureCalendarProvider(widget.farmId))
        .isClosed(_incurredOn);
    final blocked = _submitting || (_amount ?? 0) <= 0 || closedMonth;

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
              _isEditing ? context.l10n.finExpResume : context.l10n.finExpNew,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: WoussonSpacing.lg),

            Text(
              context.l10n.finExpCategory,
              style: theme.textTheme.labelSmall?.copyWith(
                color: WoussonColors.textMuted,
              ),
            ),
            const SizedBox(height: WoussonSpacing.sm),
            Wrap(
              spacing: WoussonSpacing.sm,
              runSpacing: WoussonSpacing.sm,
              children: <Widget>[
                for (final category in ExpenseCategory.values)
                  ChoiceChip(
                    label: Text(category.labelIn(context.l10n)),
                    selected: _category == category,
                    onSelected: _submitting
                        ? null
                        : (_) => setState(() => _category = category),
                  ),
              ],
            ),
            const SizedBox(height: WoussonSpacing.lg),

            CategoryChoice(
              label: context.l10n.finExpAttachedTo,
              value: _livestock,
              sharedLabel: context.l10n.finExpShared,
              enabled: !_submitting,
              onChanged: (value) => setState(() => _livestock = value),
            ),
            const SizedBox(height: WoussonSpacing.xs),
            Text(
              switch (_livestock) {
                LivestockCategory.chick => context.l10n.finExpHintChicks,
                LivestockCategory.layer => context.l10n.finExpHintLayers,
                null => context.l10n.finExpHintShared,
              },
              style: theme.textTheme.bodySmall?.copyWith(
                color: WoussonColors.textMuted,
              ),
            ),
            const SizedBox(height: WoussonSpacing.lg),

            WoussonTextField.number(
              label: context.l10n.finExpAmount(currency),
              controller: _amountController,
              enabled: !_submitting,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: WoussonSpacing.md),

            WoussonTextField(
              label: context.l10n.finExpSupplier,
              helper: 'Facultatif.',
              controller: _supplierController,
              enabled: !_submitting,
            ),
            const SizedBox(height: WoussonSpacing.md),

            WoussonTextField(
              label: context.l10n.finExpDescription,
              helper: context.l10n.finExpDescriptionHelper,
              controller: _descriptionController,
              maxLines: 2,
              enabled: !_submitting,
            ),
            const SizedBox(height: WoussonSpacing.md),

            WoussonDateField(
              label: context.l10n.finExpDate,
              value: _incurredOn,
              enabled: !_submitting,
              onPicked: (d) => setState(() => _incurredOn = d),
            ),

            if (closedMonth) ...<Widget>[
              const SizedBox(height: WoussonSpacing.md),
              WoussonNotification(
                message: context.l10n.finMonthClosedNoEntry(
                  formatMonth(_incurredOn),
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

            const SizedBox(height: WoussonSpacing.xl),

            // DEUX SORTIES, et la difference compte. « Brouillon » laisse
            // une ligne qui ne compte nulle part ; « Confirmer » la fait
            // entrer dans la marge et le cout par alveole. Aucune des deux
            // ne fige : c'est la cloture du mois qui fige (ADR-016).
            WoussonButton.primary(
              label: context.l10n.finSaveDraft,
              expanded: true,
              loading: _submitting,
              onPressed: blocked ? null : () => _submit(confirm: false),
            ),
            const SizedBox(height: WoussonSpacing.sm),
            WoussonButton.action(
              label: context.l10n.finSaveConfirm,
              icon: Icons.check,
              expanded: true,
              onPressed: blocked ? null : () => _submit(confirm: true),
            ),
          ],
        ),
      ),
    );
  }
}
