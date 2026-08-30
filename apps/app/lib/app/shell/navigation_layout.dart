import 'package:flutter/material.dart';

import '../../core/permissions/access_control.dart';
import '../../core/permissions/permissions.dart';
import '../../core/permissions/roles.dart';

/// Compteur affiche sur un onglet.
///
/// Deliberement limite. Un badge partout ne signale plus rien : un seul
/// onglet en porte un dans tout le produit. Voir ADR-005.
///
/// Il y en avait deux. Le compteur « saisies en attente d'envoi » de
/// l'agent terrain a disparu avec la file locale (ADR-008) : l'application
/// ecrit directement dans Supabase, il n'y a plus rien qui attende.
enum AppTabBadge {
  /// Aucun compteur.
  none,

  /// Alertes ouvertes. Gestionnaire, onglet Activite.
  alerts,
}

/// Un onglet de la navigation principale.
@immutable
class AppTab {
  const AppTab({
    required this.path,
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.permission,
    this.badge = AppTabBadge.none,
  });

  final String path;
  final String label;
  final IconData icon;
  final IconData selectedIcon;

  /// Permission requise pour voir cet onglet.
  ///
  /// La disposition decide de la composition, cette permission decide de la
  /// visibilite. Une disposition ne peut donc jamais accorder plus que la
  /// matrice : un onglet dont la permission manque disparait.
  final String permission;

  final AppTabBadge badge;
}

/// Navigation principale, composee par role.
///
/// Quatre ou cinq onglets selon le role, dans l'ordre d'affichage. Le
/// premier est l'ecran d'accueil, le dernier est toujours Compte.
///
/// Le nombre n'est pas une regle : c'est ce que le travail quotidien du
/// role exige. Ce qu'il fait rarement descend dans `RoleExtras`. Voir `docs/architecture/ADR-005-navigation-par-role.md` pour
/// le raisonnement : un ensemble filtre ne sait qu'enlever, il ne sait ni
/// scinder Finances en Ventes et Depenses, ni retrecir Stocks en Aliment.
///
/// C'est le SEUL endroit du projet ou un role est nomme en dehors de la
/// matrice de permissions. Aucun ecran, aucun widget, aucun repository ne
/// teste un role : ils demandent une permission.
abstract final class NavigationLayouts {
  const NavigationLayouts._();

  /// Onglet commun aux trois roles clients, toujours en cinquieme position.
  ///
  /// Meme place pour un ouvrier et pour un proprietaire : c'est le seul
  /// repere partage de tout le produit.
  static const AppTab _account = AppTab(
    path: '/account',
    label: 'Compte',
    icon: Icons.person_outline,
    selectedIcon: Icons.person,
    permission: Permissions.profileRead,
  );

  /// Agent terrain : saisir, sans reflechir a la navigation.
  ///
  /// Ouvre sur Collecte, pas sur un tableau de bord : sa journee a une
  /// seule chose a produire.
  ///
  /// La declaration de mortalite n'occupe plus la barre : elle est passee
  /// dans « Autres fonctionnalites ». Voir la note de `RoleExtras` : c'est
  /// un geste quotidien, et sa place hors de la barre est a reconsiderer.
  static const List<AppTab> fieldAgent = <AppTab>[
    AppTab(
      path: '/collection',
      label: 'Collecte',
      icon: Icons.egg_outlined,
      selectedIcon: Icons.egg,
      permission: Permissions.productionCreate,
    ),
    AppTab(
      path: '/feed',
      label: 'Aliment',
      icon: Icons.grain_outlined,
      selectedIcon: Icons.grain,
      permission: Permissions.inventoryConsume,
    ),
    AppTab(
      path: '/history',
      label: 'Historique',
      icon: Icons.history_outlined,
      selectedIcon: Icons.history,
      permission: Permissions.productionRead,
    ),
    AppTab(
      path: '/account',
      label: 'Compte',
      icon: Icons.person_outline,
      selectedIcon: Icons.person,
      permission: Permissions.profileRead,
    ),
  ];

