import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:wousson/app/shell/browser_back.dart';

/// Le retour du navigateur ferme la feuille ou la fenetre, pas l'ecran.
///
/// Recette du 12 decembre : sur le Web, une feuille ouverte sur un ecran
/// partait avec lui au retour arriere. Le Web envoie une adresse ;
/// Android envoie un retour. Les deux doivent fermer la feuille seule.
void main() {
  late GlobalKey<NavigatorState> root;
  late GlobalKey<NavigatorState> shell;
  late GoRouter router;
  late int kept;
  late OverlayBackGuard guard;

  Widget screen(String name) => Builder(
    builder: (context) => Scaffold(
      body: Column(
        children: <Widget>[
          Text('écran $name'),
          TextButton(
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              builder: (_) =>
                  const SizedBox(height: 200, child: Text('feuille')),
            ),
            child: const Text('ouvrir la feuille'),
          ),
          TextButton(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => const AlertDialog(content: Text('fenêtre')),
            ),
            child: const Text('ouvrir la fenêtre'),
          ),
        ],
      ),
    ),
  );

  Future<void> pump(WidgetTester tester) async {
    root = GlobalKey<NavigatorState>();
    shell = GlobalKey<NavigatorState>();
    kept = 0;
    router = GoRouter(
      navigatorKey: root,
      initialLocation: '/a',
      routes: <RouteBase>[
        ShellRoute(
          navigatorKey: shell,
          builder: (context, state, child) => child,
          routes: <RouteBase>[
            GoRoute(path: '/a', builder: (_, _) => screen('A')),
            GoRoute(path: '/b', builder: (_, _) => screen('B')),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);

    // Avant le routeur, comme dans l'application.
    guard = OverlayBackGuard(
      navigators: <GlobalKey<NavigatorState>>[root, shell],
      keepLocation: () => kept++,
    );
    tester.binding.addObserver(guard);
    addTearDown(() => tester.binding.removeObserver(guard));

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    router.go('/b');
    await tester.pumpAndSettle();
  }

  /// Ce que fait le navigateur quand on touche son bouton retour.
  Future<void> browserBack(WidgetTester tester, String location) async {
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      'flutter/navigation',
      const JSONMethodCodec().encodeMethodCall(
        MethodCall('pushRouteInformation', <String, Object?>{
          'location': location,
          'state': null,
        }),
      ),
      (_) {},
    );
    await tester.pumpAndSettle();
  }

  testWidgets('Web : le retour ferme la feuille et garde l’écran', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.text('ouvrir la feuille'));
    await tester.pumpAndSettle();
    expect(find.text('feuille'), findsOneWidget);

    await browserBack(tester, '/a');

    expect(find.text('feuille'), findsNothing);
    expect(find.text('écran B'), findsOneWidget);
    expect(kept, 1);
  });

  testWidgets('Web : le retour ferme la fenêtre et garde l’écran', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.text('ouvrir la fenêtre'));
    await tester.pumpAndSettle();
    expect(find.text('fenêtre'), findsOneWidget);

    await browserBack(tester, '/a');

    expect(find.text('fenêtre'), findsNothing);
    expect(find.text('écran B'), findsOneWidget);
    expect(kept, 1);
  });

  testWidgets('Web : sans feuille ouverte, le retour change d’écran', (
    tester,
  ) async {
    await pump(tester);

    await browserBack(tester, '/a');

    expect(find.text('écran A'), findsOneWidget);
    expect(kept, 0);
  });

  testWidgets('Android : le retour ferme la feuille et garde l’écran', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.text('ouvrir la feuille'));
    await tester.pumpAndSettle();

    final handled = await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(handled, isTrue);
    expect(find.text('feuille'), findsNothing);
    expect(find.text('écran B'), findsOneWidget);
  });
}
