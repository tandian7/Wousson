import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/errors/user_message.dart';
import '../../../core/i18n/l10n.dart';
import '../../../core/permissions/permissions.dart';
import '../../../shared/utils/french_number.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_counter.dart';
import '../../../shared/widgets/wousson_date_field.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../../../shared/widgets/wousson_text_field.dart';
import '../../finance/domain/period_closure.dart' show formatLongDate;
import '../../finance/presentation/finance_providers.dart'
    show closureCalendarProvider;
import '../../insights/presentation/insights_providers.dart';
import '../domain/livestock_event.dart';
import 'livestock_providers.dart';

enum _ArrivalAction { edit, cancel, delete }

/// Modifier, annuler ou supprimer un arrivage (ADR-037).
///
/// ABSENT d'un mois clos, d'une ligne annulee et sans le droit : le
/// serveur refuserait. La mise en place se modifie seulement.
class ArrivalActions extends ConsumerStatefulWidget {
  const ArrivalActions({
    required this.event,
    required this.farmId,
    this.onChanged,
    super.key,
  });

  final LivestockEvent event;
  final String farmId;

  /// Appele une fois l'arrivage modifie, annule ou supprime : l'ecran
  /// retire ce qu'il disait de la saisie precedente.
  final VoidCallback? onChanged;

  @override
  ConsumerState<ArrivalActions> createState() => _ArrivalActionsState();
}

