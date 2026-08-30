import 'package:flutter/material.dart';

import '../../core/permissions/permissions.dart';
import '../../features/finance/presentation/activity_screen.dart';
import '../../features/finance/presentation/expenses_screen.dart';
import '../../features/finance/presentation/receivables_screen.dart';
import '../../features/finance/presentation/sales_screen.dart';
import '../../features/insights/presentation/insights_screen.dart';
import '../../features/inventory/presentation/feed_screen.dart';
import '../../features/inventory/presentation/inventory_screen.dart';
import '../../features/livestock/presentation/livestock_screen.dart';
import '../../features/livestock/presentation/mortality_screen.dart';
import '../../features/platform/presentation/organizations_screen.dart';
import '../../features/production/presentation/collection_screen.dart';
import '../../features/production/presentation/history_screen.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/profile/presentation/settings_screen.dart';
import '../../features/users/presentation/users_screen.dart';
import '../../shared/widgets/wousson_empty_state.dart';

/// Une route de la coquille.
///
/// Registre unique : c'est ici que se declare l'existence d'un ecran, son
/// titre et la permission qui le conditionne. Trois consommateurs le
/// lisent, et aucun ne redeclare quoi que ce soit :
///
///   * le routeur, pour construire les routes ;
///   * la redirection, pour refuser une URL forcee ;
///   * la coquille, pour titrer l'ecran courant.
///
/// La navigation par onglets (`navigation_layout.dart`) ne fait que
/// designer certaines de ces routes. Toutes ne sont pas des onglets : un
/// responsable atteint `/users` depuis son onglet Compte, sans que ce soit
/// une destination de la barre. C'est pourquoi la redirection se fonde sur
/// la permission de la route, jamais sur l'appartenance aux onglets.
@immutable
class ShellRouteSpec {
  const ShellRouteSpec({
    required this.path,
    required this.title,
    required this.permission,
    required this.builder,
  });

  final String path;

  /// Titre affiche dans la barre haute. Peut differer du libelle de
  /// l'onglet, plus court par contrainte de place.
  final String title;

  /// Permission requise. Une URL forcee sans elle renvoie a l'accueil.
  final String permission;

  final Widget Function() builder;
}

Widget _todo(String title, String description, IconData icon) =>
    WoussonEmptyState(title: title, description: description, icon: icon);

