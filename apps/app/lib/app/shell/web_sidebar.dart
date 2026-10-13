import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/i18n/l10n.dart';
import '../../core/permissions/access_control.dart';
import '../../core/permissions/permissions.dart';
import '../../shared/widgets/brand/wousson_logo.dart';
import '../providers.dart';
import '../theme/wousson_colors.dart';
import '../theme/wousson_theme.dart';
import 'navigation_groups.dart';
import 'navigation_layout.dart';
import 'profile_menu.dart';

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

  static const double expandedWidth = 208;
  static const double collapsedWidth = 76;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final access = ref.watch(accessProvider);
    final groups = groupsFor(access);
    // LE SELECTEUR DE FERME N'EST PAS ICI. Il vit dans la barre haute, ou
    // il figure pour toutes les largeurs (`app_shell.dart`). La sidebar en
    // portait un second : sur grand ecran, la meme liste apparaissait deux
    // fois a trente centimetres d'ecart, et changer de ferme d'un cote
    // laissait l'autre l'air de ne pas avoir suivi.
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOut,
      width: collapsed ? collapsedWidth : expandedWidth,
      decoration: const BoxDecoration(
        color: WoussonColors.bluePrimary,
        border: Border(right: BorderSide(color: WoussonColors.bluePrimary)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _Header(collapsed: collapsed, onToggle: onToggle),
          const Divider(height: 1, color: WoussonColors.blueDivider),

          // La ferme de travail reste lisible en permanence : le role seul
          // ne determine pas l'acces, le perimetre compte aussi. Un
          // responsable qui gere deux fermes doit voir laquelle il regarde
          // sans avoir a le deviner des donnees.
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

                // PARAMETRES, AIDE ET LEGAL SONT DANS LE MENU DU PROFIL.
                // Ils occupaient huit lignes de barre pour des pages qu'on
                // ouvre rarement, et le menu les met a un clic.
                if (access.can(sidebarProfileEntry.permission)) ...<Widget>[
                  const _Rule(),
                  ProfileMenuButton(collapsed: collapsed),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Le profil, dernier de la barre.
const AppTab sidebarProfileEntry = AppTab(
  path: '/account',
  label: NavLabel.myProfile,
  icon: Icons.person_outline,
  selectedIcon: Icons.person,
  glyph: WoussonGlyph.monProfil,
  permission: Permissions.profileRead,
);

/// Tout ce que la barre propose, pour les controles de coherence.
///
/// LE MENU DU PROFIL EN FAIT PARTIE. Ses entrees ne sont pas des lignes de
/// barre, mais elles sont atteignables en un clic depuis elle : les
/// omettre ferait passer Parametres pour un ecran perdu.
Set<String> sidebarPathsFor(AccessControl access) => <String>{
  for (final group in groupsFor(access))
    for (final entry in group.entries) entry.path,
  if (access.can(sidebarProfileEntry.permission)) ...<String>[
    sidebarProfileEntry.path,
    for (final block in profileMenuBlocks)
      for (final entry in block)
        if (entry.action case OpenRoute(:final route)) route,
  ],
};

/// Un filet de separation, aux memes marges que les entrees.
class _Rule extends StatelessWidget {
  const _Rule();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(
      horizontal: WoussonSpacing.md,
      vertical: WoussonSpacing.sm,
    ),
    child: Divider(height: 1, color: WoussonColors.blueDivider),
  );
}

class _Header extends StatelessWidget {
  const _Header({required this.collapsed, required this.onToggle});

  final bool collapsed;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final toggle = IconButton(
      onPressed: onToggle,
      tooltip: collapsed
          ? context.l10n.navExpandMenu
          : context.l10n.navCollapseMenu,
      iconSize: 20,
      icon: Icon(
        collapsed ? Icons.chevron_right : Icons.chevron_left,
        color: WoussonColors.blueLight,
      ),
    );

    // REPLIE, LA MARQUE PASSE AU-DESSUS DU BOUTON.
    //
    // Cote a cote, ils se partageaient 44 px, 76 px de barre moins les
    // marges, dont le bouton en prenait quarante a lui seul. Il restait
    // quatre pixels a la marque, qui s'ecrasait jusqu'a disparaitre.
    //
    // L'un sous l'autre, chacun a la largeur entiere. La barre gagne une
    // trentaine de pixels en hauteur, ce qui ne coute rien : c'est
    // justement l'etat ou l'on a de la place verticale.
    if (collapsed) {
      return Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: WoussonSpacing.sm,
          vertical: WoussonSpacing.md,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const WoussonLogo.mark(
              height: 28,
              tone: WoussonLogoTone.white,
              applyClearSpace: false,
            ),
            const SizedBox(height: WoussonSpacing.xs),
            toggle,
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(WoussonSpacing.md),
      child: Row(
        children: <Widget>[
          const Expanded(
            child: WoussonLogo.horizontal(
              height: 24,
              tone: WoussonLogoTone.white,
              applyClearSpace: false,
            ),
          ),
          toggle,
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
        // illisibles. Le groupe sans titre, en tete, n'a ni l'un ni l'autre.
        if (group.label case final label?)
          collapsed
              ? const Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: WoussonSpacing.md,
                    vertical: WoussonSpacing.sm,
                  ),
                  child: Divider(height: 1, color: WoussonColors.blueDivider),
                )
              : Padding(
                  padding: const EdgeInsets.fromLTRB(
                    WoussonSpacing.md,
                    WoussonSpacing.md,
                    WoussonSpacing.md,
                    WoussonSpacing.xs,
                  ),
                  child: Text(
                    label.of(context.l10n),
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: WoussonColors.blueLight,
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

    final icon = entry.iconWidget(
      selected: selected,
      size: 20,
      color: selected ? WoussonColors.white : WoussonColors.blueLight,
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
          icon,
          if (!collapsed) ...<Widget>[
            const SizedBox(width: WoussonSpacing.sm),
            Expanded(
              child: Text(
                entry.label.of(context.l10n),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: selected
                      ? WoussonColors.white
                      : WoussonColors.blueLightest,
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
        color: selected ? WoussonColors.blueSelected : Colors.transparent,
        borderRadius: WoussonRadius.controlBorder,
        child: InkWell(
          onTap: () => context.go(entry.path),
          borderRadius: WoussonRadius.controlBorder,
          child: collapsed
              ? Tooltip(message: entry.label.of(context.l10n), child: row)
              : row,
        ),
      ),
    );
  }
}
