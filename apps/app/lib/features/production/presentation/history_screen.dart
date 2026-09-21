import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/permissions/permissions.dart';
import '../../../shared/utils/french_number.dart';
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

/// Les saisies du gestionnaire, et le seul endroit ou il peut les corriger.
///
/// L'ECRAN COLLECTE Y RENVOYAIT SANS QU'IL EXISTE. « Corrigez celle-ci
/// depuis Historique » pointait vers une page vide : l'application promettait
/// une porte qui n'etait pas la.
///
/// CORRIGER N'EST PAS SUPPRIMER. Une collecte se reprend -- 14 alveoles
/// comptees au lieu de 15 -- mais rien ne s'efface : `production.update`
/// modifie la ligne, et personne n'a de droit de suppression. C'est ce que
/// PostgreSQL applique, pas seulement l'interface.
///
/// UNE MORTALITE, ELLE, NE SE CORRIGE PAS DU TOUT. `livestock_events` n'a
/// aucune policy de mise a jour : l'ADR-003 impose la contre-passation, et
/// c'est un geste de responsable. Le gestionnaire la voit, il ne la reprend
/// pas.
class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return CurrentFarmGuard(
      builder: (context, farmId) => _HistoryBody(farmId: farmId),
    );
  }
}

/// L'historique, mois par mois.
///
/// UN MOIS A LA FOIS, ET NON UNE FENETRE GLISSANTE. « Les sept derniers
/// jours » repond a « ai-je oublie quelque chose » ; en relisant, on
/// demande plutot « qu'a donne aout ». Les deux questions ne se posent pas
/// au meme moment, et la seconde n'avait pas de reponse.
class _HistoryBody extends ConsumerStatefulWidget {
  const _HistoryBody({required this.farmId});

  final String farmId;

  @override
  ConsumerState<_HistoryBody> createState() => _HistoryBodyState();
}

class _HistoryBodyState extends ConsumerState<_HistoryBody> {
  late DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  @override
  Widget build(BuildContext context) {
    final query = FarmMonth(widget.farmId, _month);
    final collections = ref.watch(monthlyCollectionsProvider(query));
    final events = ref.watch(livestockEventsProvider(widget.farmId));

    return RefreshIndicator(
      onRefresh: () async {
        ref
          ..invalidate(recentCollectionsProvider(widget.farmId))
          ..invalidate(monthlyCollectionsProvider(query))
          ..invalidate(livestockEventsProvider(widget.farmId));
        await ref.read(monthlyCollectionsProvider(query).future);
      },
      child: ListView(
        padding: const EdgeInsets.all(WoussonSpacing.lg),
        children: <Widget>[
          _MonthPicker(
            month: _month,
            onChanged: (month) => setState(() => _month = month),
          ),
          const SizedBox(height: WoussonSpacing.lg),

          collections.when(
            loading: () => const WoussonLoader.inline(),
            error: (error, _) => WoussonErrorState(
              title: 'Historique indisponible',
              description:
                  'Vos saisies n’ont pas pu être lues. Vérifiez votre '
                  'connexion, puis réessayez.',
              details: '$error',
              onRetry: () => ref.invalidate(monthlyCollectionsProvider(query)),
            ),
            data: (list) => _MonthContent(
              farmId: widget.farmId,
              month: _month,
              collections: list,
            ),
          ),

          const SizedBox(height: WoussonSpacing.xl),
          _Mortalities(events: events),
        ],
      ),
    );
  }
}

/// Le mois lu, et de quoi en changer.
///
/// PAS DE MOIS A VENIR. Le bouton suivant s'eteint sur le mois courant :
/// une collecte ne se saisit pas d'avance, et proposer octobre en aout
/// laisserait croire le contraire.
class _MonthPicker extends StatelessWidget {
  const _MonthPicker({required this.month, required this.onChanged});

  final DateTime month;
  final ValueChanged<DateTime> onChanged;

