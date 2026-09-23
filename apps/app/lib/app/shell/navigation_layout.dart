import 'package:flutter/material.dart';

import '../../core/links/public_site.dart';
import '../../core/permissions/access_control.dart';
import '../../core/permissions/permissions.dart';
import '../../core/permissions/roles.dart';
import 'nav_label.dart';

export 'nav_label.dart';

/// Un onglet de la navigation principale.
///
/// AUCUN COMPTEUR SUR UN ONGLET. Il y en eut deux : les saisies en attente
/// d'envoi, parties avec la file locale (ADR-008), et les alertes de
/// l'onglet Activite, parties avec lui. Les alertes se comptent desormais
/// sur la cloche de la barre haute, qui est la meme a toutes les largeurs.
@immutable
class AppTab {
  const AppTab({
    required this.path,
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.permission,
    this.alwaysInExtras = false,
  });

  final String path;
  final NavLabel label;
  final IconData icon;
  final IconData selectedIcon;

  /// Permission requise pour voir cet onglet.
  ///
  /// La disposition decide de la composition, cette permission decide de la
  /// visibilite. Une disposition ne peut donc jamais accorder plus que la
  /// matrice : un onglet dont la permission manque disparait.
  final String permission;

  /// Reste dans « Autres fonctionnalites » meme quand son onglet parent est
  /// sur la barre.
  ///
  /// UNE EXCEPTION DECLAREE VAUT MIEUX QU'UNE REGLE TORDUE. `extrasFor`
  /// ecarte ce que l'onglet parent porte deja ; ce drapeau dit « celui-la,
  /// on le veut aux deux endroits ». Une seule entree l'emploie.
  final bool alwaysInExtras;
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

  /// Onglet commun a tous les roles, toujours en derniere position.
  ///
  /// Meme place pour un ouvrier et pour un proprietaire : c'est le seul
  /// repere partage de tout le produit.
  static const AppTab _account = AppTab(
    path: '/account',
    label: NavLabel.account,
    icon: Icons.person_outline,
    selectedIcon: Icons.person,
    permission: Permissions.profileRead,
  );

  static const AppTab _collection = AppTab(
    path: '/collection',
    label: NavLabel.collection,
    icon: Icons.egg_outlined,
    selectedIcon: Icons.egg,
    permission: Permissions.productionCreate,
  );

  /// Gestionnaire ferme : il fait tourner la ferme.
  ///
  /// Ventes et Depenses restent separes malgre la tentation de les fondre
  /// en « Finances » : ce sont deux gestes differents, a deux moments
  /// differents de la journee. Les fusionner ajouterait un niveau de
  /// navigation sur les deux actions les plus frequentes du role.
  ///
  /// « ACTIVITE » A ETE RETIRE. Cet ecran montrait exactement ce que les
  /// notifications signalent, collecte manquante, stock sous le seuil,
  /// creance en retard, et sa cloche d'onglet ne se distinguait pas de
  /// celle de la barre haute. Deux ecrans pour le meme contenu obligeaient
  /// a choisir entre deux portes identiques.
  ///
  /// IL OUVRE SUR COLLECTE depuis l'ADR-020, qui lui a transfere les gestes
  /// de l'agent terrain. C'est le seul de sa journee qui a une heure :
  /// manquer le soir est definitif, alors qu'un achat d'aliment se note le
  /// lendemain sans que rien ne soit perdu.
  ///
  /// Aliment, Historique et Mortalites n'ont pas trouve de place : la barre
  /// est pleine a cinq, et ils vivent dans « Autres fonctionnalites ». La
  /// mortalite est un geste QUOTIDIEN hors de la barre, ce qui reste le
  /// defaut connu du produit, sa fusion dans l'ecran Collecte est la
  /// piste, pas une entree de plus.
  static const List<AppTab> farmOperator = <AppTab>[
    _collection,
    AppTab(
      path: '/inventory',
      label: NavLabel.stock,
      icon: Icons.inventory_2_outlined,
      selectedIcon: Icons.inventory_2,
      permission: Permissions.inventoryCreate,
    ),
    AppTab(
      path: '/sales',
      label: NavLabel.sales,
      icon: Icons.receipt_long_outlined,
      selectedIcon: Icons.receipt_long,
      permission: Permissions.salesCreate,
    ),
    AppTab(
      path: '/expenses',
      label: NavLabel.expenses,
      icon: Icons.payments_outlined,
      selectedIcon: Icons.payments,
      permission: Permissions.expensesCreate,
    ),
    _account,
  ];

