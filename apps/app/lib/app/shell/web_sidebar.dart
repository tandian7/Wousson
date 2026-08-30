import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/farms/presentation/farm_selector.dart';
import '../../shared/widgets/brand/wousson_logo.dart';
import '../providers.dart';
import '../theme/wousson_colors.dart';
import '../theme/wousson_theme.dart';
import 'navigation_groups.dart';
import 'navigation_layout.dart';

/// Navigation laterale des grands ecrans.
///
/// Voir `docs/architecture/ADR-007-navigation-web-groupee.md`. Elle lit le
/// meme registre de routes que la barre basse et le rail, et applique le
/// meme filtrage : `access.can(route.permission)`. Il n'y a pas de systeme
/// de permissions propre au Web.
///
/// Aucune valeur visuelle n'est ecrite ici : espacements, rayons et
/// couleurs viennent des tokens de `docs/design-system.md`.
class WebSidebar extends ConsumerWidget {
  const WebSidebar({
    required this.currentPath,
    required this.collapsed,
    required this.onToggle,
    super.key,
  });

  final String currentPath;
  final bool collapsed;
  final VoidCallback onToggle;

  static const double expandedWidth = 264;
  static const double collapsedWidth = 76;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groups = groupsFor(ref.watch(accessProvider));

    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOut,
      width: collapsed ? collapsedWidth : expandedWidth,
      decoration: const BoxDecoration(
        color: WoussonColors.blueLightest,
        border: Border(right: BorderSide(color: WoussonColors.blueLight2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _Header(collapsed: collapsed, onToggle: onToggle),
          const Divider(height: 1, color: WoussonColors.blueLight2),

          // La ferme de travail reste lisible en permanence : le role seul
          // ne determine pas l'acces, le perimetre compte aussi. Un
          // responsable qui gere deux fermes doit voir laquelle il regarde
          // sans avoir a le deviner des donnees.
          if (!collapsed) ...<Widget>[
            const Padding(
              padding: EdgeInsets.symmetric(
                horizontal: WoussonSpacing.sm,
                vertical: WoussonSpacing.sm,
              ),
              child: Align(
                alignment: Alignment.centerLeft,
                child: FarmSelector(),
              ),
            ),
            const Divider(height: 1, color: WoussonColors.blueLight2),
          ],

          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: WoussonSpacing.sm),
              children: <Widget>[
                for (final group in groups)
                  _Group(
                    group: group,
                    collapsed: collapsed,
                    currentPath: currentPath,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.collapsed, required this.onToggle});

  final bool collapsed;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(WoussonSpacing.md),
      child: Row(
        children: <Widget>[
          if (collapsed)
            const Expanded(
              child: Center(
                child: WoussonLogo.mark(height: 28, applyClearSpace: false),
              ),
            )
          else
            const Expanded(
              child: WoussonLogo.horizontal(height: 26, applyClearSpace: false),
            ),
          IconButton(
            onPressed: onToggle,
            tooltip: collapsed ? 'Deployer le menu' : 'Reduire le menu',
            iconSize: 20,
            icon: Icon(
              collapsed ? Icons.chevron_right : Icons.chevron_left,
              color: WoussonColors.blueLight,
            ),
          ),
        ],
      ),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({
    required this.group,
    required this.collapsed,
    required this.currentPath,
  });

  final NavigationGroup group;
  final bool collapsed;
  final String currentPath;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Replie, on remplace le titre par un filet : garder les mots
        // obligerait a elargir la barre, et les abreger les rendrait
        // illisibles.
        if (group.label.isNotEmpty)
          collapsed
              ? const Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: WoussonSpacing.md,
                    vertical: WoussonSpacing.sm,
                  ),
                  child: Divider(height: 1, color: WoussonColors.blueLight2),
                )
              : Padding(
                  padding: const EdgeInsets.fromLTRB(
                    WoussonSpacing.md,
                    WoussonSpacing.md,
                    WoussonSpacing.md,
                    WoussonSpacing.xs,
                  ),
                  child: Text(
                    group.label.toUpperCase(),
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: WoussonColors.blueLight,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),

        for (final entry in group.entries)
          _Entry(
            entry: entry,
            collapsed: collapsed,
            // Egalite stricte ou prefixe de segment : sans le `/`,
            // `/account` s'allumerait aussi sur `/accounting`.
            selected:
                currentPath == entry.path ||
                currentPath.startsWith('${entry.path}/'),
          ),
      ],
    );
  }
}

class _Entry extends ConsumerWidget {
  const _Entry({
    required this.entry,
    required this.collapsed,
    required this.selected,
  });

  final AppTab entry;
  final bool collapsed;
  final bool selected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);

    final count = switch (entry.badge) {
      AppTabBadge.none => 0,
      // Voir ADR-005 : branche sur le decompte reel une fois les seuils de
      // stock et les creances implementes. Aucun badge plutot qu'un faux.
      AppTabBadge.alerts => 0,
    };

    final icon = Icon(
      selected ? entry.selectedIcon : entry.icon,
      size: 20,
      color: selected ? WoussonColors.bluePrimary : WoussonColors.blueLight,
    );

    final row = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: WoussonSpacing.sm,
        vertical: WoussonSpacing.sm + WoussonSpacing.xs,
      ),
      child: Row(
        mainAxisAlignment: collapsed
            ? MainAxisAlignment.center
            : MainAxisAlignment.start,
        children: <Widget>[
          count == 0 ? icon : Badge.count(count: count, child: icon),
          if (!collapsed) ...<Widget>[
            const SizedBox(width: WoussonSpacing.sm),
            Expanded(
              child: Text(
                entry.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: selected
                      ? WoussonColors.bluePrimary
                      : WoussonColors.neutralInk,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ),
          ],
        ],
      ),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: WoussonSpacing.sm,
        vertical: 1,
      ),
      child: Material(
        color: selected ? WoussonColors.white : Colors.transparent,
        borderRadius: WoussonRadius.controlBorder,
        child: InkWell(
          onTap: () => context.go(entry.path),
          borderRadius: WoussonRadius.controlBorder,
          child: collapsed ? Tooltip(message: entry.label, child: row) : row,
        ),
      ),
    );
  }
}
