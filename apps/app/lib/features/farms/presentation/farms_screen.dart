import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../shared/widgets/wousson_badge.dart';
import '../../../shared/widgets/wousson_card.dart';
import '../../../shared/widgets/wousson_empty_state.dart';
import '../../../shared/widgets/wousson_error_state.dart';
import '../../../shared/widgets/wousson_loader.dart';
import '../domain/farm.dart';

/// Les fermes que cet utilisateur peut lire.
///
/// SON PERIMETRE, PAS L'ANNUAIRE. La liste vient de `accessibleFarms()`,
/// donc de ce que les politiques RLS laissent passer : un responsable voit
/// les fermes de SON organisation, jamais celles du voisin. Aucun filtre
/// n'est pose ici -- l'ajouter laisserait croire que c'est lui qui protege,
/// et masquerait une faille de policy au lieu de la reveler.
///
/// LA FERME COURANTE EST MARQUEE. C'est elle que lisent tous les autres
/// ecrans ; sans ce reperage, un responsable a deux fermes ne saurait pas
/// laquelle il consulte depuis l'onglet Effectif.
///
/// PAS D'OUVERTURE DE FERME ICI. `farms.create` est accorde au responsable
/// et PostgreSQL l'autorise, mais ouvrir une ferme engage l'organisation
/// pour des annees : c'est un acte de structure, pose une fois. Il se fait
/// depuis la console de la plateforme, ou il a un accompagnement.
///
/// TODO(PRODUCTION): l'ouverture de ferme cote client. Elle suppose de
/// trancher qui la declenche et ce qu'elle initialise -- au minimum un
/// arrivage, sans lequel la ferme est un objet vide qui fausse les moyennes
/// de l'organisation.
class FarmsScreen extends ConsumerWidget {
  const FarmsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final farms = ref.watch(accessibleFarmsProvider);
    final currentFarmId = ref.watch(currentFarmIdProvider);

    return farms.when(
      loading: () => const WoussonLoader(message: 'Chargement des fermes'),
      error: (error, _) => WoussonErrorState(
        title: 'Fermes indisponibles',
        description:
            'La liste des fermes n a pas pu etre lue. Verifiez votre '
            'connexion, puis reessayez.',
        details: '$error',
        onRetry: () => ref.invalidate(accessibleFarmsProvider),
      ),
      data: (list) {
        if (list.isEmpty) {
          return const WoussonEmptyState(
            icon: Icons.warehouse_outlined,
            title: 'Aucune ferme',
            description:
                'Votre organisation n a pas encore de ferme, ou aucune ne '
                'vous a ete rattachee. Contactez Wousson pour en ouvrir '
                'une.',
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
                const SizedBox(height: WoussonSpacing.md),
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

    return WoussonCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(
            Icons.warehouse_outlined,
            color: isCurrent
                ? WoussonColors.bluePrimary
                : WoussonColors.blueLight,
          ),
          const SizedBox(width: WoussonSpacing.md),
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
                      color: WoussonColors.blueLight,
                    ),
                  ),
                ],
              ],
            ),
          ),
          // Une ferme fermee n'est pas une ferme absente : elle garde son
          // historique, et le dire evite de croire a une disparition.
          if (!farm.isActive)
            const WoussonBadge(label: 'Fermee', tone: WoussonBadgeTone.pending)
          else if (isCurrent)
            const WoussonBadge(
              label: 'En cours',
              tone: WoussonBadgeTone.positive,
            ),
        ],
      ),
    );
  }
}
