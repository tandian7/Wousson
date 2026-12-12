import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/theme/wousson_theme.dart';
import 'package:wousson/features/finance/domain/period_closure.dart';
import 'package:wousson/features/insights/domain/period.dart';
import 'package:wousson/features/insights/presentation/insights_providers.dart';
import 'package:wousson/features/insights/presentation/period_controls.dart';
import 'package:wousson/features/insights/presentation/period_selector.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';

/// Le filtre de periode : raccourcis, maille, navigation.
void main() {
  late ProviderContainer container;

  // Grand ecran par defaut : les trois controles y sont a l'ecran. Le
  // telephone a ses propres tests, en fin de fichier.
  Future<void> pump(WidgetTester tester, {double width = 1300}) async {
    tester.view.physicalSize = Size(width, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    container = ProviderContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          locale: const Locale('fr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: WoussonTheme.light,
          home: const Scaffold(
            body: Column(children: <Widget>[PeriodFilterBar()]),
          ),
        ),
      ),
    );
  }

  String capitalized(String s) => s[0].toUpperCase() + s.substring(1);

  Future<void> openShortcuts(WidgetTester tester) async {
    await tester.tap(find.byType(PeriodDropdown));
    await tester.pumpAndSettle();
  }

  testWidgets('s ouvre sur le mois en cours, sans croix', (tester) async {
    await pump(tester);
    final now = DateTime.now();
    expect(find.text(capitalized(formatMonth(now))), findsOneWidget);
    expect(find.text('Ce mois-ci'), findsOneWidget);
    expect(find.byIcon(Icons.close), findsNothing);
  });

  testWidgets('« Mois dernier » s applique depuis la liste, et la croix '
      'revient au mois en cours', (tester) async {
    await pump(tester);
    final now = DateTime.now();
    final last = DateTime(now.year, now.month - 1);

    await openShortcuts(tester);
    await tester.tap(find.text('Mois dernier'));
    await tester.pumpAndSettle();

    expect(container.read(selectedPeriodProvider).start, last);
    expect(find.text(capitalized(formatMonth(last))), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    expect(container.read(selectedPeriodProvider).isDefault(), isTrue);
  });

  testWidgets('la liste coche le raccourci actif', (tester) async {
    await pump(tester);
    await openShortcuts(tester);

    // Le bouton et l option active portent le meme libelle ; seule
    // l option porte la coche.
    expect(find.byIcon(Icons.check), findsOneWidget);
    for (final label in <String>[
      'Aujourd’hui',
      'Mois dernier',
      'Cette année',
      'Année dernière',
    ]) {
      expect(find.text(label), findsOneWidget);
    }
  });

  testWidgets('« Cette année » passe en maille année', (tester) async {
    await pump(tester);
    await openShortcuts(tester);
    await tester.tap(find.text('Cette année'));
    await tester.pumpAndSettle();

    expect(container.read(selectedPeriodProvider).grain, PeriodGrain.year);
    expect(find.text('Année ${DateTime.now().year}'), findsOneWidget);
  });

  testWidgets('un mois se choisit dans la grille, sans débordement', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.text(capitalized(formatMonth(DateTime.now()))));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Janvier'));
    await tester.pumpAndSettle();

    final focus = container.read(selectedPeriodProvider);
    expect(focus.grain, PeriodGrain.month);
    expect(focus.start, DateTime(DateTime.now().year));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Jour, Mois et Année ont exactement la même largeur', (
    tester,
  ) async {
    for (final width in <double>[360, 1300]) {
      await pump(tester, width: width);
      if (width < WoussonLayout.tabletBreakpoint) {
        await tester.tap(find.byType(PeriodOptionsButton));
        await tester.pumpAndSettle();
      }
      final widths = <double>{
        for (final label in <String>['Jour', 'Mois', 'Année'])
          tester
              .getSize(
                // Le plus proche : la feuille du telephone en est un aussi.
                find
                    .ancestor(
                      of: find.text(label),
                      matching: find.byType(AnimatedContainer),
                    )
                    .first,
              )
              .width,
      };
      expect(widths, hasLength(1), reason: 'à $width px : $widths');
    }
  });

  testWidgets('passer en Jour lit aujourd’hui, pas le premier du mois', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.text('Jour'));
    await tester.pumpAndSettle();

    final now = DateTime.now();
    expect(
      container.read(selectedPeriodProvider),
      PeriodFocus(PeriodGrain.day, now),
    );
  });

  testWidgets('la flèche suivante s’éteint sur la période en cours', (
    tester,
  ) async {
    await pump(tester);
    final next = find.widgetWithIcon(IconButton, Icons.chevron_right);
    expect(tester.widget<IconButton>(next).onPressed, isNull);

    await tester.tap(find.widgetWithIcon(IconButton, Icons.chevron_left));
    await tester.pumpAndSettle();

    final now = DateTime.now();
    expect(
      container.read(selectedPeriodProvider).start,
      DateTime(now.year, now.month - 1),
    );
    expect(tester.widget<IconButton>(next).onPressed, isNotNull);
  });

  testWidgets('sur grand écran, tout tient sur une ligne de 48 px', (
    tester,
  ) async {
    await pump(tester, width: 1300);

    final controls = <Finder>[
      find.byType(PeriodDropdown),
      find.byType(ViewModeToggle),
      find.byType(PeriodNavigator),
    ];
    final centers = <double>{
      for (final control in controls) tester.getCenter(control).dy,
    };
    expect(centers, hasLength(1));
    for (final control in controls) {
      expect(tester.getSize(control).height, WoussonTheme.controlHeight);
    }
  });

  // Recette du 12 décembre : à 419 px, les trois contrôles empilés ne
  // laissaient qu'environ 80 px à la liste.
  testWidgets('sur téléphone, le filtre tient sur une ligne', (tester) async {
    for (final width in <double>[360, 419, 620]) {
      await pump(tester, width: width);

      expect(
        tester.getSize(find.byType(PeriodFilterBar)).height,
        lessThanOrEqualTo(
          WoussonTheme.controlHeight + WoussonSpacing.md * 2 + 1,
        ),
        reason: 'à $width px',
      );
      expect(find.byType(PeriodNavigator), findsOneWidget);
      expect(find.byType(PeriodOptionsButton), findsOneWidget);
      expect(find.byType(PeriodDropdown), findsNothing);
      expect(find.byType(ViewModeToggle), findsNothing);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('sur téléphone, la maille se choisit dans une feuille, que le '
      'choix referme', (tester) async {
    await pump(tester, width: 360);

    await tester.tap(find.byType(PeriodOptionsButton));
    await tester.pumpAndSettle();
    expect(find.byType(PeriodDropdown), findsOneWidget);

    await tester.tap(find.text('Année'));
    await tester.pumpAndSettle();

    expect(container.read(selectedPeriodProvider).grain, PeriodGrain.year);
    expect(find.byType(ViewModeToggle), findsNothing);
    expect(find.text('Année ${DateTime.now().year}'), findsOneWidget);
  });

  testWidgets('sur téléphone, un raccourci se choisit dans la feuille', (
    tester,
  ) async {
    await pump(tester, width: 360);

    await tester.tap(find.byType(PeriodOptionsButton));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(PeriodDropdown));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mois dernier'));
    await tester.pumpAndSettle();

    final now = DateTime.now();
    expect(
      container.read(selectedPeriodProvider).start,
      DateTime(now.year, now.month - 1),
    );
    expect(find.byType(PeriodDropdown), findsNothing);
    expect(find.byIcon(Icons.close), findsOneWidget);
  });
}
