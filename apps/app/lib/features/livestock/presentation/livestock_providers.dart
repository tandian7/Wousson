import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../domain/farm_population.dart';
import '../domain/livestock_event.dart';

/// Providers du cheptel.
///
/// `FutureProvider` et non `StreamProvider` : il n'y a plus de base locale
/// qui republie a chaque ecriture (ADR-008). Un ecran qui vient de saisir
/// invalide le provider concerne pour relire le serveur.
///
/// LA CLE EST LA FERME. Ni lot ni batiment : voir ADR-009.

/// Effectif courant d'une ferme.
final farmPopulationProvider = FutureProvider.family<FarmPopulation, String>((
  ref,
  farmId,
) {
  return ref.watch(livestockRepositoryProvider).population(farmId);
});

/// Derniers mouvements de cheptel d'une ferme.
final livestockEventsProvider =
    FutureProvider.family<List<LivestockEvent>, String>((ref, farmId) {
      return ref.watch(livestockRepositoryProvider).events(farmId);
    });

/// Causes de mortalite proposees a la saisie.
///
/// Elles vivaient en dur dans `MortalityScreen`. Elles viennent de la base,
/// par organisation : une ferme peut en ajouter ou en retirer sans qu'on
/// recompile quoi que ce soit.
final mortalityCausesProvider = FutureProvider<List<String>>((ref) async {
  final context = await ref.watch(userContextProvider.future);
  if (!context.isOrganizationMember) return const <String>[];

  return ref
      .watch(mortalityCausesRepositoryProvider)
      .active(context.organizationId!);
});
