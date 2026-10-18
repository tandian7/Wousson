import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/i18n/l10n.dart';
import '../../../core/permissions/permissions.dart';
import '../../../shared/utils/french_number.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_empty_state.dart';
import '../../../shared/widgets/wousson_error_state.dart';
import '../../../shared/widgets/wousson_icon.dart';
import '../../../shared/widgets/wousson_loader.dart';
import '../../farms/presentation/current_farm_guard.dart';
import '../domain/farm_population.dart';
import '../domain/livestock_category.dart';
import '../domain/livestock_event.dart';
import 'arrival_actions.dart';
import 'category_card.dart';
import 'initial_arrival_sheet.dart';
import 'livestock_labels.dart';
import 'livestock_providers.dart';

/// Effectif : combien de poules, et ce qui les fait varier.
///
/// PREMIER ONGLET DU RESPONSABLE. C'est la question qui precede toutes les
/// autres : un cheptel qui fond invalide le taux de ponte comme la marge.
/// L'ecran sert aussi au gestionnaire, qui l'atteint depuis sa fiche
/// Compte, un seul ecran, deux chemins, aucun duplicata.
///
/// DEUX CHOSES, ET RIEN D'AUTRE : l'effectif du moment, et le taux de
/// mortalite, par categorie. L'ecran ne renvoie vers aucun autre ; Arrivages et
/// Mouvements ont leurs propres ecrans, atteints depuis la sidebar sur
/// grand ecran et depuis « Autres fonctionnalites » sur telephone. Y
/// remettre des cartes de renvoi les donnerait deux fois.
///
/// L'EFFECTIF EST UN ETAT, LE RESTE EST UN FLUX. Le nombre de poules
/// presentes ne depend d'aucune periode : c'est vrai maintenant. Les
/// mouvements et le taux de mortalite, eux, se comptent sur une duree,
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
/// `farm_populations`, somme des evenements, `ADR-003`.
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
      loading: () => WoussonLoader(message: context.l10n.lsLoading),

      // « Aucune poule » et « la lecture a echoue » se ressemblent a l'ecran
      // et n'ont rien a voir. Le premier invite a declarer la mise en
      // place ; le second demande de reessayer.
      error: (error, _) => WoussonErrorState(
        title: context.l10n.lsUnavailableTitle,
        description: context.l10n.lsUnavailableDescription,
        details: '$error',
        onRetry: () => ref.invalidate(farmPopulationProvider(farmId)),
      ),

      data: (current) {
        // Effectif nul ET aucun mouvement : la ferme n'a jamais recu de
        // poules. Effectif nul APRES des mouvements, c'est autre chose,
        // un cheptel entierement sorti, et cela se dit differemment.
        final hasHistory =
            (events.value ?? const <LivestockEvent>[]).isNotEmpty;

        if (current.total == 0 && !hasHistory) {
          return WoussonEmptyState(
            glyph: WoussonGlyph.effectif,
            title: context.l10n.lsNoHenTitle,
            description: context.l10n.lsNoHenDeclare,
            actionLabel: access.can(Permissions.livestockMovementCreate)
                ? context.l10n.lsDeclarePlacement
                : null,
            onAction: access.can(Permissions.livestockMovementCreate)
                ? () => _openArrivalSheet(context, farmId)
                : null,
          );
        }

        final canMove = access.can(Permissions.livestockMovementCreate);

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
              for (final category in current.shownCategories) ...<Widget>[
                CategoryCard(
                  farmId: farmId,
                  category: category,
                  population: current,
                ),
                const SizedBox(height: WoussonSpacing.lg),
              ],

              // Seul, le total repeterait la carte du dessus.
              if (current.layers > 0 && current.chicks > 0) ...<Widget>[
                _TotalLine(population: current),
                const SizedBox(height: WoussonSpacing.lg),
              ],

              // La premiere bande est une mise en place : c'est elle qui
              // porte l'eclosion, donc l'age.
              if (!current.hasChickHistory && canMove) ...<Widget>[
                WoussonButton.secondary(
                  label: context.l10n.lsReceiveChicks,
                  icon: Icons.add,
                  expanded: true,
                  onPressed: () => _openArrivalSheet(
                    context,
                    farmId,
                    category: LivestockCategory.chick,
                  ),
                ),
                const SizedBox(height: WoussonSpacing.lg),
              ],

              _EventHistory(
                farmId: farmId,
                events: events,
                withCategory:
                    current.hasLayerHistory && current.hasChickHistory,
              ),
            ],
          ),
        );
      },
    );
  }

  void _openArrivalSheet(
    BuildContext context,
    String farmId, {
    LivestockCategory category = LivestockCategory.layer,
  }) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) =>
          InitialArrivalSheet(farmId: farmId, initialCategory: category),
    );
  }
}

