import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/permissions/permissions.dart';
import '../../../shared/widgets/wousson_card.dart';
import '../../../shared/widgets/wousson_empty_state.dart';
import '../../../shared/widgets/wousson_error_state.dart';
import '../../../shared/widgets/wousson_loader.dart';
import '../../farms/presentation/current_farm_guard.dart';
import '../../livestock/domain/livestock_event.dart';
import '../../livestock/presentation/livestock_providers.dart';
import '../domain/egg_collection.dart';
import 'collection_providers.dart';
import 'correct_collection_sheet.dart';

/// Les saisies de l'agent, et le seul endroit ou il peut les corriger.
///
/// L'ECRAN COLLECTE Y RENVOYAIT SANS QU'IL EXISTE. « Corrigez celle-ci
/// depuis Historique » pointait vers une page vide : l'application promettait
/// une porte qui n'etait pas la.
///
/// CORRIGER N'EST PAS SUPPRIMER. Une collecte se reprend -- l'agent a compte
/// 14 alveoles au lieu de 15 -- mais rien ne s'efface : `production.update`
/// modifie la ligne, et l'agent n'a aucun droit de suppression. C'est ce que
/// PostgreSQL applique, pas seulement l'interface.
///
/// UNE MORTALITE, ELLE, NE SE CORRIGE PAS DU TOUT. `livestock_events` n'a
/// aucune policy de mise a jour : l'ADR-003 impose la contre-passation, et
/// c'est un geste de responsable. L'agent la voit, il ne la reprend pas.
class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return CurrentFarmGuard(
      builder: (context, farmId) => _HistoryBody(farmId: farmId),
    );
  }
}

class _HistoryBody extends ConsumerWidget {
  const _HistoryBody({required this.farmId});

  final String farmId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final collections = ref.watch(recentCollectionsProvider(farmId));
    final events = ref.watch(livestockEventsProvider(farmId));

    return RefreshIndicator(
      onRefresh: () async {
        ref
          ..invalidate(recentCollectionsProvider(farmId))
          ..invalidate(livestockEventsProvider(farmId));
        await ref.read(recentCollectionsProvider(farmId).future);
      },
      child: collections.when(
        loading: () =>
            const WoussonLoader(message: 'Chargement de vos saisies'),
        error: (error, _) => WoussonErrorState(
          title: 'Historique indisponible',
          description:
              'Vos saisies n ont pas pu etre lues. Verifiez votre connexion, '
              'puis reessayez.',
          details: '$error',
          onRetry: () => ref.invalidate(recentCollectionsProvider(farmId)),
        ),
        data: (list) {
          if (list.isEmpty) {
            return ListView(
              padding: const EdgeInsets.all(WoussonSpacing.lg),
              children: const <Widget>[
                WoussonEmptyState(
                  icon: Icons.history_outlined,
                  title: 'Aucune saisie',
                  description:
                      'Vos collectes des sept derniers jours apparaitront ici, '
                      'avec de quoi les corriger.',
                ),
              ],
            );
          }

          return ListView(
            padding: const EdgeInsets.all(WoussonSpacing.lg),
            children: <Widget>[
              Text(
                'MES COLLECTES',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: WoussonColors.blueLight,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: WoussonSpacing.sm),
              for (final collection in list)
                _CollectionRow(collection: collection, farmId: farmId),

              const SizedBox(height: WoussonSpacing.xl),
              _Mortalities(events: events),
            ],
          );
        },
      ),
    );
  }
}

class _CollectionRow extends ConsumerWidget {
  const _CollectionRow({required this.collection, required this.farmId});

  final EggCollection collection;
  final String farmId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final canCorrect = ref
        .watch(accessProvider)
        .can(Permissions.productionUpdate);

    return Padding(
      padding: const EdgeInsets.only(bottom: WoussonSpacing.sm),
      child: WoussonCard(
        // Toucher la carte ouvre la correction. Un bouton par ligne
        // encombrerait une liste que l'agent parcourt surtout pour lire.
        onTap: canCorrect ? () => _correct(context) : null,
        child: Row(
          children: <Widget>[
            SizedBox(
              width: 64,
              child: Text(
                _shortDate(collection.collectionDate),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: WoussonColors.blueLight,
                ),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    '${collection.totalEggs} oeufs',
                    style: theme.textTheme.bodyLarge,
                  ),
                  Text(
                    '${collection.trays} alveoles et ${collection.units} oeufs'
                    '${collection.broken > 0 ? ' · ${collection.broken} casses' : ''}'
                    '${collection.dirty > 0 ? ' · ${collection.dirty} sales' : ''}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: WoussonColors.blueLight,
                    ),
                  ),
                ],
              ),
            ),
            if (canCorrect)
              const Icon(
                Icons.edit_outlined,
                size: 18,
                color: WoussonColors.blueLight,
              ),
          ],
        ),
      ),
    );
  }

  void _correct(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) =>
          CorrectCollectionSheet(collection: collection, farmId: farmId),
    );
  }

  static String _shortDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}';
}

/// Les mortalites declarees, en lecture seule.
class _Mortalities extends StatelessWidget {
  const _Mortalities({required this.events});

  final AsyncValue<List<LivestockEvent>> events;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final list = (events.value ?? const <LivestockEvent>[])
        .where((e) => e.type == LivestockEventType.mortality)
        .toList(growable: false);

    if (list.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'MES DECLARATIONS DE MORTALITE',
          style: theme.textTheme.labelSmall?.copyWith(
            color: WoussonColors.blueLight,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: WoussonSpacing.xs),
        Text(
          'En lecture seule. Une declaration erronee se contre-passe, et '
          'c est le responsable qui le fait.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: WoussonColors.blueLight,
          ),
        ),
        const SizedBox(height: WoussonSpacing.sm),
        for (final event in list)
          Padding(
            padding: const EdgeInsets.only(bottom: WoussonSpacing.xs),
            child: Row(
              children: <Widget>[
                SizedBox(
                  width: 64,
                  child: Text(
                    _CollectionRow._shortDate(event.occurredOn),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: WoussonColors.blueLight,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    event.notes == null || event.notes!.isEmpty
                        ? 'Mortalite'
                        : 'Mortalite · ${event.notes}',
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
                Text(
                  '−${event.quantity}',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: WoussonColors.redAccent,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