  /// Gestionnaire ferme : le bras administratif.
  ///
  /// Ventes et Depenses restent separes malgre la tentation de les fondre
  /// en « Finances » : ce sont deux gestes differents, a deux moments
  /// differents de la journee. Les fusionner ajouterait un niveau de
  /// navigation sur les deux actions les plus frequentes du role.
  static const List<AppTab> farmOperator = <AppTab>[
    AppTab(
      path: '/activity',
      label: 'Activite',
      icon: Icons.notifications_outlined,
      selectedIcon: Icons.notifications,
      permission: Permissions.dashboardRead,
      badge: AppTabBadge.alerts,
    ),
    AppTab(
      path: '/inventory',
      label: 'Stocks',
      icon: Icons.inventory_2_outlined,
      selectedIcon: Icons.inventory_2,
      permission: Permissions.inventoryCreate,
    ),
    AppTab(
      path: '/sales',
      label: 'Ventes',
      icon: Icons.receipt_long_outlined,
      selectedIcon: Icons.receipt_long,
      permission: Permissions.financeCreate,
    ),
    AppTab(
      path: '/expenses',
      label: 'Depenses',
      icon: Icons.payments_outlined,
      selectedIcon: Icons.payments,
      permission: Permissions.financeCreate,
    ),
    _account,
  ];

  /// Responsable ferme : il lit des resultats, il ne saisit pas au fil de
  /// la journee.
  ///
  /// Finances est un onglet unique, la ou le gestionnaire en a deux : il
  /// consulte des chiffres quand l'autre execute deux gestes distincts.
  ///
  /// Ni Cheptel ni Stocks n'occupent la barre. Ce qui l'interesse au
  /// quotidien remonte a l'accueil sous forme d'indicateur ou d'alerte ; le
  /// detail se consulte ponctuellement, depuis sa fiche.
  static const List<AppTab> farmManager = <AppTab>[
    AppTab(
      path: '/dashboard',
      label: 'Accueil',
      icon: Icons.dashboard_outlined,
      selectedIcon: Icons.dashboard,
      permission: Permissions.reportsRead,
    ),
    AppTab(
      path: '/production',
      label: 'Production',
      icon: Icons.egg_outlined,
      selectedIcon: Icons.egg,
      permission: Permissions.reportsRead,
    ),
    AppTab(
      path: '/finance',
      label: 'Finances',
      icon: Icons.account_balance_wallet_outlined,
      selectedIcon: Icons.account_balance_wallet,
      permission: Permissions.financeRead,
    ),
    _account,
  ];

  /// Equipe plateforme.
  ///
  /// Ni **Fermes** ni **Utilisateurs** dans la barre. Ce sont des actes de
  /// structure — ouvrir une ferme, ouvrir un compte — rares par nature, et
  /// qui se font depuis la fiche de l'organisation concernee, ou ils ont un
  /// sens. Un annuaire global melangeant les fermes et les comptes de tous
  /// les clients n'en aurait aucun.
  ///
  /// Les deux ecrans restent atteignables depuis Compte, et les permissions
  /// `farms.create` et `users.manage` restent accordees.
  ///
  /// Voir ADR-005.
  static const List<AppTab> platformAdmin = <AppTab>[
    AppTab(
      path: '/organizations',
      // « Clients » et non « Organisations » : treize caracteres ne tiennent
      // pas dans un rail compact. Et c'est le mot que l'equipe emploie
      // reellement — « combien de clients ? ». La table reste
      // `organizations`, la route aussi : le vocabulaire de l'interface n'a
      // pas a copier celui du schema.
      label: 'Clients',
      icon: Icons.apartment_outlined,
      selectedIcon: Icons.apartment,
      permission: Permissions.organizationsManage,
    ),
    AppTab(
      path: '/subscriptions',
      // « Paiement » et non « Abonnement » : dix caracteres debordaient
      // encore. Le mot du domaine reste « abonnement » dans le schema et
      // dans `docs/finance-billing.md` ; c'est le libelle de barre qui
      // plie, parce que c'est lui qui manque de place.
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
      // Et non `audit.read`, que le responsable client possede aussi pour
      // lire le journal de SA ferme. Voir le commentaire de la route.
      permission: Permissions.organizationsManage,
    ),
    _account,
  ];

