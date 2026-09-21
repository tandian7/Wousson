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
///
/// LE MOT DE PASSE N'EST PAS DANS CE FICHIER. Il y etait ecrit en clair,
/// avec les adresses correspondantes -- et ces comptes existaient en
/// production, dont celui de l'administrateur plateforme. Un audit l'a
/// releve (CRIT-1). Il se passe desormais au build :
///
///   flutter test test/e2e --tags e2e --dart-define-from-file=.env \
///     --dart-define=WOUSSON_DEMO_PASSWORD=...
///
/// Absent, le fichier se saute au lieu d'echouer : un depot qu'on vient de
/// cloner doit pouvoir lancer `flutter test` sans identifiants.
const _password = String.fromEnvironment('WOUSSON_DEMO_PASSWORD');

const _demoOrgName = 'Ferme avicole de Coyah';

// `.invalid` est reserve par la RFC 2606 : aucun courriel ne peut y
// arriver, meme declenche par erreur. Ces identites sont synthetiques.
const _manager = 'mariama.diallo@demo.invalid';
const _operator = 'ibrahima.bah@demo.invalid';
const _formerAgent = 'fatoumata.camara@demo.invalid';

void main() {
  // Sans configuration, le test se saute proprement : `flutter test` doit
  // rester utilisable hors ligne et sans identifiants.
  if (!AppConfig.hasBackendConfig || _password.isEmpty) {
    test('E2E ignore : configuration absente', () {
      markTestSkipped(
        'Lancer avec --dart-define-from-file=.env et '
        '--dart-define=WOUSSON_DEMO_PASSWORD=... pour executer les tests E2E.',
      );
    }, skip: true);
    return;
  }

  late SupabaseClient client;
  late UserContextRepository repository;

  setUpAll(() async {
    client = SupabaseClient(
      AppConfig.supabaseUrl,
      AppConfig.supabaseClientKey,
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

  group('Chaine réelle : login vers permissions', () {
    test('un responsable résout son organisation et ses droits', () async {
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

    test('un gestionnaire est limite à sa ferme', () async {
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

    // Ce compte etait l'agent terrain de la demonstration. La migration de
    // l'ADR-020 l'a fait gestionnaire : il garde ses gestes de terrain et
    // n'obtient rien de ce qui releve du responsable.
    test('l’ancien agent terrain résout en gestionnaire', () async {
      await client.auth.signInWithPassword(
        email: _formerAgent,
        password: _password,
      );
      final context = await repository.resolve();

      expect(context.role, OrgRole.farmOperator);

      final access = AccessControl(AccessScope.fromContext(context));
      expect(access.can(Permissions.productionCreate), isTrue);
      expect(access.can(Permissions.livestockMortalityCreate), isTrue);
      expect(access.can(Permissions.inventoryConsume), isTrue);
      expect(access.can(Permissions.financeRead), isTrue);
      expect(access.can(Permissions.usersManage), isFalse);
      expect(access.can(Permissions.financeClose), isFalse);
    });
  });

  group('Le périmètre vient du serveur', () {
    test('les fermes résolues sont exactement celles que RLS montre', () async {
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
            'une divergence signifierait que l’interface montre autre chose '
            'que ce que le serveur autorisé',
      );
    });

    test('les membres lus appartiennent tous à la même organisation', () async {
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
          reason: 'aucune ligne d’une autre organisation ne doit remonter',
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
