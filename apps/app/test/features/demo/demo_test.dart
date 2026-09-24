import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/providers.dart';
import 'package:wousson/core/identity/demo_organization.dart';
import 'package:wousson/core/identity/user_context.dart';
import 'package:wousson/core/permissions/access_control.dart';
import 'package:wousson/core/permissions/access_scope.dart';
import 'package:wousson/core/permissions/permissions.dart';
import 'package:wousson/core/permissions/roles.dart';
import 'package:wousson/features/demo/presentation/demo_banner.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';

/// La visite de la demonstration (ADR-025).
void main() {
  const demo = DemoOrganization(
    id: 'demo',
    name: 'Ferme de démonstration',
    currency: 'GNF',
    farmIds: <String>{'demo-farm'},
  );

  const visitor = UserContext(
    userId: 'u',
    isPlatformAdmin: false,
    organizationId: 'mine',
    role: OrgRole.farmManager,
    status: MemberStatus.active,
    farmIds: <String>{'my-farm'},
    duties: <MemberDuty>{MemberDuty.collection, MemberDuty.sales},
  );

  group('Contexte et droits', () {
    final context = UserContext.demo(visitor, demo);
    final access = AccessControl(AccessScope.fromContext(context));

    test('la visite ouvre l’organisation et les fermes de la démo', () {
      expect(context.isDemo, isTrue);
      expect(context.organizationId, 'demo');
      expect(context.farmIds, <String>{'demo-farm'});
      expect(context.duties, isEmpty);
    });

    test('elle lit ce que lit un responsable', () {
      for (final permission in <String>[
        Permissions.productionRead,
        Permissions.financeRead,
        Permissions.reportsRead,
        Permissions.livestockRead,
        Permissions.inventoryRead,
      ]) {
        expect(access.can(permission), isTrue, reason: permission);
      }
    });

    test('elle n’écrit rien, même avec les blocs du visiteur', () {
      final granted = access.grantedPermissions;
      expect(
        granted.where((p) => !p.endsWith('.read')),
        isEmpty,
        reason: 'aucune permission d’écriture en démonstration',
      );
    });

    test('ni l’équipe, ni l’abonnement, ni le journal', () {
      expect(access.can(Permissions.usersRead), isFalse);
      expect(access.can(Permissions.billingRead), isFalse);
      expect(access.can(Permissions.auditRead), isFalse);
    });
  });

  group('Bandeau', () {
    Future<void> pump(
      WidgetTester tester, {
      required UserContext context,
      UserContext server = visitor,
    }) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            serverUserContextProvider.overrideWith((ref) async => server),
            accessProvider.overrideWithValue(
              AccessControl(AccessScope.fromContext(context)),
            ),
          ],
          child: MaterialApp(
            locale: const Locale('fr'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const Scaffold(body: DemoBanner()),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('pendant la visite, il dit que ce ne sont pas ses chiffres', (
      tester,
    ) async {
      await pump(tester, context: UserContext.demo(visitor, demo));
      expect(find.text('Ferme de démonstration'), findsOneWidget);
      expect(find.text('Revenir à ma ferme'), findsOneWidget);
    });

    testWidgets('sans organisation, on quitte la démonstration', (
      tester,
    ) async {
      const newcomer = UserContext(userId: 'u', isPlatformAdmin: false);
      await pump(
        tester,
        context: UserContext.demo(newcomer, demo),
        server: newcomer,
      );
      expect(find.text('Quitter la démonstration'), findsOneWidget);
    });

    testWidgets('hors visite, rien ne s’affiche', (tester) async {
      await pump(tester, context: visitor);
      expect(find.text('Ferme de démonstration'), findsNothing);
    });
  });
}
