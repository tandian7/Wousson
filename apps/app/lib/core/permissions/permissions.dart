/// Catalogue des permissions et matrice des roles.
///
/// C'EST UNE COUCHE D'AFFICHAGE. Elle decide de montrer ou de masquer un
/// bouton, jamais de ce qui est reellement autorise. La securite est
/// assuree par les politiques RLS de PostgreSQL, et par elles seules.
/// Un appel direct a l'API doit etre refuse meme si l'interface a laisse
/// passer.
///
/// La matrice ci-dessous reproduit celle de `docs/roles-access.md` et,
/// pour les permissions qui correspondent a une operation sur une table,
/// les politiques de `supabase/migrations/*_rls_policies.sql`.
///
/// Cette correspondance est verifiee automatiquement : voir
/// `supabase/tests/permission-parity.mjs`, qui interroge PostgreSQL role
/// par role et echoue si l'interface et la base ne disent pas la meme
/// chose.
library;

import 'roles.dart';

/// Codes de permission.
///
/// Les codes sont des chaines pour que l'usage reste lisible :
/// `access.can('production.create')`. Les constantes de cette classe
/// evitent les fautes de frappe, et [Permissions.all] permet de detecter
/// un code inconnu.
abstract final class Permissions {
  const Permissions._();

  // --- Organisation ------------------------------------------------------
  static const String organizationsRead = 'organizations.read';
  static const String organizationsManage = 'organizations.manage';

  /// Regler l'exploitation : fenetre de saisie, delai de creance.
  ///
  /// DISTINCTE DE `organizations.manage`, et il ne faut pas les confondre.
  /// `manage` touche au nom, a la devise et au fuseau, ce qui engage la
  /// facturation et tous les montants deja enregistres. Ces deux reglages
  /// n'engagent que la facon de travailler, et c'est le responsable qui
  /// decide comment sa ferme travaille.
  static const String organizationsSettings = 'organizations.settings';

  /// Demander la suppression de l'organisation, et annuler la demande
  /// (ADR-026). Au seul responsable : l'equipe execute, elle ne decide pas.
  static const String organizationsDelete = 'organizations.delete';

  // --- Fermes ------------------------------------------------------------
  static const String farmsRead = 'farms.read';
  static const String farmsCreate = 'farms.create';
  static const String farmsUpdate = 'farms.update';

  // --- Utilisateurs ------------------------------------------------------
  static const String usersRead = 'users.read';
  static const String usersManage = 'users.manage';
  static const String invitationsRead = 'invitations.read';
  static const String invitationsManage = 'invitations.manage';

  // --- Cheptel -----------------------------------------------------------
  //
  // `houses.*` et `flocks.*` ont disparu : la ferme porte le cheptel, il
  // n'y a plus ni batiment ni lot. Voir ADR-009.
  static const String livestockRead = 'livestock.read';

  /// Enregistrer une mortalite. Au bloc Collecte, et a lui seul (ADR-027).
  static const String livestockMortalityCreate = 'livestock.mortality.create';

  /// Effacer une mortalite mal saisie, mois ouvert (ADR-028). Au bloc
  /// Collecte, et au responsable par son role.
  static const String livestockMortalityDelete = 'livestock.mortality.delete';

  /// Reforme et transfert. Au responsable, et au bloc Collecte.
  static const String livestockMovementCreate = 'livestock.movement.create';

  /// Mise en ponte. Au bloc Collecte seul, comme la mortalite.
  static const String livestockLayingStartCreate =
      'livestock.laying_start.create';

  // --- Production --------------------------------------------------------
  static const String productionRead = 'production.read';
  static const String productionCreate = 'production.create';
  static const String productionUpdate = 'production.update';

  /// Effacer une collecte mal saisie, mois ouvert (ADR-028). Au bloc
  /// Collecte, et au responsable par son role.
  static const String productionDelete = 'production.delete';

  // --- Stocks ------------------------------------------------------------
  static const String inventoryRead = 'inventory.read';

  /// Entree de stock : achat, correction a la hausse.
  static const String inventoryCreate = 'inventory.create';

  /// Sortie de stock : consommation, perte.
  static const String inventoryConsume = 'inventory.consume';

  static const String inventoryUpdate = 'inventory.update';

  // --- Finances ----------------------------------------------------------
  static const String financeRead = 'finance.read';

  // Ventes et depenses se saisissent et se confirment separement : ce sont
  // deux blocs, qu'une ferme confie souvent a deux personnes (ADR-027).
  // `finance.create` et `finance.approve` les couvraient ensemble.
  static const String salesCreate = 'sales.create';

  /// Confirmer une vente ou un encaissement.
  static const String salesApprove = 'sales.approve';

  static const String expensesCreate = 'expenses.create';

