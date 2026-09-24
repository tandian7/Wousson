import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/theme/wousson_theme.dart';
import 'package:wousson/features/finance/domain/period_closure.dart';
import 'package:wousson/features/insights/domain/period.dart';
import 'package:wousson/features/insights/presentation/insights_providers.dart';
import 'package:wousson/features/insights/presentation/period_selector.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';

/// Le filtre de periode, tel qu'on s'en sert sur un telephone de 360 px.
void main() {
  late ProviderContainer container;

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 780);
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

  testWidgets('s ouvre sur le mois en cours, sans croix', (tester) async {
    await pump(tester);
    final now = DateTime.now();
    expect(find.text(capitalized(formatMonth(now))), findsOneWidget);
    expect(find.byIcon(Icons.close), findsNothing);
  });

  testWidgets('« Mois dernier » s applique en un geste, et la croix revient '
      'au mois en cours', (tester) async {
    await pump(tester);
    final now = DateTime.now();
    final last = DateTime(now.year, now.month - 1);

    await tester.tap(find.byIcon(Icons.calendar_today_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mois dernier'));
    await tester.pumpAndSettle();

    expect(container.read(selectedPeriodProvider).start, last);
    expect(find.text(capitalized(formatMonth(last))), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    expect(container.read(selectedPeriodProvider).isDefault(), isTrue);
  });

  testWidgets('un mois se choisit dans la grille, sans débordement', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.byIcon(Icons.calendar_today_outlined));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Janvier'));
    await tester.pumpAndSettle();

    final focus = container.read(selectedPeriodProvider);
    expect(focus.grain, PeriodGrain.month);
    expect(focus.start, DateTime(DateTime.now().year));
    expect(tester.takeException(), isNull);
  });

  testWidgets('« Cette année » passe en maille année', (tester) async {
    await pump(tester);
    await tester.tap(find.byIcon(Icons.calendar_today_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cette année'));
    await tester.pumpAndSettle();

    expect(container.read(selectedPeriodProvider).grain, PeriodGrain.year);
    expect(find.text('Année ${DateTime.now().year}'), findsOneWidget);
  });
}
