import 'package:flutter/material.dart';

import '../../core/permissions/access_control.dart';
import '../../core/permissions/permissions.dart';
import 'navigation_layout.dart';

/// Un groupe de la navigation large.
///
/// Voir `docs/architecture/ADR-007-navigation-web-groupee.md`. Les groupes
/// repondent a une question differente des onglets : les onglets disent ce
/// qu'une personne fait chaque jour, les groupes disent de quoi se compose
/// le produit.
@immutable
class NavigationGroup {
  const NavigationGroup({
    required this.label,
    required this.entries,
    this.icon,
  });

  /// Titre de section. Vide pour les entrees isolees, en tete de barre.
  final String label;

  final IconData? icon;

  final List<AppTab> entries;
}

/// Composition de la navigation large, par domaine metier.
///
/// Declaree une seule fois, pour TOUS les roles : c'est la carte du
/// produit, pas celle d'un metier. Le filtrage par permission fait le reste
/// -- un agent terrain n'y verra ni finances ni utilisateurs, sans qu'aucun
/// role ne soit nomme ici.
///
/// Chaque entree pointe vers une route de `shell_routes.dart` et reprend sa
/// permission. Un test verifie les deux : une divergence produirait un lien
/// que la redirection du routeur refuserait ensuite, sans un mot.
abstract final class NavigationGroups {
  const NavigationGroups._();

  static const List<NavigationGroup> all = <NavigationGroup>[
    // Sans titre : ce sont les deux points d'entree, en tete de barre.
    NavigationGroup(
      label: '',
      entries: <AppTab>[
        AppTab(
          // Indicateurs et syntheses : c'est le responsable. « Activite »
          // porte le suivi du jour, qui est au gestionnaire. Les deux
          // partageaient `dashboard.read` et apparaissaient donc chez les
          // deux roles, pour le meme droit.
          path: '/dashboard',
          label: 'Accueil',
          icon: Icons.dashboard_outlined,
          selectedIcon: Icons.dashboard,
          permission: Permissions.reportsRead,
        ),
        AppTab(
          path: '/activity',
          label: 'Activite',
          icon: Icons.notifications_outlined,
          selectedIcon: Icons.notifications,
          permission: Permissions.dashboardRead,
          badge: AppTabBadge.alerts,
        ),
      ],
    ),

    NavigationGroup(
      label: 'Cheptel',
      icon: Icons.pets_outlined,
      entries: <AppTab>[
        AppTab(
          // « Effectif » et non « Lots » : la ferme porte le cheptel, il
          // n'y a plus de lot a lister. Voir ADR-009.
          path: '/livestock',
          label: 'Effectif',
          icon: Icons.pets_outlined,
          selectedIcon: Icons.pets,
          permission: Permissions.livestockRead,
        ),
        AppTab(
          path: '/arrivals',
          label: 'Arrivages',
          icon: Icons.move_to_inbox_outlined,
          selectedIcon: Icons.move_to_inbox,
          permission: Permissions.livestockMovementCreate,
        ),
        AppTab(
          path: '/movements',
          label: 'Mouvements',
          icon: Icons.swap_horiz_outlined,
          selectedIcon: Icons.swap_horiz,
          permission: Permissions.livestockMovementCreate,
        ),
      ],
    ),

    NavigationGroup(
      label: 'Production',
      icon: Icons.egg_outlined,
      entries: <AppTab>[
        AppTab(
          path: '/production',
          label: 'Ponte',
          icon: Icons.show_chart_outlined,
          selectedIcon: Icons.show_chart,
          // Les STATISTIQUES de ponte, donc le responsable. L'agent a son
          // « Historique », qui montre ses propres saisies : ce n'est ni
          // le meme ecran ni le meme besoin.
          permission: Permissions.reportsRead,
        ),
        AppTab(
          path: '/collection',
          label: 'Collectes',
          icon: Icons.egg_outlined,
          selectedIcon: Icons.egg,
          permission: Permissions.productionCreate,
        ),
        AppTab(
          path: '/mortality',
          label: 'Mortalites',
          icon: Icons.heart_broken_outlined,
          selectedIcon: Icons.heart_broken,
          permission: Permissions.livestockMortalityCreate,
        ),
        AppTab(
          path: '/culling',
          label: 'Reformes',
          icon: Icons.outbox_outlined,
          selectedIcon: Icons.outbox,
          permission: Permissions.livestockMovementCreate,
        ),
      ],
    ),

    NavigationGroup(
      label: 'Stocks',
      icon: Icons.inventory_2_outlined,
      entries: <AppTab>[
        AppTab(
          path: '/feed',
          label: 'Aliment',
          icon: Icons.grain_outlined,
          selectedIcon: Icons.grain,
          permission: Permissions.inventoryConsume,
        ),
        AppTab(
          path: '/inventory',
          label: 'Inventaire',
          icon: Icons.inventory_2_outlined,
          selectedIcon: Icons.inventory_2,
          // `inventory.create` et non `inventory.read` : tenir l'inventaire
          // est le metier du gestionnaire. Sur la lecture seule, l'ecran
          // apparaissait aussi chez l'agent -- qui a « Aliment » pour son
          // geste quotidien -- et chez le responsable, dont les ruptures
          // remontent en alerte sur son accueil.
          permission: Permissions.inventoryCreate,
        ),
      ],
    ),

    NavigationGroup(
      label: 'Finances',
      icon: Icons.account_balance_wallet_outlined,
      entries: <AppTab>[
        AppTab(
          path: '/expenses',
          label: 'Depenses',
          icon: Icons.payments_outlined,
          selectedIcon: Icons.payments,
          permission: Permissions.financeCreate,
        ),
        AppTab(
          path: '/sales',
          label: 'Ventes',
          icon: Icons.receipt_long_outlined,
          selectedIcon: Icons.receipt_long,
          permission: Permissions.financeCreate,
        ),
        AppTab(
          path: '/receivables',
          label: 'Creances',
          icon: Icons.request_quote_outlined,
          selectedIcon: Icons.request_quote,
          permission: Permissions.financeRead,
        ),
        AppTab(
          path: '/margins',
          label: 'Marges',
          icon: Icons.trending_up_outlined,
          selectedIcon: Icons.trending_up,
          permission: Permissions.reportsRead,
        ),
      ],
    ),

    // La STRUCTURE d'une organisation : ses fermes, ses comptes.
    //
    // Separe de « Plateforme » a dessein. Un responsable client possede
    // `farms.create` sur SES fermes -- c'est dans sa matrice, et c'est
    // legitime. Les deux entrees reunies sous le titre « Plateforme » lui
    // auraient fait croire qu'il touche a la console interne de Wousson.
    // Le groupe doit nommer ce que l'utilisateur fait, pas d'ou vient le
    // droit.
    NavigationGroup(
      label: 'Organisation',
      icon: Icons.corporate_fare_outlined,
      entries: <AppTab>[
        AppTab(
          path: '/farms',
          label: 'Fermes',
          icon: Icons.warehouse_outlined,
          selectedIcon: Icons.warehouse,
          permission: Permissions.farmsCreate,
        ),
        AppTab(
          path: '/users',
          label: 'Utilisateurs',
          icon: Icons.group_outlined,
          selectedIcon: Icons.group,
          permission: Permissions.usersManage,
        ),
      ],
    ),

    // Console interne de Wousson. Aucune entree ici n'est atteignable par
    // un role client : les trois exigent `organizations.manage` ou
    // `billing.manage`, absentes des trois matrices clientes.
    NavigationGroup(
      label: 'Plateforme',
      icon: Icons.apartment_outlined,
      entries: <AppTab>[
        AppTab(
          path: '/organizations',
          label: 'Clients',
          icon: Icons.apartment_outlined,
          selectedIcon: Icons.apartment,
          permission: Permissions.organizationsManage,
        ),
        AppTab(
          path: '/subscriptions',
          label: 'Paiement',
          icon: Icons.credit_card_outlined,
          selectedIcon: Icons.credit_card,
          permission: Permissions.billingManage,
        ),
        AppTab(
          path: '/support',
          label: 'Support',
          icon: Icons.support_agent_outlined,
          selectedIcon: Icons.support_agent,
          permission: Permissions.organizationsManage,
        ),
      ],
    ),

    // « Parametres » et « Compte » ne figurent PAS ici, et c'est
    // deliberé.
    //
    // Ce ne sont pas des fonctionnalites metier : ce sont des reglages
    // personnels et l'acces a sa propre fiche, identiques pour les quatre
    // profils. Les declarer parmi les domaines les faisait apparaitre dans
    // « Autres fonctionnalites » de chaque role, en doublon des sections
    // que la fiche Compte porte deja (`AccountSections`).
    //
    // Un reglage n'appartient a aucun metier. Il vit dans le Compte, une
    // fois, et nulle part ailleurs.
    NavigationGroup(
      label: 'Pilotage',
      icon: Icons.insights_outlined,
      entries: <AppTab>[
        AppTab(
          path: '/reports',
          label: 'Indicateurs',
          icon: Icons.insights_outlined,
          selectedIcon: Icons.insights,
          permission: Permissions.reportsRead,
        ),
      ],
    ),
  ];
}

