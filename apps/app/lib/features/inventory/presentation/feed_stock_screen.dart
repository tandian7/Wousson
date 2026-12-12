import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/i18n/l10n.dart';
import '../../../shared/widgets/wousson_card.dart';
import '../../../shared/widgets/wousson_error_state.dart';
import '../../../shared/widgets/wousson_loader.dart';
import '../../farms/presentation/current_farm_guard.dart';
import '../../livestock/domain/farm_population.dart';
import '../../livestock/domain/livestock_category.dart';
import '../../livestock/presentation/livestock_providers.dart';
import '../domain/inventory.dart';
import 'inventory_providers.dart';
import 'stock_format.dart';

/// Stock d'aliment du responsable : ce qui reste, et combien de jours cela
/// tient, par catégorie nourrie (ADR-021, ADR-032).
///
/// Lecture seule. Entrer ou sortir de l'aliment reste l'affaire du bloc
/// Aliment et stocks, sur les écrans Aliment et Inventaire.
class FeedStockScreen extends StatelessWidget {
  const FeedStockScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return CurrentFarmGuard(
      builder: (context, farmId) => _FeedStockBody(farmId: farmId),
    );
  }
}

class _FeedStockBody extends ConsumerWidget {
  const _FeedStockBody({required this.farmId});

  final String farmId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final stock = ref.watch(feedStockProvider(farmId));
    final population = ref.watch(farmPopulationProvider(farmId)).value;

    return RefreshIndicator(
      onRefresh: () async {
        ref
          ..invalidate(feedStockProvider(farmId))
          ..invalidate(farmPopulationProvider(farmId));
        await ref.read(feedStockProvider(farmId).future);
      },
      child: ListView(
        padding: const EdgeInsets.all(WoussonSpacing.lg),
        children: <Widget>[
          stock.when(
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: WoussonSpacing.xl),
              child: WoussonLoader.inline(),
            ),
            error: (error, _) => WoussonErrorState(
              title: context.l10n.homeUnreadable,
              description: context.l10n.serverUnreachable,
              details: '$error',
              onRetry: () => ref.invalidate(feedStockProvider(farmId)),
            ),
            data: (lines) {
              if (lines.isEmpty) {
                return WoussonCard(
                  child: Text(
                    context.l10n.feedStockEmpty,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: WoussonColors.textMuted,
                    ),
                  ),
                );
              }

              return Column(
                children: <Widget>[
                  for (final line in lines) ...<Widget>[
                    _FeedLine(
                      name: line.item.name,
                      quantity: line.quantity,
                      unit: stockUnitLabel(line.item.unit, context.l10n),
                      fed: line.item.livestockCategory,
                      autonomy: _autonomy(line, population),
                      low: line.isBelowThreshold ?? false,
                    ),
                    const SizedBox(height: WoussonSpacing.md),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  /// `null` tant que l'effectif n'est pas lu : une autonomie calculée sur
  /// zéro bête serait fausse.
  ({int days, int animals})? _autonomy(
    StockLine line,
    FarmPopulation? population,
  ) {
    final fed = line.item.livestockCategory;
    if (population == null || fed == null) return null;
    final animals = population.countOf(fed);
    final days = line.autonomyInDays(animals);
    return days == null ? null : (days: days, animals: animals);
  }
}

class _FeedLine extends StatelessWidget {
  const _FeedLine({
    required this.name,
    required this.quantity,
    required this.unit,
    required this.fed,
    required this.autonomy,
    required this.low,
  });

  final String name;
  final double? quantity;
  final String unit;
  final LivestockCategory? fed;
  final ({int days, int animals})? autonomy;
  final bool low;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Même seuil que la fiche d'article : trois jours ou moins, en rouge.
    final urgent = low || (autonomy != null && autonomy!.days <= 3);

    return WoussonCard(
      emphasis: urgent
          ? WoussonCardEmphasis.alert
          : WoussonCardEmphasis.neutral,
      title: name,
      trailing: Text(
        quantity == null
            ? context.l10n.invNoEntryYet
            : '${formatStockAmount(quantity!)} $unit',
        style: theme.textTheme.titleMedium?.copyWith(
          color: urgent ? WoussonColors.redAccent : WoussonColors.bluePrimary,
        ),
      ),
      child: Text(
        autonomy == null
            ? context.l10n.feedStockNoRation
            : context.l10n.invAutonomy(
                autonomy!.days,
                fed!.countIn(autonomy!.animals, context.l10n),
              ),
        style: theme.textTheme.bodySmall?.copyWith(
          color: urgent ? WoussonColors.redAccent : WoussonColors.textMuted,
        ),
      ),
    );
  }
}