  /// Responsable ferme : trois questions, puis son compte.
  ///
  /// ORDRE DELIBERE. Combien de poules, combien d'argent, combien
  /// d'oeufs. C'est l'ordre dans lequel un exploitant s'inquiete : un
  /// cheptel qui fond invalide tout ce qui suit, et une tresorerie qui
  /// manque arrete la ferme avant que le taux de ponte ait le temps de
  /// compter.
  ///
  /// Il ouvre donc sur **Effectif**, et non sur un tableau de bord
  /// generaliste. « Accueil » melangeait les quatre dimensions sur un seul
  /// ecran ; il reste atteignable depuis « Autres fonctionnalites », pour
  /// qui veut la vue d'ensemble plutot qu'une reponse.
  ///
  /// Finances reste un onglet unique, la ou le gestionnaire en a deux : le
  /// responsable consulte des chiffres quand l'autre execute deux gestes
  /// distincts. Le detail s'ouvre en touchant l'indicateur, pas en
  /// changeant d'onglet.
  static const List<AppTab> farmManager = <AppTab>[
    AppTab(
      path: '/livestock',
      label: NavLabel.flock,
      icon: Icons.pets_outlined,
      selectedIcon: Icons.pets,
      permission: Permissions.livestockRead,
    ),
    AppTab(
      path: '/finance',
      label: NavLabel.finances,
      icon: Icons.account_balance_wallet_outlined,
      selectedIcon: Icons.account_balance_wallet,
      permission: Permissions.financeRead,
    ),
    AppTab(
      path: '/production',
      label: NavLabel.production,
      icon: Icons.egg_outlined,
      selectedIcon: Icons.egg,
      // `production.read` et non `reports.read` : cet onglet montre la
      // production de la ferme et porte sa saisie, il n'est plus une vue
      // de synthese parmi d'autres.
      permission: Permissions.productionRead,
    ),
    _account,
  ];

  /// Responsable qui porte le bloc Collecte (ADR-027) : la collecte du soir
  /// d'abord, comme chez le gestionnaire, puis ses trois questions.
  /// Stocks, Ventes et Depenses restent dans « Autres fonctionnalites ».
  static const List<AppTab> farmManagerOperating = <AppTab>[
    _collection,
    ...farmManager,
  ];

  /// Equipe plateforme.
  ///
  /// SES QUATRE RESPONSABILITES, ET RIEN D'AUTRE : les organisations
  /// clientes, toutes les fermes de la plateforme, le support, les
  /// paiements.
  ///
  /// L'ADR-004 pose que l'administrateur Wousson n'appartient a aucune
  /// organisation. Il ne gere donc ni l'equipe d'une ferme, ni ses roles
  /// internes, ni ses reglages : ce sont les affaires du responsable
  /// client. Ce qui l'en separe n'est pas un droit, il possede
  /// `users.manage`, il lui faut designer un responsable, mais un
  /// PERIMETRE, declare dans `NavigationScope`.
  ///
  /// **Fermes** est ici un annuaire de PLATEFORME : toutes les fermes,
  /// toutes organisations confondues, avec leur responsable et l'etat de
  /// leur paiement. Ce n'est pas l'ecran `/farms` du responsable client,
  /// qui ne montre que les siennes.
  ///
  /// Voir ADR-005.
  static const List<AppTab> platformAdmin = <AppTab>[
    AppTab(
      path: '/organizations',
      // « Clients » et non « Organisations » : treize caracteres ne tiennent
      // pas dans un rail compact. Et c'est le mot que l'equipe emploie
      // reellement, « combien de clients ? ». La table reste
      // `organizations`, la route aussi : le vocabulaire de l'interface n'a
      // pas a copier celui du schema.
      label: NavLabel.customers,
      icon: Icons.apartment_outlined,
      selectedIcon: Icons.apartment,
      permission: Permissions.organizationsManage,
    ),
    AppTab(
      path: '/platform/farms',
      label: NavLabel.farms,
      icon: Icons.warehouse_outlined,
      selectedIcon: Icons.warehouse,
      // `organizations.manage` : seule l'equipe plateforme la possede.
      // C'est ce qui distingue cet annuaire global de `/farms`, l'ecran
      // du responsable qui ne montre que ses propres fermes.
      permission: Permissions.organizationsManage,
    ),
    AppTab(
      path: '/support',
      label: NavLabel.support,
      icon: Icons.support_agent_outlined,
      selectedIcon: Icons.support_agent,
      // Et non `audit.read`, que le responsable client possede aussi pour
      // lire le journal de SA ferme. Voir le commentaire de la route.
      permission: Permissions.organizationsManage,
    ),
    AppTab(
      path: '/subscriptions',
      // « Paiement » et non « Abonnement » : dix caracteres debordaient
      // encore. Le mot du domaine reste « abonnement » dans le schema et
      // dans `docs/finance-billing.md` ; c'est le libelle de barre qui
      // plie, parce que c'est lui qui manque de place.
      label: NavLabel.payment,
      icon: Icons.credit_card_outlined,
      selectedIcon: Icons.credit_card,
      permission: Permissions.billingManage,
    ),
    _account,
  ];