class _TotalLine extends StatelessWidget {
  const _TotalLine({required this.population});

  final FarmPopulation population;

  @override
  Widget build(BuildContext context) {
    return Text(
      context.l10n.lsTotalAnimals(formatInteger(population.total)),
      style: Theme.of(
        context,
      ).textTheme.bodySmall?.copyWith(color: WoussonColors.textMuted),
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
  const _EventHistory({
    required this.farmId,
    required this.events,
    required this.withCategory,
  });

  final String farmId;
  final AsyncValue<List<LivestockEvent>> events;

  /// Vrai si la ferme a connu les deux categories.
  final bool withCategory;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return events.when(
      loading: () => const WoussonLoader.inline(),
      error: (error, _) => Text(
        context.l10n.lsMovementsUnreadable,
        style: theme.textTheme.bodySmall?.copyWith(
          color: WoussonColors.textMuted,
        ),
      ),
      data: (list) {
        if (list.isEmpty) return const SizedBox.shrink();

        final entering = list.where((e) => e.type.isEntry).toList();
        final leaving = list.where((e) => !e.type.isEntry).toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            _MovementList(
              farmId: farmId,
              title: context.l10n.lsMovementsIn,
              events: entering,
              entering: true,
              withCategory: withCategory,
            ),
            if (entering.isNotEmpty && leaving.isNotEmpty)
              const SizedBox(height: WoussonSpacing.lg),
            _MovementList(
              farmId: farmId,
              title: context.l10n.lsMovementsOut,
              events: leaving,
              entering: false,
              withCategory: withCategory,
            ),
          ],
        );
      },
    );
  }
}

class _MovementList extends StatelessWidget {
  const _MovementList({
    required this.farmId,
    required this.title,
    required this.events,
    required this.entering,
    required this.withCategory,
  });

  final String farmId;
  final String title;
  final List<LivestockEvent> events;
  final bool entering;
  final bool withCategory;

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
            color: WoussonColors.textMuted,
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
                      color: WoussonColors.textMuted,
                    ),
                  ),
                ),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: <InlineSpan>[
                        TextSpan(
                          text: _describe(
                            event,
                            context.l10n,
                            withCategory: withCategory,
                          ),
                          style: _strike(event),
                        ),
                        if (event.isCancelled)
                          TextSpan(
                            text: ' ${context.l10n.lsArrivalCancelled}',
                            style: const TextStyle(
                              color: WoussonColors.textMuted,
                            ),
                          ),
                      ],
                    ),
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
                Text(
                  '${entering ? '+' : '−'}${formatInteger(event.quantity)}',
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(
                        color: entering
                            ? WoussonColors.positive
                            : WoussonColors.redAccent,
                      )
                      .merge(_strike(event)),
                ),
                ArrivalActions(event: event, farmId: farmId),
              ],
            ),
          ),
      ],
    );
  }

  static String _describe(
    LivestockEvent event,
    AppLocalizations l, {
    required bool withCategory,
  }) {
    final label = eventLabel(event, l);
    final tagged = withCategory ? '$label, ${event.category.manyIn(l)}' : label;
    final notes = event.notes;
    return notes == null || notes.isEmpty
        ? tagged
        : l.lsLabelWithNote(tagged, notes);
  }

  static TextStyle? _strike(LivestockEvent event) => event.isCancelled
      ? const TextStyle(
          decoration: TextDecoration.lineThrough,
          color: WoussonColors.textMuted,
        )
      : null;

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
