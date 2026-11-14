import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/i18n/l10n.dart';
import '../../features/billing/presentation/subscription_banner.dart';
import '../../features/farms/presentation/farm_selector.dart';
import '../../features/notifications/presentation/notifications_screen.dart';
import '../../features/profile/presentation/deletion_banner.dart';
import '../../shared/widgets/brand/wousson_logo.dart';
import '../providers.dart';
import '../theme/wousson_colors.dart';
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
/// Onglet a marquer pour le chemin courant.
///
/// TROIS ETAPES, DANS CET ORDRE :
///
///   1. l'ecran EST un onglet, le cas courant ;
///   2. il declare un onglet parent, et ce role le possede, le detail
///      d'une vente reste sous Finances ;
///   3. rien de tout cela, il vient donc de « Autres fonctionnalites »,
///      qui vit sur la fiche Compte. C'est la que le marqueur se pose.
///
/// L'etape 2 depend du ROLE, pas seulement de la route : `/sales` est un
/// onglet chez le gestionnaire et un detail de Finances chez le
/// responsable. C'est pourquoi la correspondance directe passe en premier.
///
/// La derniere etape ne peut pas echouer : les quatre profils ont un
/// onglet Compte (ADR-005). Elle rend `-1` impossible, et c'est ce `-1`
/// replie sur zero qui faisait sauter le marqueur sur le premier onglet.
int _selectedTab(List<AppTab> tabs, String currentPath) {
  bool matches(AppTab tab) =>
      currentPath == tab.path || currentPath.startsWith('${tab.path}/');

  final direct = tabs.indexWhere(matches);
  if (direct >= 0) return direct;

  final parent = routeForPath(currentPath)?.parentTab;
  if (parent != null) {
    final byParent = tabs.indexWhere((tab) => tab.path == parent);
    if (byParent >= 0) return byParent;
  }

  return tabs.indexWhere((tab) => tab.path == '/account');
}

class AppShell extends ConsumerWidget {
  const AppShell({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final access = ref.watch(accessProvider);
    final tabs = tabsFor(access);
    final layout = WoussonLayout.of(MediaQuery.sizeOf(context).width);

    final currentPath = GoRouterState.of(context).uri.path;
    final selectedIndex = _selectedTab(tabs, currentPath);

    // Le titre vient du registre des routes : c'est lui qui nomme l'ecran
    // reellement affiche, y compris quand ce n'est pas celui de l'onglet
    // marque, « Ventes » sous l'onglet Finances.
    final title =
        (routeForPath(currentPath)?.title ??
                (selectedIndex >= 0 ? tabs[selectedIndex].label : null))
            ?.of(context.l10n) ??
        'Wousson';

    void goTo(int index) => context.go(tabs[index].path);

    if (tabs.isEmpty) {
      // Session valide mais aucun acces : compte suspendu, ou rattachement
      // pas encore charge.
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    // La fin d'essai et l'abonnement echu se disent au-dessus de chaque
    // ecran, dans les trois dispositions (ADR-023).
    final framed = Column(
      children: <Widget>[
        const SubscriptionBanner(),
        const DeletionBanner(),
        Expanded(child: child),
      ],
    );

    return switch (layout) {
      WoussonLayout.mobile => _MobileScaffold(
        tabs: tabs,
        selectedIndex: selectedIndex,
        title: title,
        onSelect: goTo,
        child: framed,
      ),
      WoussonLayout.tablet => _RailScaffold(
        tabs: tabs,
        selectedIndex: selectedIndex,
        title: title,
        onSelect: goTo,
        extended: false,
        child: framed,
      ),
      // Grand ecran : sidebar groupee par domaine. Ce n'est pas la meme
      // navigation que la barre basse, et c'est deliberé, voir ADR-007.
      // Le metier, lui, est identique : meme registre, meme filtrage.
      WoussonLayout.desktop => _SidebarScaffold(
        currentPath: currentPath,
        title: title,
        child: framed,
      ),
    };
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
        actions: const <Widget>[
          NotificationBell(),
          FarmSelector(compact: true),
        ],
      ),
      body: child,
      // `NavigationBar` exige au moins deux destinations.
      bottomNavigationBar: tabs.length < 2
          ? null
          : NavigationBarTheme(
              // `NavigationDestination` ne prend qu'une chaine : on ne peut
              // pas lui imposer une coupure propre comme au rail. Le seul
              // levier est la taille du texte : le plus petit libelle de
              // l'echelle fait tenir dix caracteres sur un ecran de 360 px.
              data: NavigationBarThemeData(
                labelTextStyle: WidgetStatePropertyAll(
                  Theme.of(context).textTheme.labelSmall,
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
                      icon: tabs[i].iconWidget(),
                      selectedIcon: tabs[i].iconWidget(selected: true),
                      label: tabs[i].label.of(context.l10n),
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
                  icon: tab.iconWidget(),
                  selectedIcon: tab.iconWidget(selected: true),
                  // Un libelle trop long doit se couper proprement plutot
                  // que deborder sur le contenu. Ce n'est qu'un filet : la
                  // vraie regle est qu'un libelle de navigation tient en un
                  // mot court, et un test la fait respecter.
                  label: Text(
                    tab.label.of(context.l10n),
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
    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: WoussonColors.border)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: WoussonSpacing.lg,
          // Environ 54 px : la cloche fait 48 px, trois de marge de part
          // et d'autre.
          vertical: WoussonSpacing.xs - 1,
        ),
        child: Row(
          children: <Widget>[
            Text(title, style: Theme.of(context).textTheme.titleLarge),
            const Spacer(),
            const NotificationBell(),
            const SizedBox(width: WoussonSpacing.sm),
            const FarmSelector(),
          ],
        ),
      ),
    );
  }
}
