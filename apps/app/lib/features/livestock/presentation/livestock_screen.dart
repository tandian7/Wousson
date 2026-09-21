import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/permissions/permissions.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_card.dart';
import '../../../shared/widgets/wousson_empty_state.dart';
import '../../../shared/widgets/wousson_error_state.dart';
import '../../../shared/widgets/wousson_loader.dart';
import '../../farms/presentation/current_farm_guard.dart';
import '../../insights/domain/period.dart';
import '../../insights/presentation/insights_providers.dart';
import '../../insights/presentation/metric_widgets.dart';
import '../domain/farm_population.dart';
import '../domain/livestock_event.dart';
import 'initial_arrival_sheet.dart';
import 'livestock_providers.dart';

/// Effectif : combien de poules, et ce qui les fait varier.
///
/// PREMIER ONGLET DU RESPONSABLE. C'est la question qui precede toutes les
/// autres : un cheptel qui fond invalide le taux de ponte comme la marge.
/// L'ecran sert aussi au gestionnaire, qui l'atteint depuis sa fiche
/// Compte -- un seul ecran, deux chemins, aucun duplicata.
///
/// DEUX CHOSES, ET RIEN D'AUTRE : l'effectif du moment, et le taux de
/// mortalite. L'ecran ne renvoie vers aucun autre ; Arrivages et
/// Mouvements ont leurs propres ecrans, atteints depuis la sidebar sur
/// grand ecran et depuis « Autres fonctionnalites » sur telephone. Y
/// remettre des cartes de renvoi les donnerait deux fois.
///
/// L'EFFECTIF EST UN ETAT, LE RESTE EST UN FLUX. Le nombre de poules
/// presentes ne depend d'aucune periode : c'est vrai maintenant. Les
/// mouvements et le taux de mortalite, eux, se comptent sur une duree --
/// ici le mois en cours, et l'ecran le dit plutot que de laisser deviner.
///
/// LA FERME PORTE LE CHEPTEL (ADR-009). Il n'y a ni lot ni batiment : ce
/// niveau ne correspondait pas a la facon dont une ferme se tient, et
/// obligeait a creer trois objets avant qu'un seul oeuf puisse etre
/// enregistre.
///
/// LIT SUPABASE (ADR-008). Sans reseau, l'ecran ne montre rien et le dit :
/// c'est preferable a un miroir local qui affiche l'etat d'avant-hier sans
/// prevenir.
///
/// Aucun effectif n'est stocke. Le nombre affiche ici vient de la vue
/// `farm_populations`, somme des evenements — `ADR-003`.
class LivestockScreen extends ConsumerWidget {
  const LivestockScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return CurrentFarmGuard(builder: _buildForFarm);
  }

  Widget _buildForFarm(BuildContext context, String farmId) {
    return Consumer(builder: (context, ref, _) => _body(context, ref, farmId));
  }

  Widget _body(BuildContext context, WidgetRef ref, String farmId) {
    final population = ref.watch(farmPopulationProvider(farmId));
    final events = ref.watch(livestockEventsProvider(farmId));
    final access = ref.watch(accessProvider);

    return population.when(
      loading: () => const WoussonLoader(message: 'Chargement du cheptel'),

      // « Aucune poule » et « la lecture a echoue » se ressemblent a l'ecran
      // et n'ont rien a voir. Le premier invite a declarer la mise en
      // place ; le second demande de reessayer.
      error: (error, _) => WoussonErrorState(
        title: 'Cheptel indisponible',
        description:
            'L’effectif n’a pas pu être lu. Vérifiez votre connexion, puis '
            'reessayez.',
        details: '$error',
        onRetry: () => ref.invalidate(farmPopulationProvider(farmId)),
      ),

      data: (current) {
        // Effectif nul ET aucun mouvement : la ferme n'a jamais recu de
        // poules. Effectif nul APRES des mouvements, c'est autre chose --
        // un cheptel entierement sorti — et cela se dit differemment.
        final hasHistory =
            (events.value ?? const <LivestockEvent>[]).isNotEmpty;

        if (current.total == 0 && !hasHistory) {
          return WoussonEmptyState(
            icon: Icons.pets_outlined,
            title: 'Aucune poule',
            description:
                'Déclarez la mise en place du cheptel. C’est elle qui porte '
                'l’effectif de départ, et tout se compte à partir d’elle.',
            actionLabel: access.can(Permissions.livestockMovementCreate)
                ? 'Déclarer la mise en place'
                : null,
            onAction: access.can(Permissions.livestockMovementCreate)
                ? () => _openArrivalSheet(context, farmId)
                : null,
          );
        }

        return RefreshIndicator(
          // Le geste de rafraichissement remplace ce que la base locale
          // faisait toute seule : sans miroir, c'est le seul moyen de
          // revoir ce qu'un autre appareil a saisi.
          onRefresh: () async {
            ref
              ..invalidate(farmPopulationProvider(farmId))
              ..invalidate(livestockEventsProvider(farmId));
            await ref.read(farmPopulationProvider(farmId).future);
          },
          child: ListView(
            padding: const EdgeInsets.all(WoussonSpacing.lg),
            children: <Widget>[
              _PopulationCard(population: current),
              const SizedBox(height: WoussonSpacing.lg),
              _MortalityCard(farmId: farmId),
              const SizedBox(height: WoussonSpacing.lg),

              _EventHistory(events: events),
            ],
          ),
        );
      },
    );
  }

  void _openArrivalSheet(BuildContext context, String farmId) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => InitialArrivalSheet(farmId: farmId),
    );
  }
}

