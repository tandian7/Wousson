import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../shared/widgets/wousson_card.dart';
import '../../../shared/widgets/wousson_empty_state.dart';
import '../../../shared/widgets/wousson_error_state.dart';
import '../../../shared/widgets/wousson_loader.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../../farms/presentation/current_farm_guard.dart';
import '../domain/farm_population.dart';
import '../domain/livestock_event.dart';
import 'livestock_providers.dart';
import 'mortality_sheet.dart';

/// Mortalites : l'effectif, ce qui a ete declare, et le geste pour
/// declarer.
///
/// MEME FORME QUE COLLECTE ET ALIMENT. L'ecran portait le formulaire en
/// plein : l'agent arrivait sur un compteur a un, sans voir ce qu'il avait
/// declare les jours precedents. Or c'est ce voisinage qui dit si la
/// journee est anormale -- trois poules un mardi n'a pas le meme sens
/// apres une semaine a zero qu'apres une semaine a trente.
///
/// L'EFFECTIF EN TETE, PARCE QUE C'EST LA REFERENCE. Une mortalite ne se
/// lit que rapportee au cheptel : dix poules sur deux cents et dix sur dix
/// mille ne racontent pas la meme chose.
///
/// AUCUN EFFECTIF N'EST STOCKE (ADR-003). Le nombre affiche vient de la vue
/// `farm_populations`, somme des evenements.
class MortalityScreen extends ConsumerStatefulWidget {
  const MortalityScreen({super.key});

  @override
  ConsumerState<MortalityScreen> createState() => _MortalityScreenState();
}

class _MortalityScreenState extends ConsumerState<MortalityScreen> {
  String? _confirmation;

  Future<void> _openSheet(String farmId) async {
    final message = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => MortalitySheet(farmId: farmId),
    );

    if (!mounted || message == null) return;
    setState(() => _confirmation = message);
  }

  @override
  Widget build(BuildContext context) {
    return CurrentFarmGuard(builder: (context, farmId) => _body(farmId));
  }

  Widget _body(String farmId) {
    final population = ref.watch(farmPopulationProvider(farmId));

    return population.when(
      loading: () => const WoussonLoader(message: 'Chargement du cheptel'),
      error: (error, _) => WoussonErrorState(
        title: 'Cheptel indisponible',
        description:
            'L effectif n a pas pu etre lu. Verifiez votre connexion, puis '
            'reessayez.',
        details: '$error',
        onRetry: () => ref.invalidate(farmPopulationProvider(farmId)),
      ),
      data: (current) {
        // Rien a declarer tant qu'aucune poule n'est entree. Le bouton
        // serait un piege : la contrainte refuserait la declaration.
        if (current.currentCount == 0 && _confirmation == null) {
          return const WoussonEmptyState(
            icon: Icons.pets_outlined,
            title: 'Aucune poule',
            description:
                'Il n y a rien a declarer tant que la mise en place du '
                'cheptel n est pas enregistree.',
          );
        }

        return Scaffold(
          body: RefreshIndicator(
            // Sans miroir local, c'est le seul moyen de revoir ce qu'un
            // autre appareil a saisi.
            onRefresh: () async {
              ref
                ..invalidate(farmPopulationProvider(farmId))
                ..invalidate(livestockEventsProvider(farmId));
              await ref.read(farmPopulationProvider(farmId).future);
            },
            child: ListView(
              padding: const EdgeInsets.all(WoussonSpacing.lg),
              children: <Widget>[
                if (_confirmation != null) ...<Widget>[
                  WoussonNotification.success(
                    title: 'Declaration enregistree',
                    message: _confirmation!,
                    onDismiss: () => setState(() => _confirmation = null),
                  ),
                  const SizedBox(height: WoussonSpacing.lg),
                ],

                _PopulationCard(population: current),
                const SizedBox(height: WoussonSpacing.lg),

                _MortalityHistory(farmId: farmId),

                // Le bouton flottant recouvre la fin de la liste.
                const SizedBox(height: WoussonSpacing.xxl * 2),
              ],
            ),
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _openSheet(farmId),
            icon: const Icon(Icons.add),
            label: const Text('Mortalite'),
          ),
        );
      },
    );
  }
}

/// L'effectif du moment, et l'age du cheptel.
class _PopulationCard extends StatelessWidget {
  const _PopulationCard({required this.population});

  final FarmPopulation population;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final age = population.ageInWeeksAt(DateTime.now());

    return WoussonCard(
      title: 'Effectif actuel',
      // L'age n'est pas decoratif : une mortalite s'interprete a un age
      // donne. Quelques poules par semaine est normal a 80 semaines, pas a
      // 20.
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

/// Les dernieres declarations, de la plus recente a la plus ancienne.
///
/// CET ECRAN NE MONTRE QUE LES MORTALITES. Arrivages et transferts vivent
/// dans Effectif : melanges ici, ils diraient a l'agent des choses qui ne
/// sont pas son geste.
class _MortalityHistory extends ConsumerWidget {
  const _MortalityHistory({required this.farmId});

  final String farmId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final events = ref.watch(livestockEventsProvider(farmId));

    return WoussonCard(
      title: 'Mortalites declarees',
      subtitle: 'De la plus recente a la plus ancienne',
      child: events.when(
        loading: () => const WoussonLoader.inline(),
        error: (error, _) => Text(
          'L historique n a pas pu etre lu. Vous pouvez tout de meme '
          'declarer une mortalite.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: WoussonColors.blueLight,
          ),
        ),
        data: (list) {
          final deaths = list
              .where((event) => event.type == LivestockEventType.mortality)
              .toList(growable: false);

          if (deaths.isEmpty) {
            return Text(
              'Aucune mortalite declaree. C est la bonne nouvelle que cet '
              'ecran peut donner.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: WoussonColors.blueLight,
              ),
            );
          }

          return Column(
            children: <Widget>[
              for (final event in deaths)
                Padding(
                  padding: const EdgeInsets.only(bottom: WoussonSpacing.sm),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      SizedBox(
                        width: 72,
                        child: Text(
                          '${event.occurredOn.day.toString().padLeft(2, '0')}/'
                          '${event.occurredOn.month.toString().padLeft(2, '0')}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: WoussonColors.blueLight,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          // La cause quand elle a ete donnee. Elle est
                          // facultative : une poule morte se constate,
                          // savoir pourquoi vient parfois plus tard.
                          event.notes == null || event.notes!.isEmpty
                              ? 'Cause non precisee'
                              : event.notes!,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: event.notes == null || event.notes!.isEmpty
                                ? WoussonColors.blueLight
                                : null,
                          ),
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
        },
      ),
    );
  }
}