  /// Confirmer une depense.
  static const String expensesApprove = 'expenses.approve';

  /// Arreter un mois revolu. Ce qu'il contient devient immuable, pour
  /// tous les roles et sans reouverture (ADR-016).
  static const String financeClose = 'finance.close';

  // --- Carnet (ADR-049) --------------------------------------------------
  /// Lire le carnet : il porte des téléphones, il suit la lecture des finances.
  static const String contactsRead = 'contacts.read';

  /// Créer ou corriger une fiche, depuis le carnet ou un formulaire.
  static const String contactsWrite = 'contacts.write';

  /// Archiver, fusionner, effacer une fiche.
  static const String contactsManage = 'contacts.manage';

  /// Relancer un client qui doit de l’argent (ADR-050).
  static const String receivablesRemind = 'receivables.remind';

  /// Sortir écritures, bilan ou relevé de l’application (ADR-051).
  static const String exportsCreate = 'exports.create';

  // --- Pilotage ----------------------------------------------------------
  static const String dashboardRead = 'dashboard.read';
  static const String reportsRead = 'reports.read';

  // --- Abonnement --------------------------------------------------------
  static const String billingRead = 'billing.read';
  static const String billingManage = 'billing.manage';

  /// Regler l'abonnement de son organisation (ADR-019).
  ///
  /// DISTINCTE DE [billingManage], qui reste a l'equipe Wousson : celle-ci
  /// ouvre une intention de reglement et rend une reference, elle n'ecrit
  /// aucun abonnement. C'est un webhook signe qui prolonge la periode.
  ///
  /// LE SEUL RESPONSABLE. Le gestionnaire tient les comptes de la ferme,
  /// pas l'abonnement de l'organisation.
  static const String billingPay = 'billing.pay';

  /// Son propre profil. Accessible a tout compte authentifie, y compris a
  /// l'equipe plateforme, qui n'appartient a aucune organisation.
  static const String profileRead = 'profile.read';

  /// Fermer son propre compte (ADR-039). Aux deux roles clients ; l'equipe
  /// Wousson gere les siens hors de l'application.
  static const String profileDelete = 'profile.delete';

  // --- Traçabilite -------------------------------------------------------
  static const String auditRead = 'audit.read';

  // `sync.read` a disparu avec la file de synchronisation (ADR-008). Elle
  // n'ouvrait qu'une table, `sync_operations`, qui n'existe plus.

  /// Tous les codes connus. Un code absent de cet ensemble est une erreur
  /// de programmation, pas une permission refusee.
  static const Set<String> all = <String>{
    organizationsRead,
    organizationsManage,
    organizationsSettings,
    organizationsDelete,
    farmsRead,
    farmsCreate,
    farmsUpdate,
    usersRead,
    usersManage,
    invitationsRead,
    invitationsManage,
    livestockRead,
    livestockMortalityCreate,
    livestockMortalityDelete,
    livestockMovementCreate,
    livestockLayingStartCreate,
    productionRead,
    productionCreate,
    productionUpdate,
    productionDelete,
    inventoryRead,
    inventoryCreate,
    inventoryConsume,
    inventoryUpdate,
    financeRead,
    salesCreate,
    salesApprove,
    expensesCreate,
    expensesApprove,
    financeClose,
    contactsRead,
    contactsWrite,
    contactsManage,
    receivablesRemind,
    exportsCreate,
    dashboardRead,
    reportsRead,
    billingRead,
    billingManage,
    billingPay,
    auditRead,
    profileRead,
    profileDelete,
  };
}

/// Matrice des permissions par role.
abstract final class PermissionMatrix {
  const PermissionMatrix._();

  // ===================================================================
  // UN GESTE APPARTIENT A UN SEUL ROLE
  //
  // Regle de conception, posee apres un audit qui a montre trois roles
  // clients aux perimetres presque identiques : le responsable disposait
  // de 21 entrees de navigation, le gestionnaire de 18, et les deux
  // pouvaient saisir la collecte a la place de l'agent.
  //
  // La repartition suit QUI FAIT LE GESTE, pas qui est le plus haut
  // place :
  //
  //   gestionnaire   fait tourner la ferme       (collecte, mortalite,
  //                                               stocks, ventes, depenses)
  //   responsable    decide et lit les resultats (arrivages, reformes,
  //                                               structure, indicateurs)
  //
  // Ils etaient trois. L'agent terrain a disparu et le gestionnaire a
  // repris ses quatre droits (ADR-020) : la regle n'a pas ete levee, elle
  // s'applique a une equipe qui a un membre de moins.
  //
  // DEPUIS L'ADR-027, LES GESTES DE TERRAIN APPARTIENNENT A DES BLOCS, pas a
  // un role. Le responsable les attribue, a lui-meme compris ; le role ne
  // porte plus que la lecture et la decision.
  //
  // Un role qui a besoin de VOIR obtient `.read`. Il n'obtient `.create`
  // que s'il execute reellement le geste. Donner l'ecriture « au cas ou »
  // recree exactement la confusion qu'on vient de defaire.
  // ===================================================================