  /// Toutes les dispositions, indexees par nom de role.
  ///
  /// Sert aux tests, qui verifient chaque disposition contre la matrice.
  static const Map<String, List<AppTab>> byRole = <String, List<AppTab>>{
    'field_agent': fieldAgent,
    'farm_operator': farmOperator,
    'farm_manager': farmManager,
    'platform_admin': platformAdmin,
  };
}

/// Sections de l'ecran Compte communes a TOUS les profils.
///
/// Un agent terrain et un administrateur Wousson y trouvent exactement la
/// meme chose, au meme endroit. Seule la liste des autres fonctionnalites
/// change d'un role a l'autre.
abstract final class AccountSections {
  const AccountSections._();

  /// Apprendre a se servir du produit, et trouver de l'aide.
  static const List<AppTab> assistance = <AppTab>[
    AppTab(
      path: '/guide',
      label: 'Guide d utilisation Wousson',
      icon: Icons.menu_book_outlined,
      selectedIcon: Icons.menu_book,
      permission: Permissions.profileRead,
    ),
    AppTab(
      path: '/help',
      label: 'Centre d aide',
      icon: Icons.help_outline,
      selectedIcon: Icons.help,
      permission: Permissions.profileRead,
    ),
  ];

  /// Reglages du compte et de l'application.
  static const List<AppTab> settings = <AppTab>[
    AppTab(
      path: '/account/settings',
      label: 'Parametres',
      icon: Icons.settings_outlined,
      selectedIcon: Icons.settings,
      permission: Permissions.profileRead,
    ),
  ];

  /// L'editeur, le droit, et ce qui a change.
  static const List<AppTab> about = <AppTab>[
    AppTab(
      path: '/about',
      label: 'A propos de Wousson',
      icon: Icons.info_outline,
      selectedIcon: Icons.info,
      permission: Permissions.profileRead,
    ),
    AppTab(
      path: '/legal',
      label: 'Informations legales',
      icon: Icons.gavel_outlined,
      selectedIcon: Icons.gavel,
      permission: Permissions.profileRead,
    ),
    AppTab(
      path: '/release-notes',
      label: 'Notes de plateforme',
      icon: Icons.campaign_outlined,
      selectedIcon: Icons.campaign,
      permission: Permissions.profileRead,
    ),
  ];

  /// Toutes les entrees communes, pour les controles de coherence.
  static const List<AppTab> all = <AppTab>[
    ...assistance,
    ...settings,
    ...about,
  ];
}

/// Disposition brute de cet utilisateur, avant filtrage par permission.
///
/// L'appartenance a la plateforme l'emporte : un administrateur Wousson
/// n'est membre d'aucune organisation cliente, il n'a donc pas de role
/// d'organisation a departager.
List<AppTab> layoutFor(AccessControl access) {
  final scope = access.scope;

  if (scope.isPlatformAdmin && scope.isSignedIn) {
    return NavigationLayouts.platformAdmin;
  }

  if (!scope.isActiveMember) return const <AppTab>[];

  return switch (scope.role!) {
    OrgRole.fieldAgent => NavigationLayouts.fieldAgent,
    OrgRole.farmOperator => NavigationLayouts.farmOperator,
    OrgRole.farmManager => NavigationLayouts.farmManager,
  };
}

/// Onglets reellement affiches : disposition du role âˆ© permissions.
///
/// Le filtrage n'est pas decoratif. C'est lui qui garantit qu'une
/// disposition ne peut jamais promettre un ecran auquel l'utilisateur n'a
/// pas droit : si quelqu'un ajoutait Finances a l'agent terrain, l'onglet
/// disparaitrait faute de `finance.read` au lieu de mener a un ecran vide.
List<AppTab> tabsFor(AccessControl access) =>
    layoutFor(access).where((tab) => access.can(tab.permission)).toList();

/// Route d'accueil : le premier onglet de la disposition.
///
/// Retourne `null` lorsque l'utilisateur n'a acces a rien, cas d'un compte
/// suspendu ou sans organisation.
String? homePathFor(AccessControl access) {
  final tabs = tabsFor(access);
  return tabs.isEmpty ? null : tabs.first.path;
}