/// Groupes reellement affiches : declaration âˆ© permissions.
///
/// Un groupe dont aucune entree n'est autorisee DISPARAIT entierement.
/// Afficher le titre « FINANCES » suivi de rien renseignerait l'agent
/// terrain sur ce qu'il n'a pas le droit de voir, et occuperait une place
/// que rien ne justifie.
List<NavigationGroup> groupsFor(AccessControl access) {
  final visible = <NavigationGroup>[];

  for (final group in NavigationGroups.all) {
    final entries = group.entries
        .where((entry) => access.can(entry.permission))
        .toList(growable: false);

    if (entries.isEmpty) continue;
    visible.add(
      NavigationGroup(label: group.label, icon: group.icon, entries: entries),
    );
  }

  return visible;
}

/// Fonctionnalites d'un role qui n'ont pas d'onglet.
///
/// DERIVEES, non declarees : tout ce que les groupes autorisent et que la
/// barre d'onglets ne porte pas. Elles s'affichent sous « Autres
/// fonctionnalites » sur la fiche Compte.
///
/// C'est ce qui garantit, PAR CONSTRUCTION, la promesse de
/// `docs/architecture.md` : « le metier reste identique quelle que soit la
/// taille d'ecran, seule l'UI change ». Un ecran atteignable depuis la
/// sidebar l'est aussi depuis un telephone -- en deux touches au lieu
/// d'une, mais il l'est.
///
/// Une liste ecrite a la main a ete essayee puis abandonnee : elle laissait
/// l'agent terrain voir « Inventaire » sur grand ecran et pas sur
/// telephone, pour la meme permission. Deux sources, donc derive garantie.
///
/// L'ordre suit celui des groupes, qui est un ordre de lecture.
List<AppTab> extrasFor(AccessControl access) {
  final onTabBar = tabsFor(access).map((tab) => tab.path).toSet();

  return <AppTab>[
    for (final group in groupsFor(access))
      for (final entry in group.entries)
        if (!onTabBar.contains(entry.path)) entry,
  ];
}