class _PopulationCard extends StatelessWidget {
  const _PopulationCard({required this.population});

  final FarmPopulation population;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final age = population.ageInWeeksAt(DateTime.now());

    return WoussonCard(
      title: 'Effectif actuel',
      // L'age n'est pas decoratif : un taux de ponte ne s'interprete qu'a
      // un age donne. 60 % a 25 semaines est faible, a 75 semaines c'est
      // normal.
      subtitle: age == null ? null : 'Cheptel de $age semaines',
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          Text(
            '${population.total}',
            style: theme.textTheme.displaySmall?.copyWith(
              color: WoussonColors.bluePrimary,
            ),
          ),
          const SizedBox(width: WoussonSpacing.sm),
          Padding(
            padding: const EdgeInsets.only(bottom: WoussonSpacing.sm),
            child: Text(
              'poules présentes',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: WoussonColors.blueLight,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Taux de mortalite du mois en cours.
///
/// RAPPORTE A L'EFFECTIF DE DEBUT DE PERIODE, et c'est PostgreSQL qui le
/// calcule (`livestock_by_period`). Le mesurer sur l'effectif de fin le
/// sous-estimerait d'autant qu'il a ete fort — exactement le mauvais sens.
///
/// LE MOIS, ET NON LA MAILLE CHOISIE AILLEURS. Cet ecran repond a « ou en
/// est la ferme », pas « compare-moi deux periodes ». Le selecteur de
/// maille vit sur Finances et Production, ou la comparaison est le sujet ;
/// ici il ajouterait un reglage a un ecran qui doit se lire d'un coup
/// d'oeil. La periode est donc ecrite en toutes lettres sous le titre.
class _MortalityCard extends ConsumerWidget {
  const _MortalityCard({required this.farmId});

  final String farmId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final query = InsightsQuery(farmId, PeriodWindow.recent(PeriodGrain.month));
    final metrics = ref.watch(livestockMetricsProvider(query));

    return WoussonCard(
      title: 'Mortalité',
      subtitle: 'Ce mois-ci',
      child: metrics.when(
        loading: () => const WoussonLoader.inline(),
        error: (error, _) => Text(
          'Le taux de mortalité n’a pas pu être lu.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: WoussonColors.blueLight,
          ),
        ),
        data: (rows) {
          // La periode COURANTE, donc la derniere de la serie.
          final latest = rows.isEmpty ? null : rows.last;

          return MetricGrid(
            tiles: <Widget>[
              MetricTile(
                label: 'Taux de mortalité',
                // Le tiret n'est pas un zero : « aucune mortalite » et
                // « effectif inconnu » appellent des reactions opposees.
                value: latest?.mortalityRatePercent?.toStringAsFixed(2),
                unit: '%',
                tone: WoussonColors.redAccent,
              ),
              MetricTile(
                label: 'Poules mortes',
                value: latest == null ? null : '${latest.mortalities}',
                tone: WoussonColors.redAccent,
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Ce qui entre, puis ce qui sort.
///
/// DEUX LISTES ET NON UNE. Melangees, un arrivage de 500 poules et une
/// reforme de 500 poules se ressemblent : meme date, meme nombre, seul le
/// signe les separe. Separees, la question « qu'est-ce qui fait bouger mon
/// effectif » se lit sans arithmetique.
class _EventHistory extends StatelessWidget {
  const _EventHistory({required this.events});

  final AsyncValue<List<LivestockEvent>> events;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return events.when(
      loading: () => const WoussonLoader.inline(),
      error: (error, _) => Text(
        'Les mouvements n’ont pas pu être lus.',
        style: theme.textTheme.bodySmall?.copyWith(
          color: WoussonColors.blueLight,
        ),
      ),
      data: (list) {
        if (list.isEmpty) return const SizedBox.shrink();

        final entering = list.where((e) => _entering(e.type)).toList();
        final leaving = list.where((e) => !_entering(e.type)).toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            _MovementList(
              title: 'MOUVEMENTS D’ENTRÉE',
              events: entering,
              entering: true,
            ),
            if (entering.isNotEmpty && leaving.isNotEmpty)
              const SizedBox(height: WoussonSpacing.lg),
            _MovementList(
              title: 'MOUVEMENTS DE SORTIE',
              events: leaving,
              entering: false,
            ),
          ],
        );
      },
    );
  }

  // Le classement est un CHOIX D'INTERFACE, pas la regle metier : celle-ci
  // vit dans la vue `farm_populations` et n'a pas de jumelle ici. Ce qui
  // suit ne sert qu'a lire deux listes.
  static bool _entering(LivestockEventType type) =>
      type == LivestockEventType.arrival ||
      type == LivestockEventType.transferIn ||
      type == LivestockEventType.layingStartIn;
}

class _MovementList extends StatelessWidget {
  const _MovementList({
    required this.title,
    required this.events,
    required this.entering,
  });

  final String title;
  final List<LivestockEvent> events;
  final bool entering;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // Une section vide ne s'affiche pas : mieux vaut rien qu'un titre suivi
    // du neant.
    if (events.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          title,
          style: theme.textTheme.labelSmall?.copyWith(
            color: WoussonColors.blueLight,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: WoussonSpacing.sm),
        for (final event in events)
          Padding(
            padding: const EdgeInsets.only(bottom: WoussonSpacing.xs),
            child: Row(
              children: <Widget>[
                SizedBox(
                  width: 72,
                  child: Text(
                    _shortDate(event.occurredOn),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: WoussonColors.blueLight,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    _describe(event),
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
                Text(
                  '${entering ? '+' : '−'}${event.quantity}',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: entering
                        ? WoussonColors.bluePrimary
                        : WoussonColors.redAccent,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  static String _describe(LivestockEvent event) {
    final label = switch (event.type) {
      LivestockEventType.arrival =>
        event.isInitial ? 'Mise en place' : 'Arrivage',
      LivestockEventType.mortality => 'Mortalité',
      LivestockEventType.culling => 'Réforme',
      LivestockEventType.transferIn => 'Transfert entrant',
      LivestockEventType.transferOut => 'Transfert sortant',
      LivestockEventType.layingStartOut ||
      LivestockEventType.layingStartIn => 'Mise en ponte',
    };

    final notes = event.notes;
    return notes == null || notes.isEmpty ? label : '$label : $notes';
  }

  static String _shortDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}';
}

/// Action principale du cheptel, reutilisee par l'ecran de mortalite.
class FlockActionButton extends StatelessWidget {
  const FlockActionButton({
    required this.label,
    required this.onPressed,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) =>
      WoussonButton.primary(label: label, onPressed: onPressed, expanded: true);
}