  /// Toutes les dispositions, indexees par nom de role.
  ///
  /// Sert aux tests, qui verifient chaque disposition contre la matrice.
  static const Map<String, List<AppTab>> byRole = <String, List<AppTab>>{
    'farm_operator': farmOperator,
    'farm_manager': farmManager,
    'farm_manager_all_duties': farmManagerOperating,
    'platform_admin': platformAdmin,
  };
}

/// Sections de l'ecran Compte communes a TOUS les profils.
///
/// Un gestionnaire de ferme et un administrateur Wousson y trouvent la meme
/// chose, au meme endroit. Seule la liste des autres fonctionnalites change.
abstract final class AccountSections {
  const AccountSections._();

  /// Reglages du compte et de l'application.
  static const List<AppTab> settings = <AppTab>[
    AppTab(
      path: '/parametres',
      label: NavLabel.settings,
      icon: Icons.settings_outlined,
      selectedIcon: Icons.settings,
      permission: Permissions.profileRead,
    ),
    // UNE PORTE DIRECTE VERS LA LANGUE. Elle vit dans Parametres, mais
    // celui qui a bascule par erreur doit la retrouver sans lire les
    // intitules : l'icone suffit a la reconnaitre.
    AppTab(
      path: '/parametres?tab=langue',
      label: NavLabel.language,
      icon: Icons.translate_outlined,
      selectedIcon: Icons.translate,
      permission: Permissions.profileRead,
    ),
  ];

  /// Toutes les entrees communes, pour les controles de coherence.
  static const List<AppTab> all = <AppTab>[...settings];
}

/// Une entree de menu qui ouvre le site public.
///
/// Elle ne porte pas de chemin d'application : ces textes n'existent que
/// dans `apps/web`, et l'entree ouvre le navigateur.
class SiteEntry {
  const SiteEntry({
    required this.page,
    required this.label,
    required this.icon,
  });

  final PublicSitePage page;
  final NavLabel label;
  final IconData icon;
}

/// Les renvois vers le site, groupes comme dans son pied de page.
abstract final class SiteSections {
  const SiteSections._();

  /// Apprendre, et se depanner. L'aide avant le guide : on ouvre l'aide
  /// quand quelque chose ne va pas, le guide quand on a le temps.
  static const List<SiteEntry> resources = <SiteEntry>[
    SiteEntry(
      page: PublicSitePage.help,
      label: NavLabel.helpCentre,
      icon: Icons.help_outline,
    ),
    SiteEntry(
      page: PublicSitePage.guide,
      label: NavLabel.userGuide,
      icon: Icons.menu_book_outlined,
    ),
  ];

  /// Qui edite le produit, et comment le joindre.
  static const List<SiteEntry> company = <SiteEntry>[
    SiteEntry(
      page: PublicSitePage.about,
      label: NavLabel.aboutWousson,
      icon: Icons.info_outline,
    ),
    SiteEntry(
      page: PublicSitePage.contact,
      label: NavLabel.contact,
      icon: Icons.mail_outline,
    ),
  ];

  /// Le droit.
  static const List<SiteEntry> legal = <SiteEntry>[
    SiteEntry(
      page: PublicSitePage.legal,
      label: NavLabel.legalNotice,
      icon: Icons.gavel_outlined,
    ),
    SiteEntry(
      page: PublicSitePage.privacy,
      label: NavLabel.privacy,
      icon: Icons.privacy_tip_outlined,
    ),
    SiteEntry(
      page: PublicSitePage.terms,
      label: NavLabel.termsShort,
      icon: Icons.description_outlined,
    ),
  ];

  static const List<SiteEntry> all = <SiteEntry>[
    ...resources,
    ...company,
    ...legal,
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
    OrgRole.farmOperator => NavigationLayouts.farmOperator,
    OrgRole.farmManager =>
      scope.duties.contains(MemberDuty.collection)
          ? NavigationLayouts.farmManagerOperating
          : NavigationLayouts.farmManager,
  };
}

/// Onglets reellement affiches : disposition du role ∩ permissions.
///
/// Le filtrage n'est pas decoratif. C'est lui qui garantit qu'une
/// disposition ne peut jamais promettre un ecran auquel l'utilisateur n'a
/// pas droit : si quelqu'un ajoutait Marges au gestionnaire, l'onglet
/// disparaitrait faute de `reports.read` au lieu de mener a un ecran vide.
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
