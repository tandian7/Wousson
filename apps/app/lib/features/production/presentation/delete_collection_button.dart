import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../core/errors/user_message.dart';
import '../../../core/i18n/l10n.dart';
import '../../../core/permissions/permissions.dart';
import '../../finance/domain/period_closure.dart' show formatLongDate;
import '../../finance/presentation/finance_providers.dart'
    show closureCalendarProvider;
import '../../insights/presentation/insights_providers.dart';
import '../domain/egg_collection.dart';
import 'collection_providers.dart';

/// Efface une collecte mal saisie, apres confirmation (ADR-028).
///
/// ABSENT d'un mois clos et sans le droit : le serveur refuserait. La
/// ligne reste affichee tant que le serveur n'a pas repondu ; si le reseau
/// tombe, le message dit que rien n'a ete efface.
class DeleteCollectionButton extends ConsumerStatefulWidget {
  const DeleteCollectionButton({
    required this.collection,
    required this.farmId,
    super.key,
  });

  final EggCollection collection;
  final String farmId;

  @override
  ConsumerState<DeleteCollectionButton> createState() =>
      _DeleteCollectionButtonState();
}

class _DeleteCollectionButtonState
    extends ConsumerState<DeleteCollectionButton> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final allowed = ref.watch(accessProvider).can(Permissions.productionDelete);
    final closed = ref
        .watch(closureCalendarProvider(widget.farmId))
        .isClosed(widget.collection.collectionDate);
    if (!allowed || closed) return const SizedBox.shrink();

    return IconButton(
      tooltip: context.l10n.entryDelete,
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
          l10n.prodDeleteQuestion(
            formatLongDate(widget.collection.collectionDate),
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
      await ref.read(collectionsRepositoryProvider).delete(widget.collection);
      ref
        ..invalidate(monthlyCollectionsProvider)
        ..invalidate(recentCollectionsProvider(widget.farmId))
        ..invalidate(todayCollectionProvider(widget.farmId))
        ..invalidate(productionMetricsProvider)
        ..invalidate(productionCostProvider);
      messenger.showSnackBar(SnackBar(content: Text(l10n.prodDeleted)));
    } on Object catch (error) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            describeFailure(error, action: l10n.prodDeleteFailedAction).message,
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}
