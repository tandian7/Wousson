import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/i18n/l10n.dart';
import '../../../core/permissions/permissions.dart';
import '../../../shared/widgets/wousson_card.dart';
import '../../demo/presentation/demo_banner.dart';
import '../../livestock/presentation/initial_arrival_sheet.dart';
import '../../livestock/presentation/livestock_providers.dart';
import '../../production/presentation/collection_providers.dart';

/// Les premiers pas d'une ferme neuve (ADR-023).
///
/// RIEN N'EST STOCKE. Chaque etape se lit dans ce qui existe : un cheptel
/// de depart, une premiere collecte. La carte disparait quand les deux sont
/// en base, et revient si l'une manque, ce qui n'arrive que dans une ferme
/// qui n'a jamais rien saisi. Aucun « termine » qu'un ecran declarerait.
///
/// CHAQUE ETAPE OUVRE UN GESTE QUI EXISTE DEJA, la feuille de mise en place
/// et celle de la collecte, sans chemin propre a l'accueil.
class FirstStepsCard extends ConsumerWidget {
  const FirstStepsCard({
    required this.farmId,
    required this.onRecordCollection,
    super.key,
  });

  final String farmId;

  /// Ouvre la feuille de collecte de l'ecran qui porte la carte.
  final VoidCallback onRecordCollection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final population = ref.watch(farmPopulationProvider(farmId)).value;
    final collections = ref.watch(recentCollectionsProvider(farmId)).value;
    final access = ref.watch(accessProvider);

    // Tant que l'une des deux lectures manque, on ne dit rien : annoncer
    // « aucun cheptel » a une ferme dont la lecture n'est pas revenue
    // serait faux.
    if (population == null || collections == null) {
      return const SizedBox.shrink();
    }

    final hasFlock = population.hasLayerHistory || population.hasChickHistory;
    final hasCollection = collections.isNotEmpty;
    if (hasFlock && hasCollection) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: WoussonSpacing.lg),
      child: WoussonCard(
        title: context.l10n.firstStepsTitle,
        subtitle: context.l10n.firstStepsSubtitle,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _Step(
              number: 1,
              label: context.l10n.firstStepsFlock,
              done: hasFlock,
              onTap: access.can(Permissions.livestockMovementCreate)
                  ? () => showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      builder: (_) => InitialArrivalSheet(farmId: farmId),
                    )
                  : null,
            ),
            _Step(
              number: 2,
              label: context.l10n.firstStepsCollection,
              done: hasCollection,
              onTap: onRecordCollection,
            ),
            if (access.can(Permissions.invitationsManage))
              _Step(
                number: 3,
                label: context.l10n.firstStepsTeam,
                done: false,
                optional: true,
                onTap: () => context.go('/users'),
              ),
            const SizedBox(height: WoussonSpacing.sm),
            Text(
              context.l10n.demoHint,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: WoussonSpacing.sm),
            const DemoEntryButton(),
          ],
        ),
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({
    required this.number,
    required this.label,
    required this.done,
    required this.onTap,
    this.optional = false,
  });

  final int number;
  final String label;
  final bool done;
  final bool optional;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        radius: 14,
        backgroundColor: done
            ? WoussonColors.bluePrimary
            : WoussonColors.blueLight2,
        child: done
            ? const Icon(Icons.check, size: 16, color: WoussonColors.white)
            : Text('$number', style: theme.textTheme.labelMedium),
      ),
      title: Text(
        label,
        style: theme.textTheme.bodyLarge?.copyWith(
          decoration: done ? TextDecoration.lineThrough : null,
        ),
      ),
      subtitle: optional
          ? Text(
              context.l10n.firstStepsOptional,
              style: theme.textTheme.bodySmall?.copyWith(
                color: WoussonColors.blueLight,
              ),
            )
          : null,
      trailing: done || onTap == null ? null : const Icon(Icons.chevron_right),
      onTap: done ? null : onTap,
    );
  }
}
