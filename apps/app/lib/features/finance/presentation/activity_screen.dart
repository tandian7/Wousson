import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../shared/widgets/wousson_card.dart';
import '../../../shared/widgets/wousson_loader.dart';
import '../../farms/presentation/current_farm_guard.dart';
import '../../insights/presentation/metric_widgets.dart' show formatAmount;
import '../../inventory/domain/inventory.dart';
import '../../inventory/presentation/inventory_providers.dart';
import '../../livestock/presentation/livestock_providers.dart';
import '../../production/domain/egg_collection.dart';
import '../../production/presentation/collection_providers.dart';
import '../domain/finance.dart';
import 'finance_providers.dart';

/// Activite du jour : ce qui appelle une action maintenant.
///
/// CE N'EST PAS UN TABLEAU DE BORD. L'Accueil du responsable montre des
/// tendances sur une periode ; cet ecran-ci ne montre que ce qui cloche
/// aujourd'hui : la collecte manquante, le stock sous le seuil, la creance
/// qui traine. Confondre les deux donnerait deux ecrans qui se ressemblent
/// et dont aucun ne sert.
///
/// UNE ALERTE ABSENTE N'EST PAS UNE ALERTE A ZERO. Tant qu'une lecture n'a
/// pas abouti, la section correspondante ne dit rien -- plutot que d'annoncer
/// « tout va bien » sur la foi d'une requete qui a echoue.
class ActivityScreen extends ConsumerWidget {
  const ActivityScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return CurrentFarmGuard(
      builder: (context, farmId) => _ActivityBody(farmId: farmId),
    );
  }
}

class _ActivityBody extends ConsumerWidget {
  const _ActivityBody({required this.farmId});

  final String farmId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayCollectionProvider(farmId));
    final stock = ref.watch(stockProvider(farmId));
    final receivables = ref.watch(receivablesProvider(farmId));
    final population = ref.watch(farmPopulationProvider(farmId));

    return RefreshIndicator(
      onRefresh: () async {
        ref
          ..invalidate(todayCollectionProvider(farmId))
          ..invalidate(stockProvider(farmId))
          ..invalidate(receivablesProvider(farmId))
          ..invalidate(farmPopulationProvider(farmId));
        await ref.read(stockProvider(farmId).future);
      },
      child: ListView(
        padding: const EdgeInsets.all(WoussonSpacing.lg),
        children: <Widget>[
          _CollectionToday(state: today),
          const SizedBox(height: WoussonSpacing.md),
          _LowStock(
            state: stock,
            hensPresent: population.value?.currentCount ?? 0,
          ),
          const SizedBox(height: WoussonSpacing.md),
          _Receivables(state: receivables),
        ],
      ),
    );
  }
}

/// La collecte du jour a-t-elle ete saisie ?
class _CollectionToday extends StatelessWidget {
  const _CollectionToday({required this.state});

  final AsyncValue<EggCollection?> state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return state.when(
      loading: () => const WoussonCard(
        title: 'Collecte du jour',
        child: WoussonLoader.inline(),
      ),
      error: (error, _) => WoussonCard(
        title: 'Collecte du jour',
        child: Text(
          'Impossible de savoir si la collecte a ete saisie.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: WoussonColors.blueLight,
          ),
        ),
      ),
      data: (collection) {
        final saisie = collection != null;

        return WoussonCard(
          title: 'Collecte du jour',
          child: Row(
            children: <Widget>[
              Icon(
                saisie ? Icons.check_circle_outline : Icons.pending_outlined,
                color: saisie
                    ? WoussonColors.bluePrimary
                    : WoussonColors.redAccent,
              ),
              const SizedBox(width: WoussonSpacing.sm),
              Expanded(
                child: Text(
                  saisie
                      ? '${collection.totalEggs} oeufs enregistres.'
                      // L'agent ramasse quand il ramasse : ce n'est pas un
                      // retard tant que la journee n'est pas finie. Le mot
                      // « manquante » serait un reproche premature.
                      : 'Pas encore saisie aujourd hui.',
                  style: theme.textTheme.bodyMedium,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Les articles sous leur seuil d'alerte.
class _LowStock extends StatelessWidget {
  const _LowStock({required this.state, required this.hensPresent});

  final AsyncValue<List<StockLine>> state;
  final int hensPresent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return state.when(
      loading: () => const WoussonCard(
        title: 'Alertes de stock',
        child: WoussonLoader.inline(),
      ),
      error: (error, _) => WoussonCard(
        title: 'Alertes de stock',
        child: Text(
          'Le stock n a pas pu etre lu.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: WoussonColors.blueLight,
          ),
        ),
      ),
      data: (lines) {
        final low = lines
            .where((l) => l.isBelowThreshold ?? false)
            .toList(growable: false);

        return WoussonCard(
          title: 'Alertes de stock',
          child: low.isEmpty
              ? Text(
                  'Aucun article sous son seuil.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: WoussonColors.blueLight,
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    for (final line in low)
                      Padding(
                        padding: const EdgeInsets.only(
                          bottom: WoussonSpacing.xs,
                        ),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                line.item.name,
                                style: theme.textTheme.bodyMedium,
                              ),
                            ),
                            Text(
                              '${line.quantity?.toStringAsFixed(0) ?? '—'} '
                              '${line.item.unit}',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: WoussonColors.redAccent,
                              ),
                            ),
                            if (line.autonomyInDays(hensPresent) != null)
                              Text(
                                ' · ${line.autonomyInDays(hensPresent)} j',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: WoussonColors.redAccent,
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
        );
      },
    );
  }
}

/// Les creances a relancer.
class _Receivables extends StatelessWidget {
  const _Receivables({required this.state});

  final AsyncValue<List<SaleBalance>> state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return state.when(
      loading: () => const WoussonCard(
        title: 'Creances a relancer',
        child: WoussonLoader.inline(),
      ),
      error: (error, _) => WoussonCard(
        title: 'Creances a relancer',
        child: Text(
          'Les creances n ont pas pu etre lues.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: WoussonColors.blueLight,
          ),
        ),
      ),
      data: (list) {
        if (list.isEmpty) {
          return WoussonCard(
            title: 'Creances a relancer',
            child: Text(
              'Toutes les ventes confirmees sont reglees.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: WoussonColors.blueLight,
              ),
            ),
          );
        }

        // Au-dela de trente jours : ce n'est plus un delai de paiement,
        // c'est une relance a faire.
        final now = DateTime.now();
        final overdue = list
            .where((b) => now.difference(b.occurredOn).inDays >= 30)
            .toList(growable: false);

        final byCurrency = <String, double>{};
        for (final b in list) {
          byCurrency[b.currency] =
              (byCurrency[b.currency] ?? 0) + b.outstanding;
        }

        return WoussonCard(
          title: 'Creances a relancer',
          subtitle:
              '${list.length} vente${list.length > 1 ? 's' : ''} non '
              'soldee${list.length > 1 ? 's' : ''}',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              for (final entry in byCurrency.entries)
                Text(
                  formatAmount(entry.value, entry.key),
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: WoussonColors.redAccent,
                  ),
                ),
              if (overdue.isNotEmpty) ...<Widget>[
                const SizedBox(height: WoussonSpacing.xs),
                Text(
                  'dont ${overdue.length} de plus de 30 jours',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: WoussonColors.redAccent,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
