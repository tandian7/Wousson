import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/providers.dart';
import 'package:wousson/core/identity/user_context.dart';
import 'package:wousson/core/permissions/access_control.dart';
import 'package:wousson/core/permissions/access_scope.dart';
import 'package:wousson/core/permissions/permissions.dart';
import 'package:wousson/core/permissions/roles.dart';

/// Reponse type de `public.current_user_context()`.
Map<String, Object?> contextJson({
  bool authenticated = true,
  String? userId = 'user-1',
  bool isPlatformAdmin = false,
  String? organizationId,
  String? role,
  String? status,
  List<String> farmIds = const <String>[],
  List<String> duties = const <String>[],
}) {
  return <String, Object?>{
    'authenticated': authenticated,
    'user_id': userId,
    'email': 'membre@test.invalid',
    'full_name': 'Mariama Diallo',
    'is_platform_admin': isPlatformAdmin,
    'organization_id': organizationId,
    'organization_name': organizationId == null ? null : 'Ferme Demo',
    'organization_currency': organizationId == null ? null : 'GNF',
    'role': role,
    'status': status,
    'member_since': '2026-01-15T08:00:00Z',
    'farm_ids': farmIds,
    'duties': duties,
  };
}

void main() {
  _devise();

  group('Lecture de la réponse serveur', () {
    test('un membre actif est lu au complet', () {
      final context = UserContext.fromJson(
        contextJson(
          organizationId: 'org-a',
          role: 'farm_manager',
          status: 'active',
          farmIds: <String>['farm-1', 'farm-2'],
        ),
      );

      expect(context.organizationId, 'org-a');
      expect(context.role, OrgRole.farmManager);
      expect(context.status, MemberStatus.active);
      expect(context.farmIds, <String>{'farm-1', 'farm-2'});
      expect(context.isOrganizationMember, isTrue);
      expect(context.hasNoOrganization, isFalse);
    });

    test('une session absente donne l’état déconnecté', () {
      final context = UserContext.fromJson(<String, Object?>{
        'authenticated': false,
      });

      expect(context.isSignedOut, isTrue);
      expect(context.isOrganizationMember, isFalse);
    });

    test('un rôle inconnu du client ne devient jamais un accès', () {
      final context = UserContext.fromJson(
        contextJson(
          organizationId: 'org-a',
          role: 'super_admin',
          status: 'active',
        ),
      );

      expect(context.role, isNull);
      expect(
        context.isOrganizationMember,
        isFalse,
        reason: 'un rôle qu’on ne sait pas lire se refusé, il ne se devine pas',
      );
    });

    test('un statut non actif ne vaut pas appartenance', () {
      for (final status in <String>['invited', 'suspended', 'disabled']) {
        final context = UserContext.fromJson(
          contextJson(
            organizationId: 'org-a',
            role: 'farm_manager',
            status: status,
          ),
        );
        expect(
          context.isOrganizationMember,
          isFalse,
          reason: 'le statut $status ne doit rien ouvrir',
        );
      }
    });
  });

  group('Les trois états sont distincts', () {
    test('deconnecte', () {
      const context = UserContext.signedOut();
      expect(context.isSignedOut, isTrue);
      expect(context.hasNoOrganization, isFalse);
      expect(context.isOrganizationMember, isFalse);
    });

    test('connecte sans organisation', () {
      final context = UserContext.fromJson(contextJson());
      expect(context.isSignedOut, isFalse);
      expect(context.hasNoOrganization, isTrue);
      expect(context.isOrganizationMember, isFalse);
    });

    test('membre d’une organisation', () {
      final context = UserContext.fromJson(
        contextJson(
          organizationId: 'org-a',
          role: 'farm_operator',
          status: 'active',
        ),
      );
      expect(context.isSignedOut, isFalse);
      expect(context.hasNoOrganization, isFalse);
      expect(context.isOrganizationMember, isTrue);
    });

    // LE ROLE RETIRE PAR L'ADR-020. La valeur survit dans le type
    // PostgreSQL pour le journal d'audit, et un garde-fou refuse de
    // l'attribuer, mais si elle revenait par l'API, elle ne doit ouvrir
    // aucun droit plutot que de tomber sur un repli permissif.
    test('un rôle retire ne fait pas un membre', () {
      final context = UserContext.fromJson(
        contextJson(
          organizationId: 'org-a',
          role: 'field_agent',
          status: 'active',
        ),
      );
      expect(context.role, isNull);
      expect(context.isOrganizationMember, isFalse);
      expect(
        AccessControl(AccessScope.fromContext(context)).grantedPermissions,
        isEmpty,
      );
    });

    test('l’administrateur plateforme est connecte sans organisation', () {
      final context = UserContext.fromJson(contextJson(isPlatformAdmin: true));
      expect(context.hasNoOrganization, isTrue);
      expect(context.isPlatformAdmin, isTrue);
    });
  });

  group('Du contexte aux permissions', () {
    test('un administrateur plateforme obtient ses droits plateforme', () {
      final scope = AccessScope.fromContext(
        UserContext.fromJson(contextJson(isPlatformAdmin: true)),
      );
      final access = AccessControl(scope);

      expect(access.can(Permissions.usersManage), isTrue);
      expect(access.can(Permissions.organizationsManage), isTrue);
      expect(
        access.can(Permissions.productionRead),
        isFalse,
        reason: 'ADR-004 : aucune donnée operationnelle',
      );
    });

    test('un gestionnaire saisit la collecte et tient les comptes', () {
      final scope = AccessScope.fromContext(
        UserContext.fromJson(
          contextJson(
            organizationId: 'org-a',
            role: 'farm_operator',
            status: 'active',
            farmIds: <String>['farm-1'],
            duties: <String>['collection', 'inventory', 'sales', 'expenses'],
          ),
        ),
      );
      final access = AccessControl(scope);

      expect(access.can(Permissions.productionCreate), isTrue);
      expect(access.can(Permissions.financeRead), isTrue);
      expect(access.can(Permissions.reportsRead), isFalse);
      expect(access.canInFarm(Permissions.productionCreate, 'farm-1'), isTrue);
      expect(
        access.canInFarm(Permissions.productionCreate, 'farm-2'),
        isFalse,
        reason: 'le périmètre vient du serveur, pas du client',
      );
    });

    test('un membre suspendu perd tout, malgré son rôle', () {
      final scope = AccessScope.fromContext(
        UserContext.fromJson(
          contextJson(
            organizationId: 'org-a',
            role: 'farm_manager',
            status: 'suspended',
            farmIds: <String>['farm-1'],
          ),
        ),
      );

      expect(AccessControl(scope).grantedPermissions, isEmpty);
    });

    test('une session absente ne donne aucune permission', () {
      final scope = AccessScope.fromContext(const UserContext.signedOut());
      expect(AccessControl(scope).grantedPermissions, isEmpty);
    });
  });
}

