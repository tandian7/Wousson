import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/i18n/l10n.dart';
import '../../../shared/widgets/wousson_card.dart';
import '../../../shared/widgets/wousson_loader.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../../farms/presentation/current_farm_guard.dart';
import '../../onboarding/presentation/first_steps_card.dart';
import 'collection_labels.dart';
import 'collection_providers.dart';
import 'collection_sheet.dart';

/// Collecte : ce qui a ete compte, et le geste pour compter.
///
/// L'ECRAN SE LIT, LA SAISIE S'OUVRE. Meme forme que l'onglet Aliment, et
/// pour la meme raison : le formulaire occupait l'ecran entier, si bien que
/// le gestionnaire arrivait sur des compteurs a zero sans voir ce qu'il
/// avait compte les jours precedents. Or c'est ce voisinage qui lui dit si
/// sa journee est normale.
///
/// Le bouton « Collecte » ouvre le formulaire par-dessus. Le choix de la
/// journee, le rattrapage, le taux de ponte en direct et le refus d'une
/// seconde saisie vivent dans la feuille, ou ils ont un sens.
///
/// UNE PAR FERME ET PAR JOUR (ADR-009), sans contrainte d'horaire :
/// on ramasse quand on ramasse. La regle est tenue par la contrainte
/// `egg_collections_one_per_day`, pas par cet ecran.
///
/// QUI SAISIT : le gestionnaire, et lui seul. `production.create` avait ete
/// ouvert au responsable le temps d'une ADR, puis repris : partager le
/// geste rendait indiscernable qui avait reellement compte.
///
/// LIT SUPABASE (ADR-008). Sans reseau, l'ecran ne montre rien et le dit.
class CollectionScreen extends ConsumerStatefulWidget {
  const CollectionScreen({super.key});

  @override
  ConsumerState<CollectionScreen> createState() => _CollectionScreenState();
}

class _CollectionScreenState extends ConsumerState<CollectionScreen> {
  String? _confirmation;

  Future<void> _openSheet(String farmId) async {
    final message = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => CollectionSheet(farmId: farmId),
    );

    if (!mounted || message == null) return;
    setState(() => _confirmation = message);
  }

  @override
  Widget build(BuildContext context) {
    return CurrentFarmGuard(builder: (context, farmId) => _body(farmId));
  }

  Widget _body(String farmId) {
    return Scaffold(
      body: RefreshIndicator(
        // Sans miroir local, c'est le seul moyen de revoir ce qu'un autre
        // appareil a saisi.
        onRefresh: () async {
          ref.invalidate(recentCollectionsProvider(farmId));
          await ref.read(recentCollectionsProvider(farmId).future);
        },
        child: ListView(
          padding: const EdgeInsets.all(WoussonSpacing.lg),
          children: <Widget>[
            if (_confirmation != null) ...<Widget>[
              WoussonNotification.success(
                title: context.l10n.prodRecorded,
                message: _confirmation!,
                onDismiss: () => setState(() => _confirmation = null),
              ),
              const SizedBox(height: WoussonSpacing.lg),
            ],

            // Une ferme neuve : cheptel de depart et premiere collecte
            // (ADR-023). La carte disparait quand les deux existent.
            FirstStepsCard(
              farmId: farmId,
              onRecordCollection: () => _openSheet(farmId),
            ),

            _RecentCollections(farmId: farmId),

            // Le bouton flottant recouvre la fin de la liste. Sans cet
            // espace, la derniere ligne serait illisible.
            const SizedBox(height: WoussonSpacing.xxl * 2),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openSheet(farmId),
        icon: const Icon(Icons.add),
        label: Text(context.l10n.navCollection),
      ),
    );
  }
}

/// Les dernieres journees comptees.
///
/// LE DETAIL EST LA, pas seulement le total. « 907 oeufs » ne dit pas si la
/// journee a ete bonne ; « 30 alveoles et 7 oeufs, 4 casses » se compare a
/// ce qu'on a dans les mains.
class _RecentCollections extends ConsumerWidget {
  const _RecentCollections({required this.farmId});

  final String farmId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final recent = ref.watch(recentCollectionsProvider(farmId));

    return WoussonCard(
      title: context.l10n.navCollections,
      subtitle: context.l10n.prodCollectionsSubtitle,
      child: recent.when(
        loading: () => const WoussonLoader.inline(),
        error: (error, _) => Text(
          context.l10n.prodHistoryUnreadable,
          style: theme.textTheme.bodySmall?.copyWith(
            color: WoussonColors.textMuted,
          ),
        ),
        data: (list) {
          if (list.isEmpty) {
            return Text(
              context.l10n.prodNoCollectionYet,
              style: theme.textTheme.bodySmall?.copyWith(
                color: WoussonColors.textMuted,
              ),
            );
          }

          return Column(
            children: <Widget>[
              for (final collection in list)
                Padding(
                  padding: const EdgeInsets.only(bottom: WoussonSpacing.sm),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      SizedBox(
                        width: 72,
                        child: Text(
                          _shortDate(collection.collectionDate),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: WoussonColors.textMuted,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Text(
                              eggCount(collection.totalEggs, context.l10n),
                              style: theme.textTheme.bodyMedium,
                            ),
                            Text(
                              context.l10n.prodTraysAndUnits(
                                collection.trays,
                                collection.units,
                              ),
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: WoussonColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Un oeuf casse EST produit : il compte dans le taux
                      // de ponte, mais pas dans ce qui se vend. Il se lit
                      // donc a part, jamais deduit du total en silence.
                      if (collection.broken + collection.dirty > 0)
                        Text(
                          context.l10n.prodLost(
                            collection.broken + collection.dirty,
                          ),
                          style: theme.textTheme.bodySmall?.copyWith(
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

  static String _shortDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}';
}
