import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/providers.dart';
import 'package:wousson/app/theme/wousson_theme.dart';
import 'package:wousson/features/overview/data/home_layout_repository.dart';
import 'package:wousson/features/overview/domain/home_layout.dart';
import 'package:wousson/features/overview/presentation/home_layout_sheet.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';

/// La disposition de l'accueil (ADR-035).
void main() {
  group('Lire la ligne enregistree', () {
    test(
      'une carte inconnue s’ignore, une carte absente s’ajoute à la fin',
      () {
        final layout = HomeLayout.fromRow(<String, dynamic>{
          'card_order': <String>['margin', 'carte_retiree', 'eggs'],
          'hidden_cards': <String>['eggs', 'autre_carte'],
        });

        expect(layout.order.take(2), <HomeCard>[
          HomeCard.margin,
          HomeCard.eggs,
        ]);
        expect(layout.order, hasLength(HomeCard.values.length));
        expect(layout.order.last, HomeCard.activity);
        expect(layout.hidden, <HomeCard>{HomeCard.eggs});
        expect(layout.visible.first, HomeCard.margin);
        expect(layout.visible, isNot(contains(HomeCard.eggs)));
      },
    );
  });

  group('Ranger les cartes en lignes', () {
    int wide(HomeCard card) => card.wideSpan;

    test('l’ordre par défaut redonne l’accueil d’avant', () {
      final rows = packHomeRows(
        HomeLayout.standard.visible,
        columns: 4,
        spanOf: wide,
      );

      expect(
        <List<HomeCard>>[
          for (final row in rows) <HomeCard>[for (final c in row) c.card],
        ],
        <List<HomeCard>>[
          <HomeCard>[
            HomeCard.eggs,
            HomeCard.laying,
            HomeCard.headcount,
            HomeCard.margin,
          ],
          <HomeCard>[HomeCard.production, HomeCard.finance, HomeCard.watch],
          <HomeCard>[HomeCard.trayCost, HomeCard.activity],
        ],
      );
    });

    test('une carte qui ne tient plus commence la ligne suivante', () {
      final rows = packHomeRows(
        <HomeCard>[HomeCard.eggs, HomeCard.laying, HomeCard.activity],
        columns: 4,
        spanOf: wide,
      );
      expect(rows, hasLength(2));
      expect(rows.last.single.card, HomeCard.activity);
    });

    test('sur une colonne, une carte par ligne', () {
      final rows = packHomeRows(
        HomeLayout.standard.visible,
        columns: 1,
        spanOf: (_) => 1,
      );
      expect(rows, hasLength(HomeCard.values.length));
    });
  });

  group('La feuille', () {
    Future<_RecordingRepository> pump(WidgetTester tester) async {
      tester.view
        ..physicalSize = const Size(800, 1400)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final repository = _RecordingRepository();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            homeLayoutRepositoryProvider.overrideWithValue(repository),
          ],
          child: MaterialApp(
            locale: const Locale('fr'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: WoussonTheme.light,
            home: const Scaffold(
              body: HomeLayoutSheet(initial: HomeLayout.standard),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return repository;
    }

    testWidgets('masquer une carte et enregistrer', (tester) async {
      final repository = await pump(tester);

      await tester.tap(find.text('Marge'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Enregistrer'));
      await tester.pumpAndSettle();

      expect(repository.saved?.hidden, <HomeCard>{HomeCard.margin});
      expect(repository.saved?.order, HomeCard.values);
    });

    testWidgets('sans carte visible, l’enregistrement est refusé', (
      tester,
    ) async {
      final repository = await pump(tester);
      final l = lookupAppLocalizations(const Locale('fr'));

      for (final card in HomeCard.values) {
        await tester.tap(find.text(card.labelIn(l)));
        await tester.pump();
      }

      expect(find.text('Gardez au moins une carte visible.'), findsOneWidget);
      final save = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Enregistrer'),
      );
      expect(save.onPressed, isNull);
      expect(repository.saved, isNull);
    });

    testWidgets('un échec d’enregistrement le dit', (tester) async {
      final repository = await pump(tester);
      repository.fails = true;

      await tester.tap(find.text('Enregistrer'));
      await tester.pumpAndSettle();

      expect(find.byType(HomeLayoutSheet), findsOneWidget);
      expect(
        find.textContaining('n’a pas pu être enregistrée'),
        findsOneWidget,
      );
      expect(repository.saved, isNull);
    });
  });
}

class _RecordingRepository implements HomeLayoutRepository {
  HomeLayout? saved;
  bool fails = false;

  @override
  Future<HomeLayout> load(String organizationId) async => HomeLayout.standard;

  @override
  Future<void> save(HomeLayout layout) async {
    if (fails) throw Exception('SocketException: Failed host lookup');
    saved = layout;
  }
}