/// La devise de travail suit l'organisation.
///
/// ELLE ETAIT ECRITE EN DUR : `workingCurrencyProvider` renvoyait 'GNF'
/// quelle que soit l'organisation. Une organisation ivoirienne aurait
/// enregistre des ventes en XOF affichees en GNF, et un total mixte est
/// faux sans que rien ne le signale.
void _devise() {
  group('La devise vient du serveur', () {
    test('elle est lue dans le contexte', () {
      final container = ProviderContainer(
        overrides: [
          userContextProvider.overrideWith(
            (ref) async => UserContext.fromJson(<String, Object?>{
              'authenticated': true,
              'user_id': 'u1',
              'organization_id': 'org-ci',
              'organization_currency': 'XOF',
              'role': 'farm_manager',
              'status': 'active',
              'farm_ids': <String>[],
            }),
          ),
        ],
      );
      addTearDown(container.dispose);

      return container.read(userContextProvider.future).then((_) {
        expect(container.read(workingCurrencyProvider), 'XOF');
      });
    });

    test('un contexte pas encore charge retombe sur GNF', () {
      // PAS SUR UNE CHAINE VIDE : la contrainte `currency_code` de
      // PostgreSQL refuserait l'ecriture apres que tout a ete saisi.
      final container = ProviderContainer(
        overrides: [
          userContextProvider.overrideWith(
            (ref) => Completer<UserContext>().future,
          ),
        ],
      );
      addTearDown(container.dispose);

      expect(container.read(workingCurrencyProvider), 'GNF');
    });

    test('une organisation sans devise déclarée retombe sur GNF', () {
      final container = ProviderContainer(
        overrides: [
          userContextProvider.overrideWith(
            (ref) async => const UserContext.signedOut(),
          ),
        ],
      );
      addTearDown(container.dispose);

      return container.read(userContextProvider.future).then((_) {
        expect(container.read(workingCurrencyProvider), 'GNF');
      });
    });
  });
}
