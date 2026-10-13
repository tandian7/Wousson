import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/i18n/l10n.dart';
import '../../../shared/widgets/wousson_icon.dart';
import '../domain/farm.dart';

/// Choix de la ferme de travail.
///
/// « Ne jamais supposer qu'un utilisateur appartient a une seule ferme. »
/// Un responsable en gere souvent plusieurs, et rien dans l'interface ne
/// lui disait laquelle il regardait.
///
/// NE S'AFFICHE PAS quand il n'y a qu'une ferme : un selecteur a une seule
/// option n'est pas un choix, c'est un encombrement. La grande majorite des
/// gestionnaires sont dans ce cas.
///
/// Ce widget ne decide d'aucun acces. Le perimetre vient du serveur, et RLS
/// refuserait les donnees d'une ferme hors perimetre meme si son
/// identifiant etait force ici.
/// Y a-t-il une ferme a choisir ?
///
/// UNE SEULE REGLE, DEUX LECTEURS. Le selecteur s'en sert pour disparaitre,
/// la sidebar pour ne pas encadrer un vide : elle posait un filet au-dessus
/// et un en dessous, et une ferme unique laissait les deux filets colles
/// l'un a l'autre.
///
/// Ecrire la condition aux deux endroits les aurait laisses diverger le
/// jour ou elle change.
final hasFarmChoiceProvider = Provider<bool>((ref) {
  final farms = ref.watch(accessibleFarmsProvider).value ?? const <Farm>[];
  return farms.length >= 2 && ref.watch(currentFarmIdProvider) != null;
});

class FarmSelector extends ConsumerWidget {
  const FarmSelector({this.compact = false, super.key});

  /// En barre haute de telephone, la place manque : on montre le nom seul,
  /// sans libelle ni bordure.
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(hasFarmChoiceProvider)) return const SizedBox.shrink();

    final farms = ref.watch(accessibleFarmsProvider).value ?? const <Farm>[];
    final currentId = ref.watch(currentFarmIdProvider);

    final current = farms.where((f) => f.id == currentId).firstOrNull;
    if (current == null) return const SizedBox.shrink();

    return PopupMenuButton<String>(
      tooltip: context.l10n.farmChange,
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
                      : WoussonColors.textMuted,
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
        const WoussonIcon(
          WoussonGlyph.fermes,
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
        const Icon(Icons.expand_more, size: 18, color: WoussonColors.textMuted),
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
        color: WoussonColors.white,
        borderRadius: WoussonRadius.controlBorder,
        border: Border.all(color: WoussonColors.border),
      ),
      child: content,
    );
  }
}
