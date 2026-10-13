import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/errors/user_message.dart';
import '../../../core/i18n/l10n.dart';
import '../../../core/permissions/permissions.dart';
import '../../../shared/utils/french_number.dart';
import '../../../shared/widgets/wousson_badge.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../../../shared/widgets/wousson_text_field.dart';
import '../../documents/domain/business_document.dart';
import '../../documents/domain/document_assembly.dart';
import '../../documents/presentation/document_action.dart';
import '../../insights/presentation/metric_widgets.dart' show formatAmount;
import '../domain/inventory.dart';
import 'inventory_providers.dart';
import 'stock_format.dart';

/// Detail d'un mouvement : tout ce qu'il porte, ce qui l'a corrige ou
/// annule, et l'achat d'ou il vient (ADR-036).
///
/// LES MONTANTS SE LISENT ICI, ILS NE S'ECRIVENT PAS. Depenses reste la
/// source comptable : une entree venue d'un achat se corrige la-bas.
class MovementDetailSheet extends ConsumerWidget {
  const MovementDetailSheet({
    required this.farmId,
    required this.movement,
    required this.item,
    this.authorName,
    super.key,
  });

  final String farmId;
  final InventoryMovement movement;
  final InventoryItem? item;
  final String? authorName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final m = movement;
    final access = ref.watch(accessProvider);
    final canAdjust = access.can(Permissions.inventoryUpdate);
    final unit = item == null ? '' : stockUnitLabel(item!.unit, l);
    final originalId = m.correctsMovementId ?? m.reversesMovementId ?? m.id;
    final related = ref.watch(relatedMovementsProvider(originalId));

    // Le statut le plus recent : celui que la lecture des liens rapporte.
    final current = related.value?.where((r) => r.id == m.id).firstOrNull ?? m;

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
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    l.stkDetailTitle,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                MovementStatusBadge(status: current.status),
              ],
            ),
            const SizedBox(height: WoussonSpacing.md),
            _Field(l.invArticle, item?.name ?? l.invUnknown),
            _Field(l.stkDirection, m.type.isEntry ? l.stkEntry : l.stkExit),
            _Field(l.invReason, _reasonLabel(m, l)),
            _Field(
              l.invColQuantity,
              '${m.type.isEntry ? '+' : '−'}${formatStockAmount(m.quantity)} $unit',
            ),
            if (m.destination case final destination?)
              _Field(l.stkDestination, destination.labelIn(l)),
            _Field(l.stkOccurredOn, formatStockDate(m.occurredOn)),
            if (m.createdAt case final createdAt?)
              _Field(l.stkRecordedAt, formatStockDateTime(createdAt)),
            _Field(
              l.stkOrigin,
              m.fromExpense ? l.stkOriginExpense : l.stkOriginManual,
            ),
            _Field(
              l.stkAuthor,
              authorName ??
                  switch (m.createdBy) {
                    final id? =>
                      ref.watch(movementAuthorProvider(id)).value ??
                          l.invUnknown,
                    null => l.invUnknown,
                  },
            ),
            if (m.unitCost case final cost?)
              _Field(
                l.stkUnitCost,
                l.stkPerUnit(
                  '${formatQuantity(cost)} ${m.currency ?? ''}'.trim(),
                  unit,
                ),
              ),
            if (m.notes case final notes? when notes.trim().isNotEmpty)
              _Field(l.stkNote, notes),
            if (m.voucherNumber case final voucher?)
              _Field(l.stkVoucher, voucher),

            if (m.purchase case final purchase?) ...<Widget>[
              const SizedBox(height: WoussonSpacing.md),
              _PurchaseBlock(purchase: purchase, unit: unit),
            ],

            const SizedBox(height: WoussonSpacing.md),
            Text(l.stkLinked, style: theme.textTheme.titleSmall),
            const SizedBox(height: WoussonSpacing.xs),
            related.when(
              loading: () => const LinearProgressIndicator(),
              error: (_, _) => Text(l.invHistoryUnreadable),
              data: (list) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  for (final r in list)
                    _RelatedLine(
                      movement: r,
                      unit: unit,
                      current: r.id == m.id,
                      originalId: originalId,
                    ),
                ],
              ),
            ),

            if (m.fromExpense) ...<Widget>[
              const SizedBox(height: WoussonSpacing.md),
              WoussonNotification(message: l.stkFromExpenseHint),
            ],

            const SizedBox(height: WoussonSpacing.lg),
            Wrap(
              spacing: WoussonSpacing.sm,
              runSpacing: WoussonSpacing.sm,
              alignment: WrapAlignment.end,
              children: <Widget>[
                if (item != null &&
                    m.voucherNumber != null &&
                    access.can(Permissions.inventoryCreate))
                  DocumentAction(
                    farmId: farmId,
                    kind: m.type.isEntry
                        ? DocumentKind.entryVoucher
                        : DocumentKind.exitVoucher,
                    compose: (issuer, farmName) => voucherFor(
                      movement: m,
                      item: item!,
                      issuer: issuer,
                      farmName: farmName,
                    ),
                  ),
                if (m.purchase != null && access.can(Permissions.financeRead))
                  WoussonButton.secondary(
                    label: l.stkSeeExpense,
                    onPressed: () {
                      Navigator.of(context).pop();
                      context.go('/expenses');
                    },
                  ),
                if (canAdjust &&
                    current.isAdjustable &&
                    item != null) ...<Widget>[
                  WoussonButton.secondary(
                    label: l.stkCorrect,
                    onPressed: () => _correct(context, current, item!),
                  ),
                  WoussonButton.secondary(
                    label: l.stkCancel,
                    onPressed: () => _cancel(context, current),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _correct(
    BuildContext context,
    InventoryMovement original,
    InventoryItem item,
  ) async {
    final done = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => AdjustMovementSheet(
        farmId: farmId,
        original: original,
        item: item,
        cancel: false,
      ),
    );
    if ((done ?? false) && context.mounted) Navigator.of(context).pop();
  }

  Future<void> _cancel(BuildContext context, InventoryMovement original) async {
    final done = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => AdjustMovementSheet(
        farmId: farmId,
        original: original,
        item: item,
        cancel: true,
      ),
    );
    if ((done ?? false) && context.mounted) Navigator.of(context).pop();
  }
}

String _reasonLabel(InventoryMovement m, AppLocalizations l) {
  final reason = m.reasonIn(l);
  if (m.isReversal) return l.stkCancellationOf(reason);
  if (m.isCorrection) return l.stkCorrectionOf(reason);
  if (m.fromExpense) return l.stkPurchaseFromExpense;
  return reason;
}

/// Le libelle d'une ligne d'historique : motif, et ce qu'elle corrige.
String movementLabel(InventoryMovement m, AppLocalizations l) =>
    _reasonLabel(m, l);

class MovementStatusBadge extends StatelessWidget {
  const MovementStatusBadge({required this.status, super.key});

  final MovementStatus status;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return switch (status) {
      MovementStatus.normal => const SizedBox.shrink(),
      MovementStatus.corrected => WoussonBadge(
        label: l.stkStatusCorrected,
        tone: WoussonBadgeTone.pending,
      ),
      MovementStatus.cancelled => WoussonBadge(
        label: l.stkStatusCancelled,
        tone: WoussonBadgeTone.critical,
      ),
    };
  }
}

