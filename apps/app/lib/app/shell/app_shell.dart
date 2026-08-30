import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/farms/presentation/farm_selector.dart';
import '../../shared/widgets/brand/wousson_logo.dart';
import '../providers.dart';
import '../theme/wousson_theme.dart';
import 'navigation_layout.dart';
import 'shell_routes.dart';
import 'web_sidebar.dart';

/// Coquille de l'application.
///
/// `docs/architecture.md` impose trois comportements de navigation. Le
/// metier reste identique quelle que soit la taille d'ecran : seule
/// l'interface change, et c'est le seul endroit du projet qui en decide.
///
///   mobile    navigation basse
///   tablette  rail lateral compact
///   desktop   barre laterale et contenu large
///
/// Les onglets viennent de `navigation_layout.dart` : cinq par role, dans
/// un ordre fixe. Voir ADR-005.
class AppShell extends ConsumerWidget {
  const AppShell({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final access = ref.watch(accessProvider);
    final tabs = tabsFor(access);
    final layout = WoussonLayout.of(MediaQuery.sizeOf(context).width);

    final currentPath = GoRouterState.of(context).uri.path;
    final selectedIndex = tabs.indexWhere(
      (tab) =>
          currentPath == tab.path || currentPath.startsWith('${tab.path}/'),
    );

    // Un ecran atteint hors de la barre — `/users` depuis l'onglet Compte
    // d'un responsable — n'appartient a aucun onglet. Le titre vient alors
    // du registre des routes, et aucun onglet n'est marque actif.
    final title =
        routeForPath(currentPath)?.title ??
        (selectedIndex >= 0 ? tabs[selectedIndex].label : 'Wousson');

    void goTo(int index) => context.go(tabs[index].path);

    if (tabs.isEmpty) {
      // Session valide mais aucun acces : compte suspendu, ou rattachement
      // pas encore charge.
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return switch (layout) {
      WoussonLayout.mobile => _MobileScaffold(
        tabs: tabs,
        selectedIndex: selectedIndex,
        title: title,
        onSelect: goTo,
        child: child,
      ),
      WoussonLayout.tablet => _RailScaffold(
        tabs: tabs,
        selectedIndex: selectedIndex,
        title: title,
        onSelect: goTo,
        extended: false,
        child: child,
      ),
      // Grand ecran : sidebar groupee par domaine. Ce n'est pas la meme
      // navigation que la barre basse, et c'est deliberé -- voir ADR-007.
      // Le metier, lui, est identique : meme registre, meme filtrage.
      WoussonLayout.desktop => _SidebarScaffold(
        currentPath: currentPath,
        title: title,
        child: child,
      ),
    };
  }
}

/// Compteur a afficher sur un onglet, ou rien s'il n'y a rien a signaler.
///
/// Un badge n'apparait que sur un onglet dans tout le produit : Activite
/// chez le gestionnaire. Voir ADR-005.
class _TabIcon extends StatelessWidget {
  const _TabIcon({required this.tab, required this.selected});

  final AppTab tab;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final icon = Icon(selected ? tab.selectedIcon : tab.icon);

    final count = switch (tab.badge) {
      AppTabBadge.none => 0,
      // TODO(PRODUCTION): brancher sur le decompte reel des alertes une fois
      // les seuils de stock et les creances implementes. Zero jusque-la,
      // donc aucun badge affiche : mieux vaut aucun signal qu'un faux.
      AppTabBadge.alerts => 0,
    };

    if (count == 0) return icon;

    return Badge.count(count: count, child: icon);
  }
}

class _MobileScaffold extends StatelessWidget {
  const _MobileScaffold({
    required this.tabs,
    required this.selectedIndex,
    required this.title,
    required this.onSelect,
    required this.child,
  });

