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
  /// `manage` touche au nom, a la devise et au fuseau -- ce qui engage la
  /// facturation et tous les montants deja enregistres. Ces deux reglages
  /// n'engagent que la facon de travailler, et c'est le responsable qui
  /// decide comment sa ferme travaille.
  static const String organizationsSettings = 'organizations.settings';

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

  /// Enregistrer une mortalite. Ouvert a l'agent terrain.
  static const String livestockMortalityCreate = 'livestock.mortality.create';

  /// Reforme et transfert. Reserve au gestionnaire et au responsable.
  static const String livestockMovementCreate = 'livestock.movement.create';

  // --- Production --------------------------------------------------------
  static const String productionRead = 'production.read';
  static const String productionCreate = 'production.create';
  static const String productionUpdate = 'production.update';

  // --- Stocks ------------------------------------------------------------
  static const String inventoryRead = 'inventory.read';

  /// Entree de stock : achat, correction a la hausse.
  static const String inventoryCreate = 'inventory.create';

  /// Sortie de stock : consommation, perte. Ouvert a l'agent terrain.
  static const String inventoryConsume = 'inventory.consume';

  static const String inventoryUpdate = 'inventory.update';

  // --- Finances ----------------------------------------------------------
  static const String financeRead = 'finance.read';
  static const String financeCreate = 'finance.create';

  /// Confirmer une ecriture, la faire passer de brouillon a confirmee.
  static const String financeApprove = 'finance.approve';

  /// Arreter un mois revolu. Ce qu'il contient devient immuable, pour
  /// tous les roles et sans reouverture (ADR-016).
  static const String financeClose = 'finance.close';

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
  /// pas l'abonnement de l'organisation ; l'agent n'a jamais vu cet ecran.
  static const String billingPay = 'billing.pay';

  /// Son propre profil. Accessible a tout compte authentifie, y compris a
  /// l'equipe plateforme, qui n'appartient a aucune organisation.
  static const String profileRead = 'profile.read';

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
    farmsRead,
    farmsCreate,
    farmsUpdate,
    usersRead,
    usersManage,
    invitationsRead,
    invitationsManage,
    livestockRead,
    livestockMortalityCreate,
    livestockMovementCreate,
    productionRead,
    productionCreate,
    productionUpdate,
    inventoryRead,
    inventoryCreate,
    inventoryConsume,
    inventoryUpdate,
    financeRead,
    financeCreate,
    financeApprove,
    financeClose,
    dashboardRead,
    reportsRead,
    billingRead,
    billingManage,
    billingPay,
    auditRead,
    profileRead,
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
  //   agent terrain    produit la donnee de base   (collecte, mortalite,
  //                                                 sortie d'aliment)
  //   gestionnaire     tient les comptes           (stocks, ventes,
  //                                                 depenses)
  //   responsable      decide et lit les resultats (arrivages, reformes,
  //                                                 structure, indicateurs)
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

    Permissions.farmsRead,

    // PAS `farms.create`. Le droit existait sans le geste : aucun ecran
    // ne le proposait. Une ferme neuve doit etre MISE EN SERVICE --
    // effectif de depart, perimetre, membres -- sans quoi elle fausse les
    // moyennes de l'organisation des sa creation. C'est Wousson qui s'en
    // charge. Il garde `farms.update` : renommer sa ferme et corriger son
    // adresse sont ses affaires.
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
    // saisie de la collecte est le geste de l'agent, et le partager rendait
    // indiscernable qui avait reellement compte. Voir l'ADR-011, abandonnee.
    Permissions.productionRead,
    Permissions.inventoryRead,

    // Finances : lecture seule egalement. Le gestionnaire enregistre.
    //
    // Sauf la cloture, qui est son geste et le sien seul : arreter un mois
    // rend immuable ce que le gestionnaire y a saisi. Donner le verrou a
    // celui qui ecrit reviendrait a n'en pas avoir (ADR-016).
    Permissions.financeRead,
    Permissions.financeClose,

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
  };

  /// Permissions du gestionnaire ferme.
  ///
  /// Le bras administratif : il tient les stocks et les comptes. Il ne
  /// touche pas au cheptel -- enregistrer un arrivage ou decider d'une
  /// reforme sont des actes de responsable -- et il ne saisit pas la
  /// collecte, qui est le geste de l'agent.
  ///
  /// Il consulte la production et le cheptel parce qu'il en a besoin pour
  /// ses ecritures : une vente de poules suppose de savoir combien il y en
  /// a.
  static const Set<String> _farmOperator = <String>{
    Permissions.organizationsRead,
    Permissions.farmsRead,
    Permissions.usersRead,

    // Le cheptel : il l'enregistre, il ne le compte pas. Arrivages,
    // reformes, transferts, sorties -- `docs/roles-access.md` le lui
    // donnait deja, la policy ne suivait pas.
    //
    // PAS `livestock.mortality.create` : compter les poules mortes est le
    // geste de l'agent, et de lui seul. C'est ce qui rend l'origine d'une
    // mortalite certaine.
    Permissions.livestockRead,
    Permissions.livestockMovementCreate,

    Permissions.productionRead,

    // Les stocks sont son domaine : livraisons, inventaires, ajustements.
    // Pas `inventory.consume` : sortir l'aliment pour les poules est un
    // geste de terrain.
    Permissions.inventoryRead,
    Permissions.inventoryCreate,
    Permissions.inventoryUpdate,

    // Les finances aussi : depenses, ventes, paiements, creances.
    Permissions.financeRead,
    Permissions.financeCreate,
    Permissions.financeApprove,

    Permissions.dashboardRead,
    Permissions.billingRead,
    Permissions.profileRead,
  };

  /// Permissions de l'agent terrain.
  ///
  /// « Saisir rapidement les donnees de terrain. » Aucun acces aux
  /// finances, meme en lecture. Il lit le cheptel parce qu'il doit voir
  /// l'effectif sur lequel il saisit.
  ///
  /// IL EST LE SEUL A PRODUIRE LA DONNEE DE BASE : collecte, mortalite,
  /// sortie d'aliment. Personne d'autre n'a ces trois droits, et c'est ce
  /// qui rend l'origine d'une saisie certaine.
  ///
  /// `production.update` lui appartient aussi : celui qui a compte est
  /// celui qui corrige. Le lui retirer laisserait une saisie erronee sans
  /// personne pour la reprendre.
  static const Set<String> _fieldAgent = <String>{
    Permissions.organizationsRead,
    Permissions.farmsRead,
    Permissions.usersRead,
    Permissions.livestockRead,

    Permissions.livestockMortalityCreate,
    Permissions.productionRead,
    Permissions.productionCreate,
    Permissions.productionUpdate,
    Permissions.inventoryRead,
    Permissions.inventoryConsume,

    Permissions.profileRead,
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
    OrgRole.fieldAgent => _fieldAgent,
  };

  /// Permissions accordees a l'equipe plateforme.
  static Set<String> get forPlatformAdmin => _platformAdmin;

  /// Matrice complete, pour les tests et l'export vers le controle de
  /// coherence avec PostgreSQL.
  static Map<String, Set<String>> get asMap => <String, Set<String>>{
    for (final role in OrgRole.values) role.wireName: forOrgRole(role),
    'platform_admin': _platformAdmin,
  };
}