class _Field extends StatelessWidget {
  const _Field(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: WoussonSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 140,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: WoussonColors.textMuted,
              ),
            ),
          ),
          Expanded(child: Text(value, style: theme.textTheme.bodyMedium)),
        ],
      ),
    );
  }
}

class _PurchaseBlock extends StatelessWidget {
  const _PurchaseBlock({required this.purchase, required this.unit});

  final LinkedPurchase purchase;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final p = purchase;
    final packaging = switch ((p.packageContainer, p.packageSize)) {
      (final container?, final size?) => l.stkPackagingContainer(
        formatQuantity(p.packageCount),
        container == PackageContainer.bag ? l.stkBags : l.stkCans,
        formatQuantity(size),
        p.packageUnit,
      ),
      _ => '${formatQuantity(p.packageCount)} ${p.packageUnit}',
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          l.stkLinkedPurchase,
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: WoussonSpacing.xs),
        if (p.supplier case final supplier? when supplier.trim().isNotEmpty)
          _Field(l.finExpSupplier, supplier),
        _Field(l.stkTotalAmount, formatAmount(p.amount, p.currency)),
        _Field(
          l.stkUnitCost,
          l.stkPerUnit('${formatQuantity(p.unitCost)} ${p.currency}', unit),
        ),
        _Field(l.stkPackaging, packaging),
        _Field(l.stkReceived, '${formatQuantity(p.receivedQuantity)} $unit'),
        if (p.cancelled) _Field(l.stkStatus, l.stkExpenseCancelled),
      ],
    );
  }
}

class _RelatedLine extends StatelessWidget {
  const _RelatedLine({
    required this.movement,
    required this.unit,
    required this.current,
    required this.originalId,
  });

