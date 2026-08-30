@Tags(<String>['e2e'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wousson/core/config/app_config.dart';
import 'package:wousson/core/identity/user_context_repository.dart';
import 'package:wousson/core/permissions/access_control.dart';
import 'package:wousson/core/permissions/access_scope.dart';
import 'package:wousson/core/permissions/permissions.dart';
import 'package:wousson/core/permissions/roles.dart';

/// Test de bout en bout du code Dart reel, contre le vrai serveur.
///
/// Il ne simule rien : connexion par l'API Auth, appel de
/// `SupabaseUserContextRepository`, construction du perimetre, evaluation
/// des permissions. C'est la chaine que l'application parcourt.
///
/// Les tests unitaires injectent le perimetre. Ils ne pouvaient donc pas
/// voir qu'`isPlatformAdmin` n'etait jamais renseigne : celui-ci l'aurait
/// vu au premier passage.
///
/// Depend du jeu de demonstration : `node supabase/tools/seed-demo.mjs`.
const _password = 'Wousson2026!';
const _demoOrgName = 'Ferme avicole de Coyah';

// Ces adresses sont en `@gmail.com` et peuvent appartenir a de vraies
// personnes. Ce test se contente de S'Y CONNECTER : aucune reinitialisation,
// aucune invitation, donc aucun courriel ne part.
const _manager = 'mariama.diallo@gmail.com';
const _operator = 'ibrahima.bah@gmail.com';
const _agent = 'fatoumata.camara@gmail.com';

void main() {
  // Sans configuration, le test se saute proprement : `flutter test` doit
  // rester utilisable hors ligne et sans identifiants.
  if (!AppConfig.hasBackendConfig) {
    test('E2E ignore : configuration absente', () {
      markTestSkipped(
        'Lancer avec --dart-define-from-file=.env pour executer les tests E2E.',
      );
    }, skip: true);
    return;
  }

  late SupabaseClient client;
  late UserContextRepository repository;

  setUpAll(() async {
    client = SupabaseClient(
      AppConfig.supabaseUrl,
      AppConfig.supabaseAnonKey,
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );
    repository = SupabaseUserContextRepository(client);
  });

  tearDown(() async {
    await client.auth.signOut();
  });

  tearDownAll(() async {
    await client.dispose();
  });

  Future<AccessControl> signInAndResolve(String email) async {
    await client.auth.signInWithPassword(email: email, password: _password);
    final context = await repository.resolve();
    return AccessControl(AccessScope.fromContext(context));
  }

  group('Chaine reelle : login vers permissions', () {
    test('un responsable resout son organisation et ses droits', () async {
      await client.auth.signInWithPassword(
        email: _manager,
        password: _password,
      );
      final context = await repository.resolve();

      expect(context.isOrganizationMember, isTrue);
      expect(context.role, OrgRole.farmManager);
      expect(context.status, MemberStatus.active);
      expect(context.organizationName, _demoOrgName);
      expect(context.isPlatformAdmin, isFalse);
      expect(
        context.farmIds,
        hasLength(2),
        reason: 'un responsable couvre toutes les fermes de son organisation',
      );

      final access = AccessControl(AccessScope.fromContext(context));
      expect(access.can(Permissions.usersManage), isTrue);
      expect(access.can(Permissions.financeRead), isTrue);
      expect(access.can(Permissions.auditRead), isTrue);
    });

    test('un gestionnaire est limite a sa ferme', () async {
      await client.auth.signInWithPassword(
        email: _operator,
        password: _password,
      );
      final context = await repository.resolve();

      expect(context.role, OrgRole.farmOperator);
      expect(context.farmIds, hasLength(1));

      final access = AccessControl(AccessScope.fromContext(context));
      expect(access.can(Permissions.financeRead), isTrue);
      expect(access.can(Permissions.usersManage), isFalse);
      expect(access.can(Permissions.invitationsRead), isFalse);
    });

    test('un agent terrain saisit sans acceder aux finances', () async {
      final access = await signInAndResolve(_agent);

      expect(access.can(Permissions.productionCreate), isTrue);
      expect(access.can(Permissions.livestockMortalityCreate), isTrue);
      expect(access.can(Permissions.financeRead), isFalse);
      expect(access.can(Permissions.dashboardRead), isFalse);
    });
  });

  group('Le perimetre vient du serveur', () {
    test('les fermes resolues sont exactement celles que RLS montre', () async {
      await client.auth.signInWithPassword(
        email: _operator,
        password: _password,
      );
      final context = await repository.resolve();

      final visible = await client.from('farms').select('id');
      final fromRls = <String>{for (final row in visible) row['id'] as String};

      expect(
        context.farmIds,
        fromRls,
        reason:
            'une divergence signifierait que l interface montre autre chose '
            'que ce que le serveur autorise',
      );
    });

    test('les membres lus appartiennent tous a la meme organisation', () async {
      await client.auth.signInWithPassword(
        email: _manager,
        password: _password,
      );
      final context = await repository.resolve();

      final rows = await client
          .from('organization_members')
          .select('organization_id');

      expect(rows, isNotEmpty);
      for (final row in rows) {
        expect(
          row['organization_id'],
          context.organizationId,
          reason: 'aucune ligne d une autre organisation ne doit remonter',
        );
      }
    });
  });

  group('Hors session', () {
    test('sans connexion, aucun contexte et aucune permission', () async {
      await client.auth.signOut();
      final context = await repository.resolve();

      expect(context.isSignedOut, isTrue);
      expect(
        AccessControl(AccessScope.fromContext(context)).grantedPermissions,
        isEmpty,
      );
    });
  });
}
