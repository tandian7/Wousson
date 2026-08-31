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
import '../domain/inventory.dart';
import 'feed_exit_sheet.dart';
import 'inventory_providers.dart';

/// Aliment : ce qui est sorti, et le geste pour en sortir.
///
/// L'ECRAN SE LIT, LA SAISIE S'OUVRE. Il repond a une seule question --
/// « qu'ai-je distribue » -- et « Nouvelle sortie » ouvre le formulaire
/// par-dessus.
///
/// LE STOCK N'EST PAS ICI, IL EST DANS LA SAISIE. Il y figurait en
/// permanence ; il en a ete retire. Un niveau de stock ne sert a l'agent
/// qu'au moment ou il decide d'une quantite, et c'est exactement la que la
/// feuille l'affiche -- pour l'aliment choisi, avant le compteur. Le
/// montrer aussi sur l'ecran d'accueil de l'onglet le repetait sans
/// l'eclairer, et occupait la place de l'historique.
///
/// Le stock reste donc LU par cet ecran -- il faut savoir quels articles
/// existent, et l'historique en tire les noms et les unites -- mais il
/// n'est plus AFFICHE.
///
/// C'EST UNE SORTIE, JAMAIS UNE ENTREE. L'agent distribue l'aliment aux
/// poules ; l'acheter et le receptionner sont des gestes de gestionnaire.
/// PostgreSQL le tient : `inventory_movements_insert` n'autorise a l'agent
/// que `consumption` et `loss`. L'historique ne montre donc que des
/// sorties -- il repond a « qu'ai-je distribue », pas a « qu'est-il arrive
/// au magasin ».
///
/// LIT SUPABASE (ADR-008). Sans reseau, l'ecran ne montre rien et le dit.
class FeedScreen extends ConsumerStatefulWidget {
  const FeedScreen({super.key});

  @override
  ConsumerState<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends ConsumerState<FeedScreen> {
  String? _confirmation;

  Future<void> _openExitSheet(String farmId, List<StockLine> lines) async {
    final message = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => FeedExitSheet(farmId: farmId, lines: lines),
    );

    if (!mounted || message == null) return;
    setState(() => _confirmation = message);
  }

  @override
  Widget build(BuildContext context) {
    return CurrentFarmGuard(builder: (context, farmId) => _body(farmId));
  }

  Widget _body(String farmId) {
    final stock = ref.watch(feedStockProvider(farmId));

    return stock.when(
      loading: () => const WoussonLoader(message: 'Chargement de l aliment'),
      // L'ECHEC EST PLEINE PAGE, et c'est voulu. Sans la liste des articles
      // d'aliment, il n'y a ni nom a mettre sur l'historique ni choix a
      // proposer dans la saisie : l'onglet n'a plus rien a offrir.
      error: (error, _) => WoussonErrorState(
        title: 'Aliment indisponible',
        description:
            'La liste des aliments n a pas pu etre lue. Verifiez votre '
            'connexion, puis reessayez.',
        details: '$error',
        onRetry: () => ref.invalidate(feedStockProvider(farmId)),
      ),
      data: (lines) {
        if (lines.isEmpty) {
          return const WoussonEmptyState(
            icon: Icons.grain_outlined,
            title: 'Aucun aliment en stock',
            description:
                'Le gestionnaire n a pas encore declare d article d aliment. '
                'Il n y a donc rien a sortir.',
          );
        }

        return Scaffold(
          body: RefreshIndicator(
            // Sans miroir local, c'est le seul moyen de revoir ce qu'un
            // autre appareil a saisi.
            onRefresh: () async {
              ref
                ..invalidate(feedStockProvider(farmId))
                ..invalidate(feedMovementsProvider(farmId));
              await ref.read(feedStockProvider(farmId).future);
            },
            child: ListView(
              padding: const EdgeInsets.all(WoussonSpacing.lg),
              children: <Widget>[
                if (_confirmation != null) ...<Widget>[
                  WoussonNotification.success(
                    title: 'Enregistre',
                    message: _confirmation!,
                    onDismiss: () => setState(() => _confirmation = null),
                  ),
                  const SizedBox(height: WoussonSpacing.lg),
                ],

                _ExitHistory(farmId: farmId, lines: lines),

                // Le bouton flottant recouvre la fin de la liste. Sans cet
                // espace, la derniere sortie de l'historique serait
                // illisible.
                const SizedBox(height: WoussonSpacing.xxl * 2),
              ],
            ),
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _openExitSheet(farmId, lines),
            icon: const Icon(Icons.add),
            label: const Text('Sortie'),
          ),
        );
      },
    );
  }
}

/// Historique des sorties : date, aliment, quantite.
class _ExitHistory extends ConsumerWidget {
  const _ExitHistory({required this.farmId, required this.lines});

  final String farmId;
  final List<StockLine> lines;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final movements = ref.watch(feedMovementsProvider(farmId));

    // `inventory_movements` ne porte que l'identifiant de l'article. Le nom
    // vient du stock deja lu : une requete de plus par ligne couterait un
    // aller-retour reseau pour une information qu'on a en main.
    final names = <String, String>{
      for (final line in lines) line.item.id: line.item.name,
    };
    final units = <String, String>{
      for (final line in lines) line.item.id: line.item.unit,
    };

    return WoussonCard(
      title: 'Sorties d aliment',
      subtitle: 'De la plus recente a la plus ancienne',
      child: movements.when(
        loading: () => const WoussonLoader.inline(),
        error: (error, _) => Text(
          'L historique n a pas pu etre lu. Vous pouvez tout de meme '
          'enregistrer une sortie.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: WoussonColors.blueLight,
          ),
        ),
        data: (list) {
          if (list.isEmpty) {
            return Text(
              'Aucune sortie enregistree pour le moment.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: WoussonColors.blueLight,
              ),
            );
          }

          return Column(
            children: <Widget>[
              for (final movement in list)
                Padding(
                  padding: const EdgeInsets.only(bottom: WoussonSpacing.sm),
                  child: Row(
                    children: <Widget>[
                      SizedBox(
                        width: 72,
                        child: Text(
                          _shortDate(movement.occurredOn),
                          style: theme.textTheme.bodySmall?.copyWith(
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
                              names[movement.itemId] ?? 'Aliment',
                              style: theme.textTheme.bodyMedium,
                            ),
                            // Une perte n'est pas une distribution. Les
                            // confondre ferait croire que les poules ont
                            // mange un sac tombe dans l'eau.
                            if (movement.type !=
                                InventoryMovementType.consumption)
                              Text(
                                movement.type.label,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: WoussonColors.redAccent,
                                ),
                              ),
                          ],
                        ),
                      ),
                      Text(
                        '−${movement.quantity.toStringAsFixed(0)} '
                        '${units[movement.itemId] ?? ''}',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: WoussonColors.bluePrimary,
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

  static String _shortDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}';
}
