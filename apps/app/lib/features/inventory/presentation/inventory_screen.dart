import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/errors/user_message.dart';
import '../../../core/permissions/permissions.dart';
import '../../../shared/widgets/wousson_badge.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_card.dart';
import '../../../shared/widgets/wousson_empty_state.dart';
import '../../../shared/widgets/wousson_error_state.dart';
import '../../../shared/widgets/wousson_loader.dart';
import '../../farms/presentation/current_farm_guard.dart';
import '../../livestock/presentation/livestock_providers.dart';
import '../domain/inventory.dart';
import 'inventory_providers.dart';
import 'movement_sheet.dart';

/// Stocks : articles, niveaux, mouvements.
///
/// LE NIVEAU N'EST PAS STOCKE. Il vient de la vue `inventory_levels`, somme
/// des mouvements -- meme regle que l'effectif du cheptel (ADR-003). Un
/// compteur derive au premier mouvement contre-passe.
///
/// UN MOUVEMENT NE SE MODIFIE PAS. `inventory_movements` n'a aucune policy
/// de mise a jour : corriger une erreur, c'est ecrire le mouvement
/// contraire. L'ecran propose donc « Annuler ce mouvement », qui cree une
/// contre-ecriture -- et non « Modifier », qui echouerait.
class InventoryScreen extends ConsumerWidget {
  const InventoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return CurrentFarmGuard(
      builder: (context, farmId) => _InventoryBody(farmId: farmId),
    );
  }
}

class _InventoryBody extends ConsumerStatefulWidget {
  const _InventoryBody({required this.farmId});

  final String farmId;

  @override
  ConsumerState<_InventoryBody> createState() => _InventoryBodyState();
}

class _InventoryBodyState extends ConsumerState<_InventoryBody> {
  @override
  Widget build(BuildContext context) {
    final farmId = widget.farmId;
    final stock = ref.watch(stockProvider(farmId));
    final movements = ref.watch(movementsProvider(farmId));
    final population = ref.watch(farmPopulationProvider(farmId)).value;
    final canWrite = ref.watch(accessProvider).can(Permissions.inventoryCreate);

    return Scaffold(
      body: stock.when(
        loading: () => const WoussonLoader(message: 'Chargement des stocks'),
        error: (error, _) => WoussonErrorState(
          title: 'Stocks indisponibles',
          description:
              'Le stock n a pas pu etre lu. Verifiez votre connexion, puis '
              'reessayez.',
          details: '$error',
          onRetry: () => ref.invalidate(stockProvider(farmId)),
        ),
        data: (lines) {
          if (lines.isEmpty) {
            return WoussonEmptyState(
              icon: Icons.inventory_2_outlined,
              title: 'Aucun article',
              description:
                  'Declarez ce que la ferme tient en stock : aliment, '
                  'produits veterinaires, emballages.',
              actionLabel: canWrite ? 'Creer un article' : null,
              onAction: canWrite ? () => _newItem(context, farmId) : null,
            );
          }

          return RefreshIndicator(
            onRefresh: () async {
              ref
                ..invalidate(stockProvider(farmId))
                ..invalidate(movementsProvider(farmId));
              await ref.read(stockProvider(farmId).future);
            },
            child: ListView(
              padding: const EdgeInsets.all(WoussonSpacing.lg),
              children: <Widget>[
                for (final line in lines)
                  _StockCard(
                    line: line,
                    hensPresent: population?.currentCount ?? 0,
                    farmId: farmId,
                    canWrite: canWrite,
                  ),
                const SizedBox(height: WoussonSpacing.xl),
                _MovementHistory(movements: movements, farmId: farmId),
              ],
            ),
          );
        },
      ),
      floatingActionButton: canWrite
          ? FloatingActionButton.extended(
              onPressed: () => _newItem(context, farmId),
              icon: const Icon(Icons.add),
              label: const Text('Article'),
            )
          : null,
    );
  }

  void _newItem(BuildContext context, String farmId) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => NewItemSheet(farmId: farmId),
    );
  }
}

class _StockCard extends StatelessWidget {
  const _StockCard({
    required this.line,
    required this.hensPresent,
    required this.farmId,
    required this.canWrite,
  });

  final StockLine line;
  final int hensPresent;
  final String farmId;
  final bool canWrite;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final quantity = line.quantity;
    final low = line.isBelowThreshold ?? false;
    final autonomy = line.autonomyInDays(hensPresent);

