import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show AuthClientOptions, SupabaseClient;
import 'package:wousson/app/providers.dart';
import 'package:wousson/app/theme/wousson_theme.dart';
import 'package:wousson/core/permissions/access_scope.dart';
import 'package:wousson/core/permissions/roles.dart';
import 'package:wousson/features/profile/domain/settings_tab.dart';
import 'package:wousson/features/profile/presentation/settings_screen.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';

/// Sortir d'une rubrique de Parametres, sur telephone.
///
/// LE RETOUR EST CELUI DU SYSTEME, pas un bouton dans la page. Ce fichier
/// existe parce que la propriete ne tient PAS toute seule : toute la
/// navigation passe par `context.go`, qui REMPLACE l'ecran au lieu de
/// l'empiler. Sans interception, le bouton retour d'Android quitterait
/// l'application au lieu de revenir a la liste, et quelqu'un qui perd sa
/// session en voulant fermer un reglage ne recommence pas.
void main() {
  const phone = Size(390, 844);

  /// L'ecran seul, dans un routeur minimal.
  ///
  /// Pas la coquille complete : l'ecran d'accueil du role interrogerait
  /// Supabase, et ce fichier teste la navigation, pas le contenu.
  Future<GoRouter> pumpSettings(
    WidgetTester tester, {
    required String location,
    Size size = phone,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final router = GoRouter(
      initialLocation: location,
      routes: <RouteBase>[
        GoRoute(
          path: '/parametres',
          builder: (_, _) =>
              const Scaffold(body: SafeArea(child: SettingsScreen())),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          // Un client jamais appele : les panneaux le prennent a la
          // construction, mais n'interrogent le serveur qu'a la validation.
          // Sans lui, `Supabase.instance` casse le premier build.
          //
          // `autoRefreshToken: false` parce que GoTrue lance sinon un
          // minuteur periodique que `pumpAndSettle` attendrait indefiniment.
          supabaseClientProvider.overrideWithValue(
            SupabaseClient(
              'https://test.invalid',
              'cle-de-test',
              authOptions: const AuthClientOptions(autoRefreshToken: false),
            ),
          ),
          accessScopeProvider.overrideWith(
            (ref) async => const AccessScope(
              userId: 'u1',
              organizationId: 'org-a',
              role: OrgRole.farmOperator,
              status: MemberStatus.active,
              farmIds: <String>{'farm-a'},
            ),
          ),
        ],
        child: MaterialApp.router(
          locale: const Locale('fr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: WoussonTheme.light,
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
    return router;
  }

  /// Le geste de retour du telephone, tel que le systeme l'envoie.
  Future<void> pressSystemBack(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  testWidgets('aucun bouton de retour dans la page', (tester) async {
    await pumpSettings(
      tester,
      location: '/parametres?tab=${SettingsTab.security.slug}',
    );

    expect(find.text('Mot de passe actuel'), findsOneWidget);
    expect(find.text('Toutes les rubriques'), findsNothing);
  });

  testWidgets('le retour du téléphone ramène à la liste', (tester) async {
    final router = await pumpSettings(
      tester,
      location: '/parametres?tab=${SettingsTab.security.slug}',
    );

    await pressSystemBack(tester);

    // L'adresse perd sa rubrique, et l'ecran montre de nouveau la liste.
    expect(router.state.uri.queryParameters['tab'], isNull);
    expect(find.text('Mot de passe actuel'), findsNothing);
    expect(find.text('Notifications'), findsOneWidget);
  });

  testWidgets('depuis la liste, le retour n’est plus intercepte', (
    tester,
  ) async {
    // L'INTERCEPTION NE DOIT PAS ETRE PERMANENTE. Une fois sur la liste, le
    // retour reprend son comportement normal : sans cela l'utilisateur
    // resterait enferme dans Parametres.
    await pumpSettings(tester, location: '/parametres');

    expect(find.byType(PopScope<Object?>), findsNothing);
  });

  testWidgets('avec la colonne des rubriques, rien n’est intercepte', (
    tester,
  ) async {
    // Sur grand ecran la liste ne quitte jamais l'ecran : il n'y a nulle
    // part ou revenir, et intercepter le retour du navigateur empecherait
    // seulement de sortir des Parametres.
    await pumpSettings(
      tester,
      location: '/parametres?tab=${SettingsTab.security.slug}',
      size: const Size(1400, 900),
    );

    expect(find.byType(PopScope<Object?>), findsNothing);
  });
}
