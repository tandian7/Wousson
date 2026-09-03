import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/errors/user_message.dart';
import '../domain/inventory.dart';
import 'inventory_providers.dart';
import 'stock_format.dart';

/// Une ligne d'historique : date, nature, quantite signee, annulation.
///
/// UN MOUVEMENT NE SE MODIFIE PAS. `inventory_movements` n'a aucune policy
/// de mise a jour : corriger une erreur, c'est ecrire le mouvement
/// contraire. D'ou « Annuler ce mouvement », qui cree une contre-ecriture,
/// et non « Modifier », qui echouerait.
class MovementLine extends ConsumerStatefulWidget {
  const MovementLine({
    required this.movement,
    required this.farmId,
    required this.canWrite,
    required this.unit,
    this.itemName,
    super.key,
  });

  final InventoryMovement movement;
  final String farmId;
  final bool canWrite;

  /// Unite de l'article. Un mouvement affiche sans elle se lit au hasard :
  /// cinquante kilos ou cinquante sacs ne se corrigent pas pareil.
  final String? unit;

  /// Nom de l'article. Null dans le detail d'un article, ou il serait
  /// repete a chaque ligne sous son propre titre.
  final String? itemName;

  @override
  ConsumerState<MovementLine> createState() => _MovementLineState();
}

class _MovementLineState extends ConsumerState<MovementLine> {
  bool _busy = false;

  Future<void> _reverse() async {
    setState(() => _busy = true);
    try {
      await ref
          .read(inventoryRepositoryProvider)
          .reverse(widget.movement, reason: 'Annulation par le gestionnaire');

      final farmId = widget.farmId;
      ref
        ..invalidate(stockProvider(farmId))
        ..invalidate(feedStockProvider(farmId))
        ..invalidate(movementsProvider(farmId))
        ..invalidate(
          itemMovementsProvider((
            farmId: farmId,
            itemId: widget.movement.itemId,
          )),
        );
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            describeFailure(error, action: 'L annulation a echoue.').message,
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmReverse() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Annuler ce mouvement ?'),
        content: const Text(
          'Le mouvement reste dans l historique. Un mouvement inverse sera '
          'ecrit a la date du jour pour le compenser : c est ainsi qu une '
          'correction reste tracable.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Non'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Annuler le mouvement'),
          ),
        ],
      ),
    );

    if (confirmed ?? false) await _reverse();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final m = widget.movement;

    final label = m.isReversal ? '${m.type.label} (annulation)' : m.type.label;
    final unit = widget.unit;
    final quantity =
        '${m.type.isEntry ? '+' : '−'}${formatStockAmount(m.quantity)}'
        '${unit == null ? '' : ' ${stockUnitLabel(unit)}'}';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: WoussonSpacing.xs),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: _dateWidth,
            child: Text(
              formatShortDate(m.occurredOn),
              style: theme.textTheme.bodySmall?.copyWith(
                color: WoussonColors.blueLight,
              ),
            ),
          ),
          Expanded(
            child: Text(
              widget.itemName == null ? label : '${widget.itemName} — $label',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium,
            ),
          ),
          const SizedBox(width: WoussonSpacing.sm),
          Text(
            quantity,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: m.type.isEntry
                  ? WoussonColors.bluePrimary
                  : WoussonColors.redAccent,
            ),
          ),
          // Une annulation ne s'annule pas : on s'arreterait a une chaine de
          // contre-ecritures dont personne ne lit plus le sens.
          if (widget.canWrite && !m.isReversal)
            IconButton(
              icon: _busy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.undo, size: 18),
              color: WoussonColors.blueLight,
              tooltip: 'Annuler ce mouvement',
              onPressed: _busy ? null : _confirmReverse,
            )
          else
            const SizedBox(width: WoussonTheme.minimumTouchTarget),
        ],
      ),
    );
  }
}

const double _dateWidth = 48;