  static const List<String> _names = <String>[
    'Janvier',
    'Février',
    'Mars',
    'Avril',
    'Mai',
    'Juin',
    'Juillet',
    'Août',
    'Septembre',
    'Octobre',
    'Novembre',
    'Décembre',
  ];

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final current = DateTime(now.year, now.month);
    final atLatest = !month.isBefore(current);

    return WoussonCard(
      child: Row(
        children: <Widget>[
          IconButton(
            onPressed: () => onChanged(DateTime(month.year, month.month - 1)),
            icon: const Icon(Icons.chevron_left),
            color: WoussonColors.bluePrimary,
            tooltip: 'Mois précédent',
          ),
          Expanded(
            child: Text(
              '${_names[month.month - 1]} ${month.year}',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          IconButton(
            onPressed: atLatest
                ? null
                : () => onChanged(DateTime(month.year, month.month + 1)),
            icon: const Icon(Icons.chevron_right),
            color: WoussonColors.bluePrimary,
            tooltip: 'Mois suivant',
          ),
        ],
      ),
    );
  }
}

/// Le total du mois, puis le detail jour par jour.
class _MonthContent extends StatelessWidget {
  const _MonthContent({
    required this.farmId,
    required this.month,
    required this.collections,
  });

  final String farmId;
  final DateTime month;
  final List<EggCollection> collections;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (collections.isEmpty) {
      return const WoussonEmptyState(
        icon: Icons.history_outlined,
        title: 'Aucune saisie ce mois-ci',
        // UN MOIS VIDE EXISTE ET VAUT ZERO. Il ne disparait pas du
        // tableau : c'est la regle de tout le suivi par periode.
        description:
            'Aucune collecte n’a été enregistrée pour ce mois. Choisissez un '
            'autre mois, ou saisissez les journées manquantes depuis '
            'l’onglet Collecte.',
      );
    }

    final eggs = collections.fold<int>(0, (sum, c) => sum + c.totalEggs);
    final broken = collections.fold<int>(0, (sum, c) => sum + c.broken);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        WoussonCard(
          title: 'Total du mois',
          subtitle: collections.length > 1
              ? '${collections.length} journées enregistrées'
              : '1 journée enregistrée',
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text(
                formatInteger(eggs ~/ 30),
                style: theme.textTheme.displaySmall,
              ),
              const SizedBox(width: WoussonSpacing.sm),
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  'alvéoles et ${eggs % 30} œufs',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: WoussonColors.blueLight,
                  ),
                ),
              ),
            ],
          ),
        ),

        if (broken > 0) ...<Widget>[
          const SizedBox(height: WoussonSpacing.sm),
          Text(
            'Dont $broken œuf${broken > 1 ? 's' : ''} cassé'
            '${broken > 1 ? 's' : ''}, comptés dans la ponte mais pas dans '
            'ce qui se vend.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: WoussonColors.blueLight,
            ),
          ),
        ],

        const SizedBox(height: WoussonSpacing.lg),
        Text(
          'MES COLLECTES',
          style: theme.textTheme.labelSmall?.copyWith(
            color: WoussonColors.blueLight,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: WoussonSpacing.sm),
        for (final collection in collections)
          _CollectionRow(collection: collection, farmId: farmId),
      ],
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
        // encombrerait une liste qu'on parcourt surtout pour lire.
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
                    '${formatInteger(collection.totalEggs)} œufs',
                    style: theme.textTheme.bodyLarge,
                  ),
                  Text(
                    '${collection.trays} alvéoles et ${collection.units} œufs'
                    '${collection.broken > 0 ? ', ${collection.broken} cassés' : ''}'
                    '${collection.dirty > 0 ? ', ${collection.dirty} sales' : ''}',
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
          'MES DÉCLARATIONS DE MORTALITÉ',
          style: theme.textTheme.labelSmall?.copyWith(
            color: WoussonColors.blueLight,
            letterSpacing: 0.8,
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
                        ? 'Mortalité'
                        : 'Mortalité : ${event.notes}',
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
