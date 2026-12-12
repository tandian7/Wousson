import 'package:flutter/material.dart';

import '../../core/permissions/permissions.dart';
import '../../features/billing/presentation/subscription_history_screen.dart';
import '../../features/billing/presentation/subscription_screen.dart';
import '../../features/contacts/presentation/contact_detail_screen.dart';
import '../../features/contacts/presentation/contacts_screen.dart';
import '../../features/farms/presentation/farms_screen.dart';
import '../../features/finance/presentation/expenses_screen.dart';
import '../../features/finance/presentation/margins_screen.dart';
import '../../features/finance/presentation/monthly_report_screen.dart';
import '../../features/finance/presentation/receivables_screen.dart';
import '../../features/finance/presentation/sales_screen.dart';
import '../../features/inventory/presentation/feed_stock_screen.dart';
import '../../features/inventory/presentation/inventory_screen.dart';
import '../../features/livestock/presentation/livestock_movement_sheet.dart';
import '../../features/livestock/presentation/livestock_screen.dart';
import '../../features/livestock/presentation/mortality_screen.dart';
import '../../features/notifications/presentation/notifications_screen.dart';
import '../../features/overview/presentation/home_screen.dart';
import '../../features/platform/presentation/organization_detail_screen.dart';
import '../../features/platform/presentation/organizations_screen.dart';
import '../../features/platform/presentation/platform_dashboard_screen.dart';
import '../../features/platform/presentation/platform_farms_screen.dart';
import '../../features/platform/presentation/platform_screens.dart';
import '../../features/platform/presentation/whatsapp_support_screens.dart';
import '../../features/production/presentation/collection_screen.dart';
import '../../features/production/presentation/history_screen.dart';
import '../../features/production/presentation/production_screen.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/profile/presentation/settings_screen.dart';
import '../../features/users/presentation/users_screen.dart';
import 'nav_label.dart';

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
    this.builder,
    this.paramBuilder,
    this.parentTab,
  }) : assert(
         (builder == null) != (paramBuilder == null),
         'une route porte un builder, et un seul',
       );

  final String path;

  /// Onglet auquel cet ecran appartient quand il n'en est pas un lui-meme.
  ///
  /// LE MARQUEUR DOIT RESTER OU L'UTILISATEUR CROIT ETRE. Ouvrir le detail
  /// des ventes depuis l'onglet Finances faisait sauter le marqueur sur
  /// Effectif, le premier onglet, parce que `/sales` ne correspondait a
  /// aucun onglet et que la coquille repliait alors sur l'indice zero. On
  /// se retrouvait « dans Effectif » en lisant des ventes.
  ///
  /// Le meme ecran appartient a des onglets differents selon le role :
  /// `/sales` EST un onglet du gestionnaire, et un detail de Finances chez
  /// le responsable. La correspondance directe passe donc en premier, et
  /// ce champ ne sert que lorsqu'elle echoue.
  ///
  /// Les ecrans atteints depuis « Autres fonctionnalites » n'en declarent
  /// aucun : ils retombent sur Compte, qui est litteralement d'ou ils
  /// viennent.
  final String? parentTab;

  /// Titre affiche dans la barre haute. Peut differer du libelle de
  /// l'onglet, plus court par contrainte de place.
  final NavLabel title;

  /// Permission requise. Une URL forcee sans elle renvoie a l'accueil.
  final String permission;

  /// Ecran sans parametre : le cas courant.
  final Widget Function()? builder;

  /// Ecran qui lit un segment de son chemin, `/organizations/:id`.
  ///
  /// SEPARE DU BUILDER ORDINAIRE, pour que les vingt-cinq autres routes
  /// n'aient pas a declarer une map qu'elles n'emploient jamais.
  final Widget Function(Map<String, String> params)? paramBuilder;
}

