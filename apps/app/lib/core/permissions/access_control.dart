/// Point d'entree unique du controle d'acces cote interface.
///
/// ```dart
/// if (access.can(Permissions.productionCreate)) { ... }
/// if (access.canInFarm(Permissions.salesCreate, farmId)) { ... }
/// ```
///
/// `docs/roles-access.md` l'exige : aucun test de role disperse dans le
/// code. On n'ecrit jamais `if (user.role == 'farm_manager')`. On demande
/// une permission, pas un role.
///
/// RAPPEL. Cette couche sert a afficher ou masquer. Elle n'est pas la
/// securite. Un gestionnaire qui contournerait l'interface et appellerait
/// l'API directement serait refuse par les politiques RLS de PostgreSQL,
/// et c'est la que se joue la protection reelle.
library;

import 'package:flutter/foundation.dart';

import 'access_scope.dart';
import 'permissions.dart';

/// Evalue les permissions de l'utilisateur courant.
@immutable
class AccessControl {
  const AccessControl(this.scope);

  /// Utilisateur non connecte : aucune permission.
  const AccessControl.signedOut() : scope = const AccessScope.signedOut();

  final AccessScope scope;

  /// L'utilisateur dispose-t-il de cette permission ?
  ///
  /// Un code inconnu est une erreur de programmation : l'assertion arrete
  /// net en developpement. En production, la reponse est `false`. Une
  /// permission qu'on ne sait pas evaluer se refuse, elle ne s'accorde
  /// pas.
  bool can(String permission) {
    assert(
      Permissions.all.contains(permission),
      'Permission inconnue : "$permission". '
      'Ajouter la constante dans Permissions, ou corriger la faute de frappe.',
    );
    if (!Permissions.all.contains(permission)) return false;

    return _granted.contains(permission);
  }

  /// L'utilisateur dispose-t-il de cette permission **sur cette ferme** ?
  ///
  /// Le role dit ce qu'on peut faire, le perimetre dit sur quelles
  /// donnees. Les deux sont necessaires : c'est la regle de scope de
  /// `docs/roles-access.md`.
  bool canInFarm(String permission, String farmId) =>
      can(permission) && scope.coversFarm(farmId);

  /// L'utilisateur dispose-t-il de cette permission dans cette
  /// organisation ?
  bool canInOrganization(String permission, String organizationId) =>
      can(permission) &&
      (scope.coversOrganization(organizationId) ||
          (scope.isPlatformAdmin && scope.isSignedIn));

  /// Toutes les permissions a la fois.
  bool canAll(Iterable<String> permissions) => permissions.every(can);

  /// Au moins une des permissions.
  bool canAny(Iterable<String> permissions) => permissions.any(can);

  /// Permissions effectives de l'utilisateur courant.
  ///
  /// Un membre non actif n'en a aucune, quel que soit son role : c'est ce
  /// qui rend une suspension immediatement visible dans l'interface, sans
  /// attendre l'expiration du jeton.
  Set<String> get _granted {
    if (!scope.isSignedIn) return const <String>{};

    // LA DEMONSTRATION SE LIT, ELLE NE S'ECRIT PAS (ADR-025). Le serveur
    // refuserait de toute facon : aucune policy d'ecriture ne s'y ouvre.
    if (scope.isDemo) return PermissionMatrix.forDemoVisitor;

    final granted = <String>{};

    if (scope.isActiveMember) {
      granted.addAll(PermissionMatrix.forMember(scope.role!, scope.duties));
    }
    if (scope.isPlatformAdmin) {
      granted.addAll(PermissionMatrix.forPlatformAdmin);
    }

    return granted;
  }

  /// Vue lisible des permissions accordees. Utile aux tests et au
  /// diagnostic ; ne pas s'en servir pour piloter l'interface, qui doit
  /// passer par [can].
  Set<String> get grantedPermissions => Set<String>.unmodifiable(_granted);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AccessControl &&
          other.scope.userId == scope.userId &&
          other.scope.organizationId == scope.organizationId &&
          other.scope.role == scope.role &&
          setEquals(other.scope.duties, scope.duties) &&
          other.scope.status == scope.status &&
          other.scope.isPlatformAdmin == scope.isPlatformAdmin &&
          other.scope.isDemo == scope.isDemo &&
          setEquals(other.scope.farmIds, scope.farmIds);

  @override
  int get hashCode => Object.hash(
    scope.userId,
    scope.organizationId,
    scope.role,
    Object.hashAllUnordered(scope.duties),
    scope.status,
    scope.isPlatformAdmin,
    scope.isDemo,
    Object.hashAllUnordered(scope.farmIds),
  );
}