  /// Permissions du responsable ferme.
  ///
  /// Il decide et il lit. Il ne saisit ni mortalite, ni mouvement de
  /// stock, ni depense : ce sont les gestes de ses equipes, et les lui
  /// donner rendrait indiscernable qui a reellement fait quoi.
  ///
  /// Ce qui lui reste en ecriture releve de la DECISION : enregistrer un
  /// arrivage ou une reforme, ouvrir une ferme, inviter un utilisateur.
  ///
  /// La collecte du jour lui avait ete ouverte un temps, puis reprise :
  /// voir [ADR-011](../../../../docs/architecture/ADR-011-le-responsable-saisit-la-collecte.md),
  /// abandonnee. Il lit la production, il ne la produit pas.
  static const Set<String> _farmManager = <String>{
    Permissions.organizationsRead,

    // Il decide comment sa ferme travaille : jusqu'ou la saisie remonte,
    // au bout de combien de jours un impaye est en retard. Pas le nom de
    // l'organisation ni sa devise, qui engagent la facturation.
    Permissions.organizationsSettings,
    Permissions.organizationsDelete,

    Permissions.farmsRead,

    // Il ouvre ses fermes (ADR-042) : depuis l'inscription en libre-service,
    // personne d'autre ne le peut pour lui.
    Permissions.farmsCreate,
    Permissions.farmsUpdate,
    Permissions.usersRead,
    Permissions.usersManage,
    Permissions.invitationsRead,
    Permissions.invitationsManage,

    // Le cheptel est son domaine : c'est lui qui enregistre un arrivage,
    // decide d'une reforme ou d'un transfert entre fermes.
    Permissions.livestockRead,
    Permissions.livestockMovementCreate,

    // Production et stocks : LECTURE SEULE. Il consulte le taux de ponte
    // et l'etat des stocks, il ne saisit ni collecte ni mouvement.
    //
    // `production.create` lui a ete accorde un temps, puis repris : la
    // collecte est le geste du gestionnaire, et la partager rendait
    // indiscernable qui avait reellement compte. Voir l'ADR-011, abandonnee.
    Permissions.productionRead,
    Permissions.inventoryRead,

    // Effacer ce qu'un membre a mal saisi n'est pas saisir : c'est lui qui
    // nettoie, bloc ou non (ADR-028).
    Permissions.productionDelete,
    Permissions.livestockMortalityDelete,

    // Finances : lecture seule egalement. Le gestionnaire enregistre.
    //
    // Sauf la cloture, qui est son geste et le sien seul : arreter un mois
    // rend immuable ce que le gestionnaire y a saisi. Donner le verrou a
    // celui qui ecrit reviendrait a n'en pas avoir (ADR-016).
    Permissions.financeRead,
    Permissions.financeClose,

    // Le carnet se lit avec les finances. Archiver et fusionner touchent
    // l'historique de toute l'organisation : c'est une décision (ADR-049).
    Permissions.contactsRead,
    Permissions.contactsManage,

    // L’argent lui revient, et relancer n’écrit rien en comptabilité : il
    // relance sans le bloc Ventes (ADR-050).
    Permissions.receivablesRemind,
    // Un export ne se retire plus : c’est une décision (ADR-051).
    Permissions.exportsCreate,

    // `reports.read` et NON `dashboard.read`. Les deux se ressemblaient
    // au point que « Accueil » et « Activite » apparaissaient chez les deux
    // roles, pour la meme permission.
    //
    //   dashboard.read  l'ecran d'activite courante   gestionnaire
    //   reports.read    indicateurs et syntheses      responsable
    //
    // Le responsable lit des resultats ; le gestionnaire suit ce qui se
    // passe aujourd'hui.
    Permissions.reportsRead,

    Permissions.billingRead,
    Permissions.billingPay,
    Permissions.auditRead,
    Permissions.profileRead,
    Permissions.profileDelete,
  };

  /// Permissions du gestionnaire ferme, avant ses blocs.
  ///
  /// IL LIT TOUT CE QUE SA FERME PRODUIT, et ne saisit que ce que ses blocs
  /// lui ouvrent (ADR-027). Sans bloc, c'est un associe ou un comptable.
  ///
  /// Ce qu'il n'a jamais releve de la DECISION : la structure de
  /// l'organisation, la cloture d'un mois. Ce sont les gestes du
  /// responsable.
  static const Set<String> _farmOperator = <String>{
    Permissions.organizationsRead,
    Permissions.farmsRead,
    Permissions.usersRead,
    Permissions.livestockRead,
    Permissions.productionRead,
    Permissions.inventoryRead,
    Permissions.financeRead,
    Permissions.contactsRead,
    Permissions.dashboardRead,
    Permissions.billingRead,
    Permissions.profileRead,
    Permissions.profileDelete,
  };

