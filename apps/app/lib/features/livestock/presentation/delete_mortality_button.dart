import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../core/errors/user_message.dart';
import '../../../core/i18n/l10n.dart';
import '../../../core/permissions/permissions.dart';
import '../../../shared/utils/french_number.dart';
import '../../finance/domain/period_closure.dart' show formatLongDate;
import '../../finance/presentation/finance_providers.dart'
    show closureCalendarProvider;
import '../../insights/presentation/insights_providers.dart';
import '../domain/livestock_event.dart';
import 'livestock_providers.dart';

/// Efface une mortalite mal saisie, apres confirmation (ADR-028).
///
/// ABSENT d'un mois clos et sans le droit : le serveur refuserait.
class DeleteMortalityButton extends ConsumerStatefulWidget {
  const DeleteMortalityButton({
    required this.event,
    required this.farmId,
    super.key,
  });

  final LivestockEvent event;
  final String farmId;

  @override
  ConsumerState<DeleteMortalityButton> createState() =>
      _DeleteMortalityButtonState();
}

class _DeleteMortalityButtonState extends ConsumerState<DeleteMortalityButton> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final allowed = ref
        .watch(accessProvider)
        .can(Permissions.livestockMortalityDelete);
    final closed = ref
        .watch(closureCalendarProvider(widget.farmId))
        .isClosed(widget.event.occurredOn);
    if (!allowed || closed) return const SizedBox.shrink();

    return IconButton(
      tooltip: context.l10n.entryDelete,
      visualDensity: VisualDensity.compact,
      icon: _busy
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(
              Icons.delete_outline,
              size: 20,
              color: WoussonColors.redAccent,
            ),
      onPressed: _busy ? null : _confirm,
    );
  }

  Future<void> _confirm() async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          l10n.lsMortalityDeleteQuestion(
            formatLongDate(widget.event.occurredOn),
            formatInteger(widget.event.quantity),
          ),
        ),
        content: Text(l10n.entryDeleteIrreversible),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.commonNo),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.entryDelete),
          ),
        ],
      ),
    );
    if (confirmed ?? false) await _delete();
  }

  Future<void> _delete() async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);

    try {
      await ref.read(livestockRepositoryProvider).deleteMortality(widget.event);
      ref
        ..invalidate(livestockEventsProvider(widget.farmId))
        ..invalidate(farmPopulationProvider(widget.farmId))
        ..invalidate(livestockMetricsProvider)
        ..invalidate(productionMetricsProvider);
      messenger.showSnackBar(SnackBar(content: Text(l10n.lsMortalityDeleted)));
    } on Object catch (error) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            describeFailure(
              error,
              action: l10n.lsMortalityDeleteFailedAction,
            ).message,
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}
