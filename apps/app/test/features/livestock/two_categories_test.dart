import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/theme/wousson_theme.dart';
import 'package:wousson/features/finance/domain/finance.dart';
import 'package:wousson/features/livestock/domain/farm_population.dart';
import 'package:wousson/features/livestock/domain/livestock_category.dart';
import 'package:wousson/features/livestock/presentation/livestock_providers.dart';
import 'package:wousson/features/livestock/presentation/mortality_sheet.dart';

/// Le cheptel se compte en deux categories (ADR-021).
///
/// Ce qui se prouve de ce cote-ci : qu'une ferme sans poussins ne voit
/// rien changer, qu'une ferme qui en eleve peut dire de qui elle parle, et
/// que le filtre des depenses range chaque ligne au bon endroit. Les
/// chiffres eux-memes sont verifies par `supabase/tests/categories.test.mjs`,
/// sur la vraie base.
void main() {
  group('Les categories a montrer', () {
    test('une ferme de pondeuses ne voit que ses pondeuses', () {
      const population = FarmPopulation(
        farmId: 'f',
        layers: 800,
        hasLayerHistory: true,
      );

      expect(population.shownCategories, <LivestockCategory>[
        LivestockCategory.layer,
      ]);
    });

    test('une poussinière ne voit que ses poussins', () {
      const population = FarmPopulation(
        farmId: 'f',
        chicks: 300,
        hasChickHistory: true,
      );

      expect(population.shownCategories, <LivestockCategory>[
        LivestockCategory.chick,
      ]);
    });

    test('une bande mise en ponte garde sa carte, à zéro', () {
      // Le mois de la bascule, la mortalite des poussins reste a lire.
      const population = FarmPopulation(
        farmId: 'f',
        layers: 1260,
        hasLayerHistory: true,
        hasChickHistory: true,
      );

      expect(population.shownCategories, <LivestockCategory>[
        LivestockCategory.layer,
        LivestockCategory.chick,
      ]);
      expect(population.hasChicks, isFalse);
    });

    test('une ferme vide montre la carte des pondeuses', () {
      expect(
        const FarmPopulation(farmId: 'f').shownCategories,
        <LivestockCategory>[LivestockCategory.layer],
      );
    });
  });

  group('Le vocabulaire', () {
    test('le singulier et le pluriel suivent le nombre', () {
      expect(LivestockCategory.chick.count(1), '1 poussin');
      expect(LivestockCategory.chick.count(450), '450 poussins');
      expect(LivestockCategory.layer.count(0), '0 pondeuse');
    });
  });

  group('Le filtre des dépenses', () {
    Expense expense(LivestockCategory? category) => Expense(
      id: 'e',
      organizationId: 'org',
      farmId: 'f',
      category: ExpenseCategory.health,
      amount: 1000,
      currency: 'GNF',
      incurredOn: DateTime(2026, 6, 12),
      operationId: 'op',
      livestockCategory: category,
    );

    test('« Toutes » garde tout', () {
      for (final category in <LivestockCategory?>[
        null,
        LivestockCategory.chick,
        LivestockCategory.layer,
      ]) {
        expect(ExpenseScope.all.admits(expense(category)), isTrue);
      }
    });

    test('une dépense sans catégorie est commune, et seulement commune', () {
      final shared = expense(null);

      expect(ExpenseScope.shared.admits(shared), isTrue);
      expect(ExpenseScope.chicks.admits(shared), isFalse);
      expect(ExpenseScope.layers.admits(shared), isFalse);
    });

    test('une dépense poussins ne passe que par son filtre', () {
      final vaccin = expense(LivestockCategory.chick);

      expect(ExpenseScope.chicks.admits(vaccin), isTrue);
      expect(ExpenseScope.layers.admits(vaccin), isFalse);
      expect(ExpenseScope.shared.admits(vaccin), isFalse);
    });

    test('la catégorie part avec la dépense, la commune n’envoie rien', () {
      expect(
        expense(LivestockCategory.chick).toPayload()['livestock_category'],
        'chick',
      );
      expect(
        expense(null).toPayload().containsKey('livestock_category'),
        isFalse,
      );
    });
  });

  group('La déclaration de mortalité', () {
    Future<void> pump(WidgetTester tester, FarmPopulation population) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            farmPopulationProvider.overrideWith((ref, _) async => population),
            mortalityCausesProvider.overrideWith(
              (ref) async => const <String>[],
            ),
          ],
          child: MaterialApp(
            theme: WoussonTheme.light,
            home: const Scaffold(body: MortalitySheet(farmId: 'f')),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('sans poussins, aucun choix de catégorie', (tester) async {
      // Une ferme qui n'eleve que des pondeuses ne paie pas un geste de
      // plus a chaque mortalite saisie dans un poulailler.
      await pump(
        tester,
        const FarmPopulation(farmId: 'f', layers: 800, hasLayerHistory: true),
      );

      expect(find.widgetWithText(ChoiceChip, 'Poussins'), findsNothing);
      expect(find.text('COMBIEN DE PONDEUSES MORTES'), findsOneWidget);
      expect(find.text('Effectif présent : 800 pondeuses.'), findsOneWidget);
    });

    testWidgets('avec des poussins, on dit de qui l’on parle', (tester) async {
      await pump(
        tester,
        const FarmPopulation(
          farmId: 'f',
          layers: 800,
          chicks: 450,
          hasLayerHistory: true,
          hasChickHistory: true,
        ),
      );

      expect(find.widgetWithText(ChoiceChip, 'Poussins'), findsOneWidget);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Poussins'));
      await tester.pumpAndSettle();

      // Le plafond et l'effectif annonce suivent la categorie : 450, pas
      // les 1 250 betes de la ferme.
      expect(find.text('COMBIEN DE POUSSINS MORTS'), findsOneWidget);
      expect(find.text('Effectif présent : 450 poussins.'), findsOneWidget);
    });
  });
}