    return Padding(
      padding: const EdgeInsets.only(bottom: WoussonSpacing.sm),
      child: WoussonCard(
        title: line.item.name,
        subtitle: line.item.category.label,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                // Un stock pas encore lu n'est pas un stock vide.
                Text(
                  quantity == null ? '—' : quantity.toStringAsFixed(0),
                  style: theme.textTheme.headlineMedium?.copyWith(
                    color: low
                        ? WoussonColors.redAccent
                        : WoussonColors.bluePrimary,
                  ),
                ),
                const SizedBox(width: WoussonSpacing.xs),
                Padding(
                  padding: const EdgeInsets.only(bottom: WoussonSpacing.xs),
                  child: Text(
                    line.item.unit,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: WoussonColors.blueLight,
                    ),
                  ),
                ),
                const Spacer(),
                if (low)
                  const WoussonBadge(
                    label: 'Sous le seuil',
                    tone: WoussonBadgeTone.critical,
                  ),
              ],
            ),
            if (autonomy != null) ...<Widget>[
              const SizedBox(height: WoussonSpacing.xs),
              Text(
                'Environ $autonomy jours d autonomie pour $hensPresent poules',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: autonomy <= 3
                      ? WoussonColors.redAccent
                      : WoussonColors.blueLight,
                ),
              ),
            ],
            if (canWrite) ...<Widget>[
              const SizedBox(height: WoussonSpacing.md),
              Row(
                children: <Widget>[
                  Expanded(
                    child: WoussonButton.secondary(
                      label: 'Entree',
                      icon: Icons.arrow_downward,
                      onPressed: () => _move(context, entry: true),
                    ),
                  ),
                  const SizedBox(width: WoussonSpacing.sm),
                  Expanded(
                    child: WoussonButton.secondary(
                      label: 'Sortie',
                      icon: Icons.arrow_upward,
                      onPressed: () => _move(context, entry: false),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _move(BuildContext context, {required bool entry}) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) =>
          MovementSheet(farmId: farmId, item: line.item, entry: entry),
    );
  }
}

/// Historique des mouvements, avec la contre-passation.
class _MovementHistory extends ConsumerWidget {
  const _MovementHistory({required this.movements, required this.farmId});

  final AsyncValue<List<InventoryMovement>> movements;
  final String farmId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final list = movements.value ?? const <InventoryMovement>[];
    if (list.isEmpty) return const SizedBox.shrink();

    final canWrite = ref.watch(accessProvider).can(Permissions.inventoryCreate);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'MOUVEMENTS',
          style: theme.textTheme.labelSmall?.copyWith(
            color: WoussonColors.blueLight,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: WoussonSpacing.sm),
        for (final movement in list)
          _MovementRow(movement: movement, farmId: farmId, canWrite: canWrite),
      ],
    );
  }
}

class _MovementRow extends ConsumerStatefulWidget {
  const _MovementRow({
    required this.movement,
    required this.farmId,
    required this.canWrite,
  });

  final InventoryMovement movement;
  final String farmId;
  final bool canWrite;

  @override
  ConsumerState<_MovementRow> createState() => _MovementRowState();
}

class _MovementRowState extends ConsumerState<_MovementRow> {
  bool _busy = false;

  Future<void> _reverse() async {
    setState(() => _busy = true);
    try {
      await ref
          .read(inventoryRepositoryProvider)
          .reverse(widget.movement, reason: 'Annulation par le gestionnaire');

      ref
        ..invalidate(stockProvider(widget.farmId))
        ..invalidate(feedStockProvider(widget.farmId))
        ..invalidate(movementsProvider(widget.farmId));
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

    return Padding(
      padding: const EdgeInsets.only(bottom: WoussonSpacing.xs),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 64,
            child: Text(
              '${m.occurredOn.day.toString().padLeft(2, '0')}/'
              '${m.occurredOn.month.toString().padLeft(2, '0')}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: WoussonColors.blueLight,
              ),
            ),
          ),
          Expanded(
            child: Text(
              m.isReversal ? '${m.type.label} (annulation)' : m.type.label,
              style: theme.textTheme.bodyMedium,
            ),
          ),
          Text(
            '${m.type.isEntry ? '+' : '−'}${m.quantity.toStringAsFixed(0)}',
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
            ),
        ],
      ),
    );
  }
}