/// Toutes les routes de la coquille.
///
/// Les ecrans encore vides portent la description de ce qu'ils
/// contiendront : c'est le cahier des charges de la suite, lisible a
/// l'endroit ou il sera implemente.
final List<ShellRouteSpec> shellRoutes = <ShellRouteSpec>[
  // --- Equipe plateforme -------------------------------------------------
  ShellRouteSpec(
    path: '/platform/dashboard',
    title: NavLabel.dashboard,
    permission: Permissions.organizationsManage,
    builder: PlatformDashboardScreen.new,
  ),
  ShellRouteSpec(
    path: '/organizations',
    title: NavLabel.customers,
    permission: Permissions.organizationsManage,
    builder: OrganizationsScreen.new,
  ),
  // `farms.update` ET NON `farms.create` : l'ecran liste les fermes et
  // permet de les renommer. Ouvrir une ferme appartient a Wousson, et le
  // droit a ete retire au responsable en meme temps que la policy.
  ShellRouteSpec(
    path: '/farms',
    title: NavLabel.farms,
    permission: Permissions.farmsUpdate,
    builder: FarmsScreen.new,
  ),
  ShellRouteSpec(
    path: '/users',
    title: NavLabel.users,
    permission: Permissions.usersManage,
    builder: UsersScreen.new,
  ),
  ShellRouteSpec(
    path: '/subscriptions',
    title: NavLabel.payment,
    permission: Permissions.billingManage,
    builder: SubscriptionsScreen.new,
  ),

  // --- Client ------------------------------------------------------------
  //
  // `/subscription` AU SINGULIER, ET CE N'EST PAS UNE COQUILLE. Le pluriel
  // au-dessus est la console Wousson, qui liste les abonnements de tous les
  // clients ; celui-ci est l'abonnement du responsable, le sien seul. Deux
  // publics, deux permissions, deux ecrans.
  ShellRouteSpec(
    path: '/subscription',
    title: NavLabel.subscription,
    permission: Permissions.billingPay,
    builder: SubscriptionScreen.new,
  ),
  ShellRouteSpec(
    path: '/subscription/history',
    title: NavLabel.subscriptionHistory,
    permission: Permissions.billingPay,
    builder: SubscriptionHistoryScreen.new,
  ),
  // `organizations.manage` et non `audit.read` : le responsable client
  // possede lui aussi `audit.read`, pour lire le journal de SA ferme. Cet
  // ecran-ci est la console de support de la plateforme. Les gater sur la
  // meme permission ferait apparaitre « Support » chez un client.
  //
  // TODO(PRODUCTION): le journal d'activite cote client, « qui a saisi
  // quoi, quand, depuis quel appareil », reste a construire. Il portera
  // `audit.read`, qui n'a aujourd'hui aucun ecran.
  // Annuaire de PLATEFORME : toutes les fermes, toutes organisations
  // confondues. A ne pas confondre avec `/farms`, l'ecran du responsable
  // client, qui ne montre que les siennes. Deux publics, deux perimetres,
  // deux ecrans.
  // Fiche d'un client. `parentTab` la rattache a l'onglet Clients : sans
  // lui, le marqueur sauterait sur le premier onglet des qu'on ouvre une
  // organisation.
  ShellRouteSpec(
    path: '/organizations/:id',
    title: NavLabel.customer,
    permission: Permissions.organizationsManage,
    paramBuilder: (params) =>
        OrganizationDetailScreen(organizationId: params['id']!),
  ),
  ShellRouteSpec(
    path: '/platform/farms',
    title: NavLabel.farms,
    permission: Permissions.organizationsManage,
    builder: PlatformFarmsScreen.new,
  ),
  ShellRouteSpec(
    path: '/support',
    title: NavLabel.support,
    permission: Permissions.organizationsManage,
    builder: SupportScreen.new,
  ),
  ShellRouteSpec(
    path: '/platform/whatsapp',
    title: NavLabel.whatsapp,
    permission: Permissions.organizationsManage,
    builder: WhatsappSupportScreen.new,
  ),
  ShellRouteSpec(
    path: '/platform/whatsapp/:id',
    title: NavLabel.whatsapp,
    permission: Permissions.organizationsManage,
    parentTab: '/platform/whatsapp',
    paramBuilder: (params) =>
        WhatsappConversationScreen(conversationId: params['id']!),
  ),
  // --- Responsable ferme -------------------------------------------------
  //
  // Accueil, Cheptel et Ponte (ADR-032). L'argent du mois vit sur
  // l'accueil ; ses listes s'y rattachent.
  ShellRouteSpec(
    path: '/home',
    title: NavLabel.home,
    permission: Permissions.reportsRead,
    builder: HomeScreen.new,
  ),
  ShellRouteSpec(
    path: '/production',
    title: NavLabel.laying,
    permission: Permissions.productionRead,
    builder: ProductionScreen.new,
  ),
  ShellRouteSpec(
    path: '/livestock',
    title: NavLabel.livestock,
    permission: Permissions.livestockRead,
    builder: LivestockScreen.new,
  ),
  // `inventory.read` : le stock se lit sans bloc (ADR-027). L'entree de
  // menu, plus stricte, le reserve au responsable, qui n'a pas l'Inventaire.
  ShellRouteSpec(
    path: '/stock-aliment',
    title: NavLabel.feedStock,
    permission: Permissions.inventoryRead,
    builder: FeedStockScreen.new,
  ),

  // --- Gestionnaire ferme ------------------------------------------------
  ShellRouteSpec(
    path: '/inventory',
    title: NavLabel.stock,
    permission: Permissions.inventoryCreate,
    builder: InventoryScreen.new,
  ),
  // `finance.read` et non `finance.create` : ces deux ecrans sont
  // l'historique detaille derriere les indicateurs Ventes et Depenses du
  // responsable, qui n'ecrit pas.
  //
  // Cela n'ouvre AUCUNE ecriture. Le bouton d'enregistrement et l'edition
  // d'une ligne sont gouvernes a l'interieur des ecrans, sur
  // `finance.create` : le responsable voit la liste, le gestionnaire voit
  // la liste et le bouton. Un seul ecran, deux droits.
  //
  // Les entrees de la barre laterale portent aussi `finance.read` : le
  // responsable y lit ses ventes et ses depenses, comme sur telephone
  // depuis son onglet Argent et son accueil (ADR-032).
  ShellRouteSpec(
    path: '/sales',
    title: NavLabel.sales,
    permission: Permissions.financeRead,
    builder: SalesScreen.new,
  ),
  ShellRouteSpec(
    path: '/expenses',
    title: NavLabel.expenses,
    permission: Permissions.financeRead,
    builder: ExpensesScreen.new,
    parentTab: '/home',
  ),

  // --- Gestes de terrain ---------------------------------------------------
  ShellRouteSpec(
    path: '/collection',
    title: NavLabel.collection,
    permission: Permissions.productionCreate,
    builder: CollectionScreen.new,
    parentTab: '/production',
  ),
  ShellRouteSpec(
    path: '/mortality',
    title: NavLabel.mortality,
    permission: Permissions.livestockMortalityCreate,
    builder: MortalityScreen.new,
  ),
  ShellRouteSpec(
    path: '/history',
    title: NavLabel.history,
    permission: Permissions.productionRead,
    builder: HistoryScreen.new,
    parentTab: '/production',
  ),

  // --- Cheptel, finances, plateforme -------------------------------------
  //
  // Ces ecrans etaient declares vides pour que la navigation Web montre le
  // produit en entier. Ils sont desormais construits : le registre ne
  // porte plus aucun ecran fictif.
  // AUCUN ONGLET PARENT, ET C'EST CE QUI LES REND ATTEIGNABLES. Sur
  // telephone ces deux ecrans s'ouvrent depuis « Autres fonctionnalites »,
  // donc depuis Compte, ou le marqueur doit rester : c'est litteralement
  // d'ou l'on vient. Les rattacher a Effectif les faisait disparaitre de
  // cette liste, `extrasFor` ecarte ce dont l'onglet parent est deja
  // dans la barre, et l'ecran Effectif ne les propose plus.
  //
  // Sur grand ecran rien ne change : la sidebar les porte nommement sous
  // Cheptel, et le marqueur suit la correspondance directe.
  ShellRouteSpec(
    path: '/arrivals',
    title: NavLabel.arrivals,
    permission: Permissions.livestockMovementCreate,
    builder: ArrivalsScreen.new,
  ),
  ShellRouteSpec(
    path: '/movements',
    title: NavLabel.movements,
    permission: Permissions.livestockMovementCreate,
    builder: MovementsScreen.new,
  ),
  ShellRouteSpec(
    path: '/receivables',
    title: NavLabel.receivables,
    permission: Permissions.financeRead,
    builder: ReceivablesScreen.new,
    parentTab: '/home',
  ),
  ShellRouteSpec(
    path: '/contacts',
    title: NavLabel.contacts,
    permission: Permissions.contactsRead,
    builder: ContactsScreen.new,
    parentTab: '/home',
  ),
  ShellRouteSpec(
    path: '/contacts/:id',
    title: NavLabel.contactCard,
    permission: Permissions.contactsRead,
    paramBuilder: (params) => ContactDetailScreen(contactId: params['id']!),
    parentTab: '/home',
  ),
  ShellRouteSpec(
    path: '/margins',
    title: NavLabel.margins,
    permission: Permissions.reportsRead,
    builder: MarginsScreen.new,
    parentTab: '/home',
  ),
  // `reports.read` et NON `finance.close` : le bilan se LIT sans pouvoir
  // etre arrete. Le gestionnaire n'a ni l'un ni l'autre, il a Ventes et
  // Depenses, qui sont ses gestes, mais le jour ou un role lirait les
  // resultats sans prononcer la cloture, l'ecran doit tenir sans lui. Le
  // bouton, lui, est gouverne a l'interieur sur `finance.close`.
  ShellRouteSpec(
    path: '/bilan',
    title: NavLabel.monthlyReport,
    permission: Permissions.reportsRead,
    builder: MonthlyReportScreen.new,
    parentTab: '/home',
  ),
  // --- Compte, identique pour tous les profils ---------------------------
  //
  // Ces ecrans ne dependent d'aucun role : ils portent tous
  // `profile.read`, que possede tout compte authentifie, equipe plateforme
  // comprise.
  ShellRouteSpec(
    path: '/account',
    title: NavLabel.account,
    permission: Permissions.profileRead,
    builder: ProfileScreen.new,
  ),
  ShellRouteSpec(
    path: '/parametres',
    title: NavLabel.settings,
    permission: Permissions.profileRead,
    builder: SettingsScreen.new,
  ),
  // LES ALERTES SONT ADRESSEES A UNE PERSONNE, pas a un role : tout compte
  // authentifie a la sienne, et n'y lit que la sienne.
  ShellRouteSpec(
    path: '/notifications',
    title: NavLabel.alerts,
    permission: Permissions.profileRead,
    builder: NotificationsScreen.new,
  ),
];

/// Route correspondant a ce chemin, si elle existe.
///
/// Le chemin le PLUS LONG l'emporte. Sans cela `/account/settings` serait
/// resolu par `/account`, declare avant lui : l'ecran serait bon, le titre
/// faux.
ShellRouteSpec? routeForPath(String location) {
  // Une requete ne change pas d'ecran : `/parametres?tab=securite` reste
  // `/parametres`.
  final path = location.split('?').first;

  ShellRouteSpec? best;
  for (final route in shellRoutes) {
    // Une route parametree ne correspond a rien litteralement :
    // `/organizations/abc` doit retomber sur `/organizations`, qui porte
    // la meme permission et designe le bon onglet.
    if (route.path.contains(':')) continue;

    final matches = path == route.path || path.startsWith('${route.path}/');
    if (matches && (best == null || route.path.length > best.path.length)) {
      best = route;
    }
  }
  return best;
}
