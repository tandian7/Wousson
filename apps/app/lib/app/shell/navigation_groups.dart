import 'package:flutter/material.dart';

import '../../core/permissions/access_control.dart';
import '../../core/permissions/permissions.dart';
import 'navigation_layout.dart';
import 'shell_routes.dart';

/// A qui un domaine s'adresse.
///
/// LA PERMISSION NE SUFFIT PAS A SEPARER LES DEUX MONDES. L'equipe
/// plateforme possede `users.manage` -- il lui faut designer le
/// responsable d'une ferme -- exactement comme un responsable client. Le
/// filtrage par permission lui montrait donc « Utilisateurs », l'ecran
/// d'equipe d'une organisation, alors qu'elle n'appartient a aucune.
///
/// L'ADR-004 est claire : l'administrateur Wousson n'est pas un
/// utilisateur d'organisation. Ce qui l'en distingue n'est pas un droit,
/// c'est un PERIMETRE -- et un perimetre se declare.
enum NavigationScope {
  /// Ce que fait une ferme : cheptel, production, stocks, finances,
  /// equipe.
  client,

  /// Ce que fait Wousson : organisations, fermes de la plateforme,
  /// support, paiements.
  platform,
}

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
    this.scope = NavigationScope.client,
  });

  /// Titre de section. Vide pour les entrees isolees, en tete de barre.
  final String label;

  final IconData? icon;

  /// Le monde auquel ce domaine appartient. Client par defaut : c'est le
  /// cas de la quasi-totalite du produit.
  final NavigationScope scope;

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
    // LE GROUPE SANS TITRE A DISPARU, et avec lui les deux ecrans qui y
    // ont vecu.
    //
    // « Accueil » menait a un tableau de bord melangeant les quatre
    // dimensions ; le responsable a desormais Effectif, Finances et
    // Production, qui repondent chacun a une question au lieu de les
    // empiler. « Activite » listait la collecte manquante, le stock sous
    // le seuil et la creance en retard -- exactement ce que la cloche des
    // notifications signale, et depuis la meme donnee.
    //
    // Les routes et les ecrans sont partis avec les entrees : une route
    // que rien n'atteint est du code mort, et le test « aucune route ne
    // reste injoignable » le refuse.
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
          // `reports.read` alors que la ROUTE `/production` exige
          // `production.read`, plus large. L'entree est donc plus stricte
          // que sa route, ce qui est permis et voulu : sur `production.read`
          // seul, « Ponte » apparaitrait aussi chez l'agent terrain -- qui a
          // son « Historique », montrant ses propres saisies -- et chez le
          // gestionnaire, qui n'a que faire d'une courbe de ponte.
          //
          // L'implication tient : qui possede `reports.read` possede aussi
          // `production.read`. Personne ne clique pour rebondir.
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
          path: '/history',
          label: 'Historique',
          icon: Icons.history_outlined,
          selectedIcon: Icons.history,
          // `production.create` alors que la ROUTE exige `production.read`,
          // plus large. L'entree est donc plus stricte que sa route, et
          // c'est voulu : cet historique montre SES PROPRES saisies, et
          // n'interesse que celui qui saisit. Le responsable, lui,
          // l'atteint depuis la courbe de son onglet Production.
          permission: Permissions.productionCreate,
        ),
        AppTab(
          path: '/mortality',
          label: 'Mortalites',
          icon: Icons.heart_broken_outlined,
          selectedIcon: Icons.heart_broken,
          permission: Permissions.livestockMortalityCreate,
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
          // geste quotidien -- et chez le responsable, qui ne tient pas le
          // magasin.
          permission: Permissions.inventoryCreate,
        ),
      ],
    ),

    NavigationGroup(
      label: 'Finances',
      icon: Icons.account_balance_wallet_outlined,
      entries: <AppTab>[
        AppTab(
          path: '/finance',
          label: 'Vue d ensemble',
          icon: Icons.account_balance_wallet_outlined,
          selectedIcon: Icons.account_balance_wallet,
          // `reports.read` alors que la ROUTE exige `finance.read`, plus
          // large : c'est l'ecran de synthese du responsable, celui dont
          // chaque indicateur ouvre un detail. Le gestionnaire a Ventes et
          // Depenses, qui sont ses deux gestes -- une synthese de plus
          // n'ajouterait rien a sa journee.
          permission: Permissions.reportsRead,
        ),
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
          // AUX DEUX ENDROITS, ET C'EST VOULU. L'ecran Finances porte une
          // carte « Total des creances » qui l'ouvre en une touche, ce qui
          // suffirait a l'ecarter de « Autres fonctionnalites ». Mais
          // relancer un client est un geste qu'on va chercher, pas un
          // chiffre qu'on croise : il merite son entree.
          //
          // Marges n'en a pas, et l'asymetrie est deliberee : une marge se
          // lit en passant, elle ne se decide pas.
          alwaysInExtras: true,
        ),
        AppTab(
          path: '/margins',
          label: 'Marges',
          icon: Icons.trending_up_outlined,
          selectedIcon: Icons.trending_up,
          permission: Permissions.reportsRead,
        ),
        AppTab(
          path: '/bilan',
          label: 'Bilan mensuel',
          icon: Icons.event_available_outlined,
          selectedIcon: Icons.event_available,
          // `finance.close` : l'entree de menu designe le GESTE d'arreter
          // un mois, comme « Ventes » designe celui de vendre. Un role qui
          // lirait le bilan sans pouvoir le clore atteindrait quand meme
          // l'ecran -- la route, elle, ne demande que `reports.read`.
          permission: Permissions.financeClose,
          // Cloturer se va chercher une fois par mois, a une date qu'on
          // decide : ce n'est pas un chiffre qu'on croise en passant, donc
          // l'entree doit exister meme quand l'onglet parent est deja la.
          alwaysInExtras: true,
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
          permission: Permissions.farmsUpdate,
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
      scope: NavigationScope.platform,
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
          path: '/platform/farms',
          label: 'Fermes',
          icon: Icons.warehouse_outlined,
          selectedIcon: Icons.warehouse,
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
    // Le groupe « Pilotage » et son entree « Indicateurs » ont ete
    // retires. L'ecran n'avait jamais ete construit, et les trois onglets
    // du responsable couvrent desormais ce qu'il promettait.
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

  // DEUX MONDES QUI NE SE CROISENT PAS. L'equipe plateforme ne voit aucun
  // domaine client -- ni cheptel, ni production, ni equipe d'organisation.
  // Un client ne voit aucun domaine plateforme. Ce n'est pas une question
  // de droits : c'est que ces ecrans ne parlent pas de son travail.
  final wanted = access.scope.isPlatformAdmin && access.scope.isSignedIn
      ? NavigationScope.platform
      : NavigationScope.client;

  for (final group in NavigationGroups.all) {
    if (group.scope != wanted) continue;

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
        // UN ECRAN RATTACHE A UN ONGLET N'EST PAS UN « AUTRE » -- A
        // CONDITION QUE CE ROLE AIT L'ONGLET. Le repeter donnait a un
        // responsable six entrees dont quatre menaient a ce qu'il avait
        // deja sous la main. Mais un gestionnaire n'a pas d'onglet
        // Finances : pour lui, Creances n'est atteignable QUE par cette
        // liste, et l'en retirer le perdrait.
        //
        // `alwaysInExtras` leve la regle pour une entree nommement
        // designee. Une exception declaree se lit ; une regle tordue pour
        // l'accommoder ne se lit plus.
        if (!onTabBar.contains(entry.path) &&
            (entry.alwaysInExtras ||
                !onTabBar.contains(routeForPath(entry.path)?.parentTab)))
          entry,
  ];
}
