import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/providers.dart';
import 'package:wousson/features/auth/presentation/sign_in_screen.dart';
import 'package:wousson/features/auth/presentation/sign_in_showcase.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';

import 'password_reset_test.dart';

/// La connexion en deux colonnes sur ecran large, une seule sur telephone.
void main() {
  Future<void> pump(WidgetTester tester, Size size, Locale locale) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(RecordingAuthRepository()),
        ],
        child: MaterialApp(
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const SignInScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final locale in const <Locale>[Locale('fr'), Locale('en')]) {
    for (final size in const <Size>[Size(1440, 900), Size(960, 700)]) {
      testWidgets('écran large ${size.width.toInt()} ($locale) : illustration '
          'à gauche, formulaire à droite', (tester) async {
        await pump(tester, size, locale);
        expect(tester.takeException(), isNull);
        expect(find.byType(SignInShowcase), findsOneWidget);
        expect(find.byType(TextFormField), findsNWidgets(2));
      });
    }

    testWidgets('téléphone ($locale) : pas d’illustration', (tester) async {
      await pump(tester, const Size(390, 800), locale);
      expect(tester.takeException(), isNull);
      expect(find.byType(SignInShowcase), findsNothing);
      expect(find.byType(TextFormField), findsNWidgets(2));
    });
  }

  testWidgets('écran large : l’inscription reste à portée', (tester) async {
    await pump(tester, const Size(1440, 900), const Locale('fr'));
    expect(find.text('Nouveau sur Wousson ?'), findsOneWidget);
    expect(find.text('Créer un compte'), findsOneWidget);
    expect(find.text('Connectez-vous pour gérer votre ferme'), findsOneWidget);
  });
}