  final List<AppTab> tabs;
  final int selectedIndex;
  final String title;
  final ValueChanged<int> onSelect;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        // Le titre de l'ecran, pas la marque : sur mobile la place est
        // trop rare pour un logo qui n'apprend rien a l'utilisateur.
        title: Text(title),
        // Pas de menu de compte ici : le role, le profil et la deconnexion
        // vivent dans l'onglet Compte, et nulle part ailleurs. Deux chemins
        // vers la meme chose obligent l'utilisateur a choisir entre deux
        // portes identiques.
        //
        // Le selecteur de ferme est en mode compact : son cadre de 260 px
        // deborderait d'une barre haute de telephone, deja occupee par le
        // titre de l'ecran.
        actions: const <Widget>[FarmSelector(compact: true)],
      ),
      body: child,
      // `NavigationBar` exige au moins deux destinations.
      bottomNavigationBar: tabs.length < 2
          ? null
          : NavigationBarTheme(
              // `NavigationDestination` ne prend qu'une chaine : on ne peut
              // pas lui imposer une coupure propre comme au rail. Le seul
              // levier est la taille du texte. Un point de moins suffit a
              // faire tenir dix caracteres sur un ecran de 360 px, sans
              // descendre sous le seuil de lisibilite.
              data: NavigationBarThemeData(
                labelTextStyle: WidgetStateProperty.resolveWith(
                  (states) =>
                      (Theme.of(context).textTheme.labelMedium ??
                              const TextStyle(fontSize: 12))
                          .copyWith(fontSize: 11),
                ),
              ),
              child: NavigationBar(
                // `NavigationBar` refuse un index hors bornes. Un ecran hors
                // barre n'en marque donc aucun comme actif, ce que Material
                // n'exprime pas : on retombe sur le premier plutot que de
                // planter.
                selectedIndex: selectedIndex < 0 ? 0 : selectedIndex,
                onDestinationSelected: onSelect,
                destinations: <Widget>[
                  for (var i = 0; i < tabs.length; i++)
                    NavigationDestination(
                      icon: _TabIcon(tab: tabs[i], selected: false),
                      selectedIcon: _TabIcon(tab: tabs[i], selected: true),
                      label: tabs[i].label,
                    ),
                ],
              ),
            ),
    );
  }
}

/// Mise en page des grands ecrans : navigation a gauche, contenu a droite.
class _SidebarScaffold extends ConsumerWidget {
  const _SidebarScaffold({
    required this.currentPath,
    required this.title,
    required this.child,
  });

  final String currentPath;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final collapsed = ref.watch(sidebarCollapsedProvider);

    return Scaffold(
      body: Row(
        children: <Widget>[
          WebSidebar(
            currentPath: currentPath,
            collapsed: collapsed,
            onToggle: () =>
                ref.read(sidebarCollapsedProvider.notifier).toggle(),
          ),
          Expanded(
            child: Column(
              children: <Widget>[
                _DesktopHeader(title: title),
                const Divider(height: 1),
                Expanded(child: child),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RailScaffold extends StatelessWidget {
  const _RailScaffold({
    required this.tabs,
    required this.selectedIndex,
    required this.title,
    required this.onSelect,
    required this.extended,
    required this.child,
  });

  final List<AppTab> tabs;
  final int selectedIndex;
  final String title;
  final ValueChanged<int> onSelect;
  final bool extended;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // Meme contrainte que la barre basse : `NavigationRail` refuse une
    // liste de moins de deux destinations.
    if (tabs.length < 2) {
      return Scaffold(
        body: Column(
          children: <Widget>[
            _DesktopHeader(title: title),
            const Divider(height: 1),
            Expanded(child: child),
          ],
        ),
      );
    }

    return Scaffold(
      body: Row(
        children: <Widget>[
          NavigationRail(
            extended: extended,
            // 72 px par defaut, ce qui coupe des le neuvieme caractere en
            // mode compact. Les libelles sont deja tenus courts par test ;
            // cette marge evite qu'un mot de dix caracteres touche les
            // bords.
            minWidth: 84,
            minExtendedWidth: 220,
            selectedIndex: selectedIndex < 0 ? 0 : selectedIndex,
            onDestinationSelected: onSelect,
            leading: Padding(
              padding: const EdgeInsets.symmetric(vertical: WoussonSpacing.lg),
              child: extended
                  ? const WoussonLogo.horizontal(
                      height: 28,
                      applyClearSpace: false,
                    )
                  : const WoussonLogo.mark(height: 28, applyClearSpace: false),
            ),
            destinations: <NavigationRailDestination>[
              for (final tab in tabs)
                NavigationRailDestination(
                  icon: _TabIcon(tab: tab, selected: false),
                  selectedIcon: _TabIcon(tab: tab, selected: true),
                  // Un libelle trop long doit se couper proprement plutot
                  // que deborder sur le contenu. Ce n'est qu'un filet : la
                  // vraie regle est qu'un libelle de navigation tient en un
                  // mot court, et un test la fait respecter.
                  label: Text(
                    tab.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                  ),
                ),
            ],
          ),
          const VerticalDivider(width: 1),
          Expanded(
            child: Column(
              children: <Widget>[
                _DesktopHeader(title: title),
                const Divider(height: 1),
                Expanded(child: child),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DesktopHeader extends StatelessWidget {
  const _DesktopHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: WoussonSpacing.lg,
        vertical: WoussonSpacing.md,
      ),
      child: Row(
        children: <Widget>[
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          const Spacer(),
          const FarmSelector(),
        ],
      ),
    );
  }
}