/// Toutes les routes de la coquille.
///
/// Les ecrans encore vides portent la description de ce qu'ils
/// contiendront : c'est le cahier des charges de la suite, lisible a
/// l'endroit ou il sera implemente.
final List<ShellRouteSpec> shellRoutes = <ShellRouteSpec>[
  // --- Equipe plateforme -------------------------------------------------
  ShellRouteSpec(
    path: '/organizations',
    title: 'Clients',
    permission: Permissions.organizationsManage,
    builder: OrganizationsScreen.new,
  ),
  ShellRouteSpec(
    path: '/farms',
    title: 'Fermes',
    permission: Permissions.farmsCreate,
    builder: () => _todo(
      'Fermes',
      'Les fermes de chaque organisation cliente, et leur configuration.',
      Icons.warehouse_outlined,
    ),
  ),
  ShellRouteSpec(
    path: '/users',
    title: 'Utilisateurs',
    permission: Permissions.usersManage,
    builder: UsersScreen.new,
  ),
  ShellRouteSpec(
    path: '/subscriptions',
    title: 'Paiement',
    permission: Permissions.billingManage,
    builder: () => _todo(
      'Abonnements',
      'Plans souscrits, statuts de paiement, periodes d essai et '
          'resiliations.',
      Icons.credit_card_outlined,
    ),
  ),
  // `organizations.manage` et non `audit.read` : le responsable client
  // possede lui aussi `audit.read`, pour lire le journal de SA ferme. Cet
  // ecran-ci est la console de support de la plateforme. Les gater sur la
  // meme permission ferait apparaitre « Support » chez un client.
  //
  // TODO(PRODUCTION): le journal d'activite cote client — « qui a saisi
  // quoi, quand, depuis quel appareil » — reste a construire. Il portera
  // `audit.read`, qui n'a aujourd'hui aucun ecran.
  ShellRouteSpec(
    path: '/support',
    title: 'Support',
    permission: Permissions.organizationsManage,
    builder: () => _todo(
      'Support',
      'Interventions, journal d audit et incidents clients.',
      Icons.support_agent_outlined,
    ),
  ),

  // --- Responsable ferme -------------------------------------------------
  //
  // Accueil, Production et Finances montrent LE MEME ECRAN, et c'est
  // delibere. Les quatre dimensions repondent a une seule question --
  // « comment va la ferme sur cette periode » -- et les separer obligerait
  // a changer quatre fois de maille pour obtenir une reponse. Les trois
  // chemins restent distincts pour que la navigation reste lisible, mais
  // ils menent au meme endroit. Voir ADR-010.
  ShellRouteSpec(
    path: '/dashboard',
    title: 'Accueil',
    permission: Permissions.reportsRead,
    builder: InsightsScreen.new,
  ),
  ShellRouteSpec(
    path: '/production',
    title: 'Production',
    permission: Permissions.reportsRead,
    builder: InsightsScreen.new,
  ),
  ShellRouteSpec(
    path: '/livestock',
    title: 'Cheptel',
    permission: Permissions.livestockRead,
    builder: LivestockScreen.new,
  ),
  ShellRouteSpec(
    path: '/finance',
    title: 'Finances',
    permission: Permissions.financeRead,
    builder: InsightsScreen.new,
  ),

  // --- Gestionnaire ferme ------------------------------------------------
  ShellRouteSpec(
    path: '/activity',
    title: 'Activite',
    permission: Permissions.dashboardRead,
    builder: ActivityScreen.new,
  ),
  ShellRouteSpec(
    path: '/inventory',
    title: 'Stocks',
    permission: Permissions.inventoryCreate,
    builder: InventoryScreen.new,
  ),
  ShellRouteSpec(
    path: '/sales',
    title: 'Ventes',
    permission: Permissions.financeCreate,
    builder: SalesScreen.new,
  ),
  ShellRouteSpec(
    path: '/expenses',
    title: 'Depenses',
    permission: Permissions.financeCreate,
    builder: ExpensesScreen.new,
  ),

  // --- Agent terrain -----------------------------------------------------
  ShellRouteSpec(
    path: '/collection',
    title: 'Collecte',
    permission: Permissions.productionCreate,
    builder: CollectionScreen.new,
  ),
  ShellRouteSpec(
    path: '/mortality',
    title: 'Mortalite',
    permission: Permissions.livestockMortalityCreate,
    builder: MortalityScreen.new,
  ),
  ShellRouteSpec(
    path: '/feed',
    title: 'Aliment',
    permission: Permissions.inventoryConsume,
    builder: FeedScreen.new,
  ),
  ShellRouteSpec(
    path: '/history',
    title: 'Historique',
    permission: Permissions.productionRead,
    builder: HistoryScreen.new,
  ),

  // --- Ecrans encore a construire ----------------------------------------
  //
  // Declares ici pour que la navigation Web montre le produit en entier, y
  // compris ce qui vient. Chacun porte la permission qui le conditionne :
  // un ecran non construit n'est pas un ecran sans droits.
  ShellRouteSpec(
    path: '/arrivals',
    title: 'Arrivages',
    permission: Permissions.livestockMovementCreate,
    builder: () => _todo(
      'Arrivages',
      'Mises en place et renforts. Chaque arrivage est un evenement de la '
          'ferme, jamais une correction de son effectif.',
      Icons.move_to_inbox_outlined,
    ),
  ),
  ShellRouteSpec(
    path: '/movements',
    title: 'Mouvements',
    permission: Permissions.livestockMovementCreate,
    builder: () => _todo(
      'Mouvements',
      'Transferts entre fermes. Les deux cotes d un transfert partagent un '
          'meme groupe.',
      Icons.swap_horiz_outlined,
    ),
  ),
  ShellRouteSpec(
    path: '/culling',
    title: 'Reformes',
    permission: Permissions.livestockMovementCreate,
    builder: () => _todo(
      'Reformes',
      'Sorties de fin de cycle, et poules destinees a la vente.',
      Icons.outbox_outlined,
    ),
  ),
  ShellRouteSpec(
    path: '/receivables',
    title: 'Creances',
    permission: Permissions.financeRead,
    builder: ReceivablesScreen.new,
  ),
  ShellRouteSpec(
    path: '/margins',
    title: 'Marges',
    permission: Permissions.reportsRead,
    builder: () => _todo(
      'Marges',
      'Cout de production reel par alveole, et marge nette. Accessible en '
          'moins de trois clics.',
      Icons.trending_up_outlined,
    ),
  ),
  ShellRouteSpec(
    path: '/reports',
    title: 'Indicateurs',
    permission: Permissions.reportsRead,
    builder: () => _todo(
      'Indicateurs',
      'Taux de ponte, mortalite cumulee, consommation d aliment et '
          'tresorerie, du jour a l annee.',
      Icons.insights_outlined,
    ),
  ),

  // --- Compte, identique pour tous les profils ---------------------------
  //
  // Ces ecrans ne dependent d'aucun role : ils portent tous
  // `profile.read`, que possede tout compte authentifie, equipe plateforme
  // comprise.
  ShellRouteSpec(
    path: '/account',
    title: 'Compte',
    permission: Permissions.profileRead,
    builder: ProfileScreen.new,
  ),
  ShellRouteSpec(
    path: '/account/settings',
    title: 'Parametres',
    permission: Permissions.profileRead,
    builder: SettingsScreen.new,
  ),
  ShellRouteSpec(
    path: '/guide',
    title: 'Guide d utilisation',
    permission: Permissions.profileRead,
    builder: () => _todo(
      'Guide d utilisation Wousson',
      'Comment tenir une ferme avec Wousson : la collecte du jour, le suivi '
          'du cheptel, les stocks et les comptes.',
      Icons.menu_book_outlined,
    ),
  ),
  ShellRouteSpec(
    path: '/help',
    title: 'Centre d aide',
    permission: Permissions.profileRead,
    builder: () => _todo(
      'Centre d aide',
      'Questions frequentes, et comment joindre l equipe Wousson.',
      Icons.help_outline,
    ),
  ),
  ShellRouteSpec(
    path: '/about',
    title: 'A propos',
    permission: Permissions.profileRead,
    builder: () => _todo(
      'A propos de Wousson',
      'Ce qu est Wousson, pour qui, et par qui.',
      Icons.info_outline,
    ),
  ),
  ShellRouteSpec(
    path: '/legal',
    title: 'Informations legales',
    permission: Permissions.profileRead,
    builder: () => _todo(
      'Informations legales',
      'Conditions d utilisation, politique de confidentialite et mentions '
          'legales.',
      Icons.gavel_outlined,
    ),
  ),
  ShellRouteSpec(
    path: '/release-notes',
    title: 'Notes de plateforme',
    permission: Permissions.profileRead,
    builder: () => _todo(
      'Notes de plateforme',
      'Ce qui a change dans chaque version, et les interruptions de service '
          'annoncees.',
      Icons.campaign_outlined,
    ),
  ),
];

/// Route correspondant a ce chemin, si elle existe.
///
/// Le chemin le PLUS LONG l'emporte. Sans cela `/account/settings` serait
/// resolu par `/account`, declare avant lui : l'ecran serait bon, le titre
/// faux.
ShellRouteSpec? routeForPath(String path) {
  ShellRouteSpec? best;
  for (final route in shellRoutes) {
    final matches = path == route.path || path.startsWith('${route.path}/');
    if (matches && (best == null || route.path.length > best.path.length)) {
      best = route;
    }
  }
  return best;
}