  final InventoryMovement movement;
  final String unit;
  final bool current;
  final String originalId;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final m = movement;
    final when = m.createdAt == null
        ? formatStockDate(m.occurredOn)
        : formatStockDateTime(m.createdAt!);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: WoussonSpacing.xs),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 120,
            child: Text(
              when,
              style: theme.textTheme.bodySmall?.copyWith(
                color: WoussonColors.textMuted,
              ),
            ),
          ),
          Expanded(
            child: Text(
              m.id == originalId ? l.stkOriginal : _reasonLabel(m, l),
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: current ? FontWeight.w600 : null,
              ),
            ),
          ),
          Text(
            '${m.type.isEntry ? '+' : '−'}${formatStockAmount(m.quantity)} $unit',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: m.type.isEntry
                  ? WoussonColors.bluePrimary
                  : WoussonColors.redAccent,
            ),
          ),
        ],
      ),
    );
  }
}

/// Corriger la quantite d'un mouvement, ou l'annuler. Une justification
/// dans les deux cas : la base la refuse sinon.
class AdjustMovementSheet extends ConsumerStatefulWidget {
  const AdjustMovementSheet({
    required this.farmId,
    required this.original,
    required this.item,
    required this.cancel,
    super.key,
  });

  final String farmId;
  final InventoryMovement original;
  final InventoryItem? item;

  /// `true` : annuler. `false` : corriger la quantite.
  final bool cancel;

  @override
  ConsumerState<AdjustMovementSheet> createState() =>
      _AdjustMovementSheetState();
}

class _AdjustMovementSheetState extends ConsumerState<AdjustMovementSheet> {
  final _quantityController = TextEditingController();
  final _reasonController = TextEditingController();

  /// Le meme d'un essai a l'autre : un double appui ne corrige pas deux fois.
  late final String _operationId = ref
      .read(inventoryRepositoryProvider)
      .newOperationId();

  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _quantityController.dispose();
    _reasonController.dispose();
    super.dispose();
  }

  double? get _quantity => double.tryParse(
    _quantityController.text.trim().replaceAll(' ', '').replaceAll(',', '.'),
  );

  String get _reason => _reasonController.text.trim();

  bool get _ready =>
      !_submitting &&
      _reason.isNotEmpty &&
      (widget.cancel || (_quantity ?? 0) > 0);

  Future<void> _submit() async {
    setState(() {
      _submitting = true;
      _error = null;
    });

    final repository = ref.read(inventoryRepositoryProvider);
    try {
      if (widget.cancel) {
        await repository.cancelMovement(
          widget.original,
          reason: _reason,
          operationId: _operationId,
        );
      } else {
        await repository.correctMovement(
          widget.original,
          quantity: _quantity!,
          reason: _reason,
          operationId: _operationId,
        );
      }
      invalidateStock(ref, widget.farmId);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = describeFailure(
          error,
          action: widget.cancel
              ? context.l10n.stkCancelFailedAction
              : context.l10n.stkCorrectFailedAction,
        ).message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final unit = widget.item == null
        ? ''
        : stockUnitLabel(widget.item!.unit, l);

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
              widget.cancel ? l.stkCancelTitle : l.stkCorrectTitle,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: WoussonSpacing.sm),
            Text(
              widget.cancel ? l.stkCancelExplanation : l.stkCorrectExplanation,
              style: theme.textTheme.bodySmall?.copyWith(
                color: WoussonColors.textMuted,
              ),
            ),
            const SizedBox(height: WoussonSpacing.lg),
            if (!widget.cancel) ...<Widget>[
              WoussonTextField.number(
                label: l.stkRealQuantity(unit),
                controller: _quantityController,
                decimal: true,
                enabled: !_submitting,
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: WoussonSpacing.md),
            ],
            WoussonTextField(
              label: l.stkJustification,
              helper: l.stkJustificationRequired,
              controller: _reasonController,
              maxLines: 2,
              enabled: !_submitting,
              onChanged: (_) => setState(() {}),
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
              label: widget.cancel ? l.stkCancel : l.stkCorrect,
              icon: Icons.check,
              expanded: true,
              loading: _submitting,
              onPressed: _ready ? _submit : null,
            ),
          ],
        ),
      ),
    );
  }
}

/// Ouvre le detail d'un mouvement.
void showMovementDetailSheet(
  BuildContext context, {
  required String farmId,
  required InventoryMovement movement,
  required InventoryItem? item,
  String? authorName,
}) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.9,
        ),
        child: MovementDetailSheet(
          farmId: farmId,
          movement: movement,
          item: item,
          authorName: authorName,
        ),
      ),
    ),
  );
}
