import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../domain/farm.dart';

/// Choix de la ferme de travail.
///
/// « Ne jamais supposer qu'un utilisateur appartient a une seule ferme. »
/// Un responsable en gere souvent plusieurs, et rien dans l'interface ne
/// lui disait laquelle il regardait.
///
/// NE S'AFFICHE PAS quand il n'y a qu'une ferme : un selecteur a une seule
/// option n'est pas un choix, c'est un encombrement. La grande majorite des
/// agents terrain sont dans ce cas.
///
/// Ce widget ne decide d'aucun acces. Le perimetre vient du serveur, et RLS
/// refuserait les donnees d'une ferme hors perimetre meme si son
/// identifiant etait force ici.
class FarmSelector extends ConsumerWidget {
  const FarmSelector({this.compact = false, super.key});

  /// En barre haute de telephone, la place manque : on montre le nom seul,
  /// sans libelle ni bordure.
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final farms = ref.watch(accessibleFarmsProvider).value ?? const <Farm>[];
    final currentId = ref.watch(currentFarmIdProvider);

    if (farms.length < 2 || currentId == null) return const SizedBox.shrink();

    final current = farms.where((f) => f.id == currentId).firstOrNull;
    if (current == null) return const SizedBox.shrink();

    return PopupMenuButton<String>(
      tooltip: 'Changer de ferme',
      initialValue: current.id,
      onSelected: (farmId) =>
          ref.read(currentFarmIdProvider.notifier).select(farmId),
      itemBuilder: (context) => <PopupMenuEntry<String>>[
        for (final farm in farms)
          PopupMenuItem<String>(
            value: farm.id,
            child: Row(
              children: <Widget>[
                Icon(
                  farm.id == current.id
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  size: 18,
                  color: farm.id == current.id
                      ? WoussonColors.bluePrimary
                      : WoussonColors.blueLight,
                ),
                const SizedBox(width: WoussonSpacing.sm),
                Text(farm.name),
              ],
            ),
          ),
      ],
      child: _Trigger(name: current.name, compact: compact),
    );
  }
}

class _Trigger extends StatelessWidget {
  const _Trigger({required this.name, required this.compact});

  final String name;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const Icon(
          Icons.warehouse_outlined,
          size: 18,
          color: WoussonColors.bluePrimary,
        ),
        const SizedBox(width: WoussonSpacing.sm),
        Flexible(
          child: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium,
          ),
        ),
        const Icon(Icons.expand_more, size: 18, color: WoussonColors.blueLight),
      ],
    );

    if (compact) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: WoussonSpacing.sm),
        child: content,
      );
    }

    return Container(
      constraints: const BoxConstraints(maxWidth: 260),
      padding: const EdgeInsets.symmetric(
        horizontal: WoussonSpacing.md,
        vertical: WoussonSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: WoussonColors.blueLightest,
        borderRadius: WoussonRadius.controlBorder,
        border: Border.all(color: WoussonColors.blueLight2),
      ),
      child: content,
    );
  }
}
