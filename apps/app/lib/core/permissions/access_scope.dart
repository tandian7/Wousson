/// Perimetre d'acces de l'utilisateur courant.
///
/// « Le role seul ne determine pas l'acces. Le perimetre compte aussi. »
/// Voir `docs/roles-access.md`, section Scope.
///
/// C'est le pendant Dart de ce que calculent `app.current_user_org_ids()`
/// et `app.current_user_farm_ids()` cote PostgreSQL. La liste des fermes
/// est fournie par le serveur, jamais deduite ici : un client ne peut pas
/// s'attribuer une ferme en modifiant un objet local.
library;

import '../identity/user_context.dart';
import 'roles.dart';

/// Qui est l'utilisateur, et sur quelles donnees.
class AccessScope {
  const AccessScope({
    required this.userId,
    required this.organizationId,
    required this.role,
    this.duties = const <MemberDuty>{},
    required this.status,
    required this.farmIds,
    this.isPlatformAdmin = false,
    this.legalPending = false,
    this.canCreateOrganization = false,
    this.isDemo = false,
  });

  /// Aucun acces. Utilisateur non connecte, ou session expiree.
  const AccessScope.signedOut()
    : userId = null,
      organizationId = null,
      role = null,
      duties = const <MemberDuty>{},
      status = null,
      farmIds = const <String>{},
      isPlatformAdmin = false,
      legalPending = false,
      canCreateOrganization = false,
      isDemo = false;

  /// Membre de l'equipe Wousson, hors de toute organisation cliente.
  const AccessScope.platform({required String this.userId})
    : organizationId = null,
      role = null,
      duties = const <MemberDuty>{},
      status = null,
      farmIds = const <String>{},
      isPlatformAdmin = true,
      legalPending = false,
      canCreateOrganization = false,
      isDemo = false;

  /// Perimetre deduit du contexte resolu par le serveur.
  ///
  /// C'est le seul chemin de construction employe par l'application. Les
  /// autres constructeurs servent aux tests et a l'etat hors session.
  factory AccessScope.fromContext(UserContext context) {
    if (context.isSignedOut) return const AccessScope.signedOut();

    return AccessScope(
      userId: context.userId,
      organizationId: context.organizationId,
      role: context.role,
      duties: context.duties,
      status: context.status,
      farmIds: context.farmIds,
      isPlatformAdmin: context.isPlatformAdmin,
      legalPending: context.legalPending,
      canCreateOrganization: context.canCreateOrganization,
      isDemo: context.isDemo,
    );
  }

  final String? userId;
  final String? organizationId;
  final OrgRole? role;

  /// Blocs de gestes attribues par le responsable (ADR-027).
  final Set<MemberDuty> duties;
  final MemberStatus? status;

  /// Fermes auxquelles l'utilisateur a acces, telles que resolues par le
  /// serveur. Pour un responsable, toutes les fermes de son organisation ;
  /// pour les autres roles, uniquement celles ou il est rattache.
  final Set<String> farmIds;

  /// Appartenance a l'equipe plateforme.
  ///
  /// Ce n'est pas un role d'organisation : un utilisateur client ne peut
  /// pas l'obtenir. Voir [OrgRole].
  final bool isPlatformAdmin;

  /// Une version des conditions reste a accepter (ADR-023). Ce n'est pas
  /// un droit : le routeur s'en sert pour amener a l'ecran d'acceptation.
  final bool legalPending;

  /// Aucune appartenance : ce compte peut creer son organisation.
  final bool canCreateOrganization;

  /// Visite de la demonstration (ADR-025). Les permissions se reduisent
  /// a la lecture, quel que soit le role.
  final bool isDemo;

  /// L'utilisateur est-il identifie ?
  bool get isSignedIn => userId != null;

  /// Le membre est-il en etat d'acceder aux donnees ?
  ///
  /// Meme regle que PostgreSQL : seul le statut `active` ouvre un acces.
  /// Un membre invite, suspendu ou desactive n'obtient rien, meme si son
  /// jeton d'authentification est encore valide.
  bool get isActiveMember =>
      organizationId != null && role != null && (status?.grantsAccess ?? false);

  /// L'utilisateur a-t-il un quelconque acces ?
  bool get hasAccess => isActiveMember || (isPlatformAdmin && isSignedIn);

  /// La ferme donnee est-elle dans le perimetre ?
  bool coversFarm(String farmId) => farmIds.contains(farmId);

  /// L'organisation donnee est-elle celle de l'utilisateur ?
  bool coversOrganization(String id) =>
      organizationId != null && organizationId == id;

  AccessScope copyWith({
    String? userId,
    String? organizationId,
    OrgRole? role,
    Set<MemberDuty>? duties,
    MemberStatus? status,
    Set<String>? farmIds,
    bool? isPlatformAdmin,
  }) {
    return AccessScope(
      userId: userId ?? this.userId,
      organizationId: organizationId ?? this.organizationId,
      role: role ?? this.role,
      duties: duties ?? this.duties,
      status: status ?? this.status,
      farmIds: farmIds ?? this.farmIds,
      isPlatformAdmin: isPlatformAdmin ?? this.isPlatformAdmin,
      isDemo: isDemo,
    );
  }

  @override
  String toString() =>
      'AccessScope(organization: $organizationId, role: ${role?.wireName}, '
      'status: ${status?.wireName}, farms: ${farmIds.length}, '
      'platform: $isPlatformAdmin)';
}