  /// Ce que chaque bloc ouvre, quel que soit le role (ADR-027).
  ///
  /// UN BLOC S'ATTRIBUE EN ENTIER. Celui qui compte corrige ce qu'il a
  /// compte ; celui qui vend confirme ses ventes. Separer ces gestes
  /// produirait des droits incoherents, « confirme une vente qu'il ne peut
  /// pas saisir ».
  static const Map<MemberDuty, Set<String>> _duties = <MemberDuty, Set<String>>{
    MemberDuty.collection: <String>{
      Permissions.productionCreate,
      Permissions.productionUpdate,
      Permissions.productionDelete,
      Permissions.livestockMortalityCreate,
      Permissions.livestockMortalityDelete,
      Permissions.livestockLayingStartCreate,
      Permissions.livestockMovementCreate,
    },
    MemberDuty.inventory: <String>{
      Permissions.inventoryCreate,
      Permissions.inventoryConsume,
      Permissions.inventoryUpdate,
    },
    MemberDuty.sales: <String>{
      Permissions.salesCreate,
      Permissions.salesApprove,
      Permissions.contactsWrite,
      Permissions.receivablesRemind,
    },
    MemberDuty.expenses: <String>{
      Permissions.expensesCreate,
      Permissions.expensesApprove,
      Permissions.contactsWrite,
    },
  };

  /// Permissions de l'equipe plateforme.
  ///
  /// C'est elle qui ouvre les comptes clients : elle cree les
  /// organisations, leurs fermes, et invite leur responsable. Sans ces
  /// droits, une organisation nouvelle serait inexploitable, puisque seul
  /// un responsable peut inviter et qu'il n'y en aurait aucun.
  ///
  /// Creer une ferme est un acte de STRUCTURE. Cela n'ouvre aucun acces aux
  /// donnees d'EXPLOITATION : ni collecte, ni cheptel, ni stock, ni
  /// finance. C'est la frontiere de `docs/architecture/ADR-004`, et elle
  /// tient.
  static const Set<String> _platformAdmin = <String>{
    Permissions.organizationsRead,
    Permissions.organizationsManage,
    Permissions.farmsRead,
    Permissions.farmsCreate,
    Permissions.farmsUpdate,
    Permissions.usersRead,
    Permissions.usersManage,
    Permissions.invitationsRead,
    Permissions.invitationsManage,
    Permissions.billingRead,
    Permissions.billingManage,
    Permissions.auditRead,
    Permissions.profileRead,
  };

  /// Permissions accordees a un role client.
  static Set<String> forOrgRole(OrgRole role) => switch (role) {
    OrgRole.farmManager => _farmManager,
    OrgRole.farmOperator => _farmOperator,
  };

  /// Permissions ouvertes par un bloc.
  static Set<String> forDuty(MemberDuty duty) => _duties[duty]!;

  /// Permissions d'un membre : celles de son role, plus celles de ses
  /// blocs. Le seul endroit ou elles se combinent.
  static Set<String> forMember(OrgRole role, Set<MemberDuty> duties) =>
      <String>{
        ...forOrgRole(role),
        for (final duty in duties) ...forDuty(duty),
      };

  /// Permissions accordees a l'equipe plateforme.
  static Set<String> get forPlatformAdmin => _platformAdmin;

  /// Profils eprouves par le controle de parite avec PostgreSQL.
  ///
  /// PAR PROFIL ET NON PAR ROLE depuis l'ADR-027 : chaque bloc est
  /// eprouve seul, chez un gestionnaire, et les quatre ensemble chez un
  /// responsable. `permission-parity.mjs` pose en base les blocs de chaque
  /// profil avant de le sonder.
  static Map<String, Set<String>> get asMap => <String, Set<String>>{
    'farm_manager': forMember(OrgRole.farmManager, const <MemberDuty>{}),
    'farm_manager_all_duties': forMember(
      OrgRole.farmManager,
      MemberDuty.values.toSet(),
    ),
    'farm_operator': forMember(OrgRole.farmOperator, MemberDuty.values.toSet()),
    for (final duty in MemberDuty.values)
      'farm_operator_${duty.wireName}': forMember(
        OrgRole.farmOperator,
        <MemberDuty>{duty},
      ),
    'farm_operator_no_duty': forMember(
      OrgRole.farmOperator,
      const <MemberDuty>{},
    ),
    'platform_admin': _platformAdmin,
  };
}
