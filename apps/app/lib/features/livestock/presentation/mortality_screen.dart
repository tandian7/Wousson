import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/i18n/l10n.dart';
import '../../../shared/utils/french_number.dart';
import '../../../shared/widgets/wousson_card.dart';
import '../../../shared/widgets/wousson_empty_state.dart';
import '../../../shared/widgets/wousson_error_state.dart';
import '../../../shared/widgets/wousson_icon.dart';
import '../../../shared/widgets/wousson_loader.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../../farms/presentation/current_farm_guard.dart';
import '../domain/livestock_category.dart';
import '../domain/livestock_event.dart';
import 'category_card.dart';
import 'delete_mortality_button.dart';
import 'livestock_providers.dart';
import 'mortality_sheet.dart';

/// Mortalites : l'effectif, ce qui a ete declare, et le geste pour
/// declarer.
///
/// MEME FORME QUE COLLECTE ET ALIMENT. L'ecran portait le formulaire en
/// plein : on arrivait sur un compteur a un, sans voir ce qui avait ete
/// declare les jours precedents. Or c'est ce voisinage qui dit si la
/// journee est anormale, trois poules un mardi n'a pas le meme sens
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
      loading: () => WoussonLoader(message: context.l10n.lsLoading),
      error: (error, _) => WoussonErrorState(
        title: context.l10n.lsUnavailableTitle,
        description: context.l10n.lsUnavailableDescription,
        details: '$error',
        onRetry: () => ref.invalidate(farmPopulationProvider(farmId)),
      ),
      data: (current) {
        // Rien a declarer tant qu'aucune poule n'est entree. Le bouton
        // serait un piege : la contrainte refuserait la declaration.
        if (current.total == 0 && _confirmation == null) {
          return WoussonEmptyState(
            glyph: WoussonGlyph.effectif,
            title: context.l10n.lsNoHenTitle,
            description: context.l10n.lsNothingToDeclare,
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
                    title: context.l10n.lsDeclarationSaved,
                    message: _confirmation!,
                    onDismiss: () => setState(() => _confirmation = null),
                  ),
                  const SizedBox(height: WoussonSpacing.lg),
                ],

                for (final category in current.shownCategories) ...<Widget>[
                  CategoryCard(
                    farmId: farmId,
                    category: category,
                    population: current,
                  ),
                  const SizedBox(height: WoussonSpacing.lg),
                ],

                _MortalityHistory(farmId: farmId),

                // Le bouton flottant recouvre la fin de la liste.
                const SizedBox(height: WoussonSpacing.xxl * 2),
              ],
            ),
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _openSheet(farmId),
            icon: const Icon(Icons.add),
            label: Text(context.l10n.navMortality),
          ),
        );
      },
    );
  }
}

/// Les dernieres declarations, de la plus recente a la plus ancienne.
///
/// CET ECRAN NE MONTRE QUE LES MORTALITES. Arrivages et transferts vivent
/// dans Effectif : melanges ici, ils brouilleraient la lecture d'une
/// journee de mortalite.
class _MortalityHistory extends ConsumerWidget {
  const _MortalityHistory({required this.farmId});

  final String farmId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final events = ref.watch(livestockEventsProvider(farmId));

    return WoussonCard(
      title: context.l10n.lsMortalitiesDeclared,
      subtitle: context.l10n.prodCollectionsSubtitle,
      child: events.when(
        loading: () => const WoussonLoader.inline(),
        error: (error, _) => Text(
          context.l10n.lsMortalityHistoryUnreadable,
          style: theme.textTheme.bodySmall?.copyWith(
            color: WoussonColors.textMuted,
          ),
        ),
        data: (list) {
          final deaths = list
              .where((event) => event.type == LivestockEventType.mortality)
              .toList(growable: false);

          // Deux categories dans la liste : chaque ligne dit la sienne.
          final mixed =
              deaths.any((e) => e.category == LivestockCategory.chick) &&
              deaths.any((e) => e.category == LivestockCategory.layer);

          if (deaths.isEmpty) {
            return Text(
              context.l10n.lsNoMortality,
              style: theme.textTheme.bodySmall?.copyWith(
                color: WoussonColors.textMuted,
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
                            color: WoussonColors.textMuted,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          // La cause quand elle a ete donnee. Elle est
                          // facultative : une poule morte se constate,
                          // savoir pourquoi vient parfois plus tard.
                          <String>[
                            if (mixed) event.category.labelIn(context.l10n),
                            event.notes == null || event.notes!.isEmpty
                                ? context.l10n.lsCauseUnspecified
                                : event.notes!,
                          ].join(', '),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: event.notes == null || event.notes!.isEmpty
                                ? WoussonColors.textMuted
                                : null,
                          ),
                        ),
                      ),
                      Text(
                        '−${formatInteger(event.quantity)}',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: WoussonColors.redAccent,
                        ),
                      ),
                      DeleteMortalityButton(event: event, farmId: farmId),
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