class _ArrivalActionsState extends ConsumerState<ArrivalActions> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final event = widget.event;
    final allowed = ref
        .watch(accessProvider)
        .can(Permissions.livestockMovementCreate);
    final closed = ref
        .watch(closureCalendarProvider(widget.farmId))
        .isClosed(event.occurredOn);
    if (!allowed ||
        closed ||
        event.type != LivestockEventType.arrival ||
        event.isCancelled) {
      return const SizedBox.shrink();
    }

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

    final l = context.l10n;
    return PopupMenuButton<_ArrivalAction>(
      tooltip: l.lsArrivalActions,
      icon: const Icon(Icons.more_vert, size: 20),
      onSelected: _run,
      itemBuilder: (_) => <PopupMenuEntry<_ArrivalAction>>[
        PopupMenuItem(value: _ArrivalAction.edit, child: Text(l.lsArrivalEdit)),
        if (!event.isInitial) ...<PopupMenuEntry<_ArrivalAction>>[
          PopupMenuItem(
            value: _ArrivalAction.cancel,
            child: Text(l.lsArrivalCancel),
          ),
          PopupMenuItem(
            value: _ArrivalAction.delete,
            child: Text(
              l.entryDelete,
              style: const TextStyle(color: WoussonColors.redAccent),
            ),
          ),
        ],
      ],
    );
  }

  Future<void> _run(_ArrivalAction action) async {
    final l = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final event = widget.event;
    final date = formatLongDate(event.occurredOn);
    final count = formatInteger(event.quantity);
    final repository = ref.read(livestockRepositoryProvider);

    switch (action) {
      case _ArrivalAction.edit:
        final saved = await showModalBottomSheet<bool>(
          context: context,
          isScrollControlled: true,
          builder: (_) => ArrivalEditSheet(event: event, farmId: widget.farmId),
        );
        if (saved ?? false) {
          widget.onChanged?.call();
          messenger.showSnackBar(SnackBar(content: Text(l.lsArrivalUpdated)));
        }
      case _ArrivalAction.cancel:
        if (await _confirm(
          title: l.lsArrivalCancelQuestion(date, count),
          body: l.lsArrivalCancelExplanation,
          confirm: l.lsArrivalCancelConfirm,
        )) {
          await _perform(
            () => repository.cancelArrival(event),
            l.lsArrivalCancelDone,
          );
        }
      case _ArrivalAction.delete:
        if (await _confirm(
          title: l.lsArrivalDeleteQuestion(date, count),
          body: l.lsArrivalDeleteExplanation,
          confirm: l.entryDelete,
        )) {
          await _perform(
            () => repository.deleteArrival(event),
            l.lsArrivalDeleted,
          );
        }
    }
  }

  Future<bool> _confirm({
    required String title,
    required String body,
    required String confirm,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(context.l10n.commonNo),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(confirm),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  Future<void> _perform(Future<void> Function() call, String done) async {
    final l = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);

    try {
      await call();
      invalidateLivestock(ref, widget.farmId);
      widget.onChanged?.call();
      messenger.showSnackBar(SnackBar(content: Text(done)));
    } on Object catch (error) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            describeFailure(error, action: l.lsArrivalFailedAction).message,
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}

/// Tout ce qui lit l'effectif de la ferme.
void invalidateLivestock(WidgetRef ref, String farmId) {
  ref
    ..invalidate(livestockEventsProvider(farmId))
    ..invalidate(farmPopulationProvider(farmId))
    ..invalidate(livestockMetricsProvider)
    ..invalidate(productionMetricsProvider);
}

/// Nombre, date, eclosion et note d'un arrivage. Rend `true` une fois
/// enregistre.
class ArrivalEditSheet extends ConsumerStatefulWidget {
  const ArrivalEditSheet({
    required this.event,
    required this.farmId,
    super.key,
  });

  final LivestockEvent event;
  final String farmId;

  @override
  ConsumerState<ArrivalEditSheet> createState() => _ArrivalEditSheetState();
}

class _ArrivalEditSheetState extends ConsumerState<ArrivalEditSheet> {
  late int _quantity = widget.event.quantity;
  late DateTime _occurredOn = widget.event.occurredOn;
  late DateTime? _hatchDate = widget.event.hatchDate;
  late final _notesController = TextEditingController(
    text: widget.event.notes ?? '',
  );

  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final notes = _notesController.text.trim();
      await ref
          .read(livestockRepositoryProvider)
          .correctArrival(
            event: widget.event,
            quantity: _quantity,
            occurredOn: _occurredOn,
            hatchDate: _hatchDate,
            notes: notes.isEmpty ? null : notes,
          );
      invalidateLivestock(ref, widget.farmId);

      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = describeFailure(
          error,
          action: context.l10n.lsArrivalFailedAction,
        ).message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l = context.l10n;
    final event = widget.event;
    final hatch = _hatchDate;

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
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(l.lsArrivalEditTitle, style: theme.textTheme.titleMedium),
            const SizedBox(height: WoussonSpacing.xs),
            Text(
              l.lsArrivalEditHint,
              style: theme.textTheme.bodySmall?.copyWith(
                color: WoussonColors.textMuted,
              ),
            ),
            const SizedBox(height: WoussonSpacing.lg),

            WoussonCounter(
              label: l.lsNumberOf(event.category.manyIn(l)),
              value: _quantity,
              minimum: 1,
              maximum: 99999,
              step: 10,
              enabled: !_submitting,
              onChanged: (value) => setState(() => _quantity = value),
            ),
            const SizedBox(height: WoussonSpacing.md),

            WoussonDateField(
              label: event.isInitial ? l.lsPlacementDate : l.lsArrivalDate,
              value: _occurredOn,
              enabled: !_submitting,
              onPicked: (day) => setState(() => _occurredOn = day),
            ),
            if (hatch != null)
              WoussonDateField(
                label: l.lsHatchDate,
                value: hatch,
                enabled: !_submitting,
                onPicked: (day) => setState(() => _hatchDate = day),
              ),

            const SizedBox(height: WoussonSpacing.md),
            WoussonTextField(
              label: l.lsNote,
              controller: _notesController,
              enabled: !_submitting,
            ),

            if (_error != null) ...<Widget>[
              const SizedBox(height: WoussonSpacing.md),
              WoussonNotification.error(
                message: _error!,
                onDismiss: () => setState(() => _error = null),
              ),
            ],

            const SizedBox(height: WoussonSpacing.xl),
            WoussonButton.primary(
              label: l.commonSave,
              expanded: true,
              loading: _submitting,
              onPressed: _submitting ? null : _submit,
            ),
          ],
        ),
      ),
    );
  }
}
