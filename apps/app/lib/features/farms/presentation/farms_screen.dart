import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/i18n/l10n.dart';
import '../../../shared/widgets/wousson_badge.dart';
import '../../../shared/widgets/wousson_empty_state.dart';
import '../../../shared/widgets/wousson_error_state.dart';
import '../../../shared/widgets/wousson_icon.dart';
import '../../../shared/widgets/wousson_list_row.dart';
import '../../../shared/widgets/wousson_loader.dart';
import '../domain/farm.dart';

/// Les fermes que cet utilisateur peut lire.
///
/// SON PERIMETRE, PAS L'ANNUAIRE. La liste vient de `accessibleFarms()`,
/// donc de ce que les politiques RLS laissent passer : un responsable voit
/// les fermes de SON organisation, jamais celles du voisin. Aucun filtre
/// n'est pose ici, l'ajouter laisserait croire que c'est lui qui protege,
/// et masquerait une faille de policy au lieu de la reveler.
///
/// LA FERME COURANTE EST MARQUEE. C'est elle que lisent tous les autres
/// ecrans ; sans ce reperage, un responsable a deux fermes ne saurait pas
/// laquelle il consulte depuis l'onglet Effectif.
///
/// PAS D'OUVERTURE DE FERME ICI, ET PLUS AUCUN DROIT DE LE FAIRE.
/// `farms.create` a ete retire au responsable, cote matrice comme cote
/// policy : le droit existait sans le geste, aucun ecran ne le proposait.
///
/// LA DECISION EST PRISE, ce n'est plus une etape en attente. Une ferme
/// neuve doit etre MISE EN SERVICE, effectif de depart, perimetre,
/// membres, sans quoi elle entre dans les moyennes de l'organisation
/// avec un effectif nul et un taux de ponte inexistant. Ce n'est pas un
/// formulaire a deux champs, et c'est Wousson qui s'en charge depuis sa
/// console.
///
/// Le responsable garde `farms.update` : renommer sa ferme et corriger son
/// adresse sont ses affaires.
class FarmsScreen extends ConsumerWidget {
  const FarmsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final farms = ref.watch(accessibleFarmsProvider);
    final currentFarmId = ref.watch(currentFarmIdProvider);

    return farms.when(
      loading: () => WoussonLoader(message: context.l10n.farmsLoading),
      error: (error, _) => WoussonErrorState(
        title: context.l10n.farmsUnavailableTitle,
        description: context.l10n.farmsUnavailableDescription,
        details: '$error',
        onRetry: () => ref.invalidate(accessibleFarmsProvider),
      ),
      data: (list) {
        if (list.isEmpty) {
          return WoussonEmptyState(
            glyph: WoussonGlyph.fermes,
            title: context.l10n.farmNoneTitle,
            description: context.l10n.farmsNoneDescription,
          );
        }

        return RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(accessibleFarmsProvider);
            await ref.read(accessibleFarmsProvider.future);
          },
          child: ListView(
            padding: const EdgeInsets.all(WoussonSpacing.lg),
            children: <Widget>[
              for (final farm in list) ...<Widget>[
                _FarmCard(farm: farm, isCurrent: farm.id == currentFarmId),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _FarmCard extends StatelessWidget {
  const _FarmCard({required this.farm, required this.isCurrent});

  final Farm farm;
  final bool isCurrent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return WoussonListRow(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(farm.name, style: theme.textTheme.bodyLarge),
                if (farm.location != null && farm.location!.isNotEmpty) ...[
                  const SizedBox(height: WoussonSpacing.xs),
                  Text(
                    farm.location!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: WoussonColors.textMuted,
                    ),
                  ),
                ],
              ],
            ),
          ),
          // Une ferme fermee n'est pas une ferme absente : elle garde son
          // historique, et le dire evite de croire a une disparition.
          if (!farm.isActive)
            WoussonBadge(
              label: context.l10n.farmClosed,
              tone: WoussonBadgeTone.pending,
            )
          else if (isCurrent)
            WoussonBadge(
              label: context.l10n.farmCurrent,
              tone: WoussonBadgeTone.positive,
            ),
        ],
      ),
    );
  }
}
