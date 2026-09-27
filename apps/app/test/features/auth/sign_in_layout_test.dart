import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/providers.dart';
import 'package:wousson/app/theme/wousson_theme.dart';
import 'package:wousson/features/auth/presentation/sign_in_screen.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';

import 'password_reset_test.dart';

/// La connexion : une colonne centree, rien autour.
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
          theme: WoussonTheme.light,
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const SignInScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Largeur des deux champs, du bouton et de l'encart d'essai.
  List<double> widths(WidgetTester tester) => <double>[
    for (final field in tester.widgetList(find.byType(TextFormField)))
      tester.getSize(find.byWidget(field)).width,
    tester.getSize(find.byType(FilledButton)).width,
    tester
        .getSize(
          find
              .ancestor(
                of: find.text('Essayez Wousson gratuitement'),
                matching: find.byType(InkWell),
              )
              .first,
        )
        .width,
  ];

  for (final locale in const <Locale>[Locale('fr'), Locale('en')]) {
    for (final size in const <Size>[
      Size(1920, 1080),
      Size(1440, 900),
      Size(960, 700),
      Size(390, 800),
    ]) {
      testWidgets('${size.width.toInt()} px ($locale) : rien ne déborde', (
        tester,
      ) async {
        await pump(tester, size, locale);
        expect(tester.takeException(), isNull);
        expect(find.byType(TextFormField), findsNWidgets(2));
      });
    }
  }

  for (final size in const <Size>[
    Size(1920, 1080),
    Size(1440, 900),
    Size(960, 700),
    Size(390, 800),
  ]) {
    testWidgets('${size.width.toInt()} px : champs, bouton et essai ont '
        'exactement la même largeur', (tester) async {
      await pump(tester, size, const Locale('fr'));
      expect(widths(tester).toSet(), hasLength(1), reason: '${widths(tester)}');
    });
  }

  testWidgets('grand écran : une colonne de 630 px, centrée', (tester) async {
    await pump(tester, const Size(1920, 1080), const Locale('fr'));
    final field = find.byType(TextFormField).first;
    expect(tester.getSize(field).width, 630);
    expect(tester.getCenter(field).dx, 1920 / 2);
  });

  testWidgets('champs d’environ 68 px, bouton de 58 px', (tester) async {
    await pump(tester, const Size(1440, 900), const Locale('fr'));
    for (final field in tester.widgetList(find.byType(TextFormField))) {
      expect(
        tester.getSize(find.byWidget(field)).height,
        inInclusiveRange(64, 72),
      );
    }
    expect(tester.getSize(find.byType(FilledButton)).height, 58);
  });

  testWidgets('téléphone : 20 px de marge de chaque côté', (tester) async {
    await pump(tester, const Size(390, 800), const Locale('fr'));
    expect(tester.getSize(find.byType(TextFormField).first).width, 390 - 40);
  });

  testWidgets('1440 × 900 : tout se voit sans défiler', (tester) async {
    await pump(tester, const Size(1440, 900), const Locale('fr'));
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable).first);
    expect(scroll.position.maxScrollExtent, 0);
  });

  testWidgets('les textes de la page', (tester) async {
    await pump(tester, const Size(1440, 900), const Locale('fr'));
    for (final text in <String>[
      'Bienvenue sur Wousson',
      'Connectez-vous pour accéder à votre espace.',
      'Se connecter',
      'Mot de passe oublié ?',
      'ou',
      'Essayez Wousson gratuitement',
      'Profitez de 14 jours d’essai sans engagement.',
      'Nouveau sur Wousson ?',
      'Créer un compte',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
  });
}
