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
import '../domain/farm_population.dart';
import '../domain/livestock_event.dart';
import 'initial_arrival_sheet.dart';
import 'livestock_providers.dart';

/// Cheptel : l'effectif de la ferme et ses mouvements.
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
            'L effectif n a pas pu etre lu. Verifiez votre connexion, puis '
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

        if (current.currentCount == 0 && !hasHistory) {
          return WoussonEmptyState(
            icon: Icons.pets_outlined,
            title: 'Aucune poule',
            description:
                'Declarez la mise en place du cheptel. C est elle qui porte '
                'l effectif de depart, et tout se compte a partir d elle.',
            actionLabel: access.can(Permissions.livestockMovementCreate)
                ? 'Declarer la mise en place'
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
            '${population.currentCount}',
            style: theme.textTheme.displaySmall?.copyWith(
              color: WoussonColors.bluePrimary,
            ),
          ),
          const SizedBox(width: WoussonSpacing.sm),
          Padding(
            padding: const EdgeInsets.only(bottom: WoussonSpacing.sm),
            child: Text(
              'poules presentes',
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

class _EventHistory extends StatelessWidget {
  const _EventHistory({required this.events});

  final AsyncValue<List<LivestockEvent>> events;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return events.when(
      loading: () => const WoussonLoader.inline(),
      error: (error, _) => Text(
        'Les mouvements n ont pas pu etre lus.',
        style: theme.textTheme.bodySmall?.copyWith(
          color: WoussonColors.blueLight,
        ),
      ),
      data: (list) {
        if (list.isEmpty) return const SizedBox.shrink();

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
            for (final event in list)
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
                      '${_sign(event.type)}${event.quantity}',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: _entering(event.type)
                            ? WoussonColors.bluePrimary
                            : WoussonColors.redAccent,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  // Le signe affiche est un CHOIX D'INTERFACE, pas la regle metier : celle-
  // ci vit dans la vue `farm_populations` et n'a pas de jumelle ici. Ce
  // libelle ne sert qu'a lire une liste.
  static bool _entering(LivestockEventType type) =>
      type == LivestockEventType.arrival ||
      type == LivestockEventType.transferIn;

  static String _sign(LivestockEventType type) => _entering(type) ? '+' : '−';

  static String _describe(LivestockEvent event) {
    final label = switch (event.type) {
      LivestockEventType.arrival =>
        event.isInitial ? 'Mise en place' : 'Arrivage',
      LivestockEventType.mortality => 'Mortalite',
      LivestockEventType.culling => 'Reforme',
      LivestockEventType.transferIn => 'Transfert entrant',
      LivestockEventType.transferOut => 'Transfert sortant',
    };

    final notes = event.notes;
    return notes == null || notes.isEmpty ? label : '$label · $notes';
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
