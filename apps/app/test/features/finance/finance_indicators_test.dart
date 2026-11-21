import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/providers.dart';
import 'package:wousson/app/theme/wousson_theme.dart';
import 'package:wousson/core/identity/user_context.dart';
import 'package:wousson/core/permissions/roles.dart';
import 'package:wousson/features/finance/data/finance_repository.dart';
import 'package:wousson/features/finance/domain/finance.dart';
import 'package:wousson/features/finance/presentation/finance_indicators.dart';
import 'package:wousson/features/insights/data/insights_repository.dart';
import 'package:wousson/features/insights/domain/period.dart';
import 'package:wousson/features/insights/domain/period_metrics.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';

/// Les montants de l'argent du mois tiennent sur une ligne.
///
/// ENTRE L'ICONE ET LE CHEVRON, il reste environ 250 px sur un telephone.
/// « 4 200 000 GNF » y passait a la ligne, et la carte affichait un nombre
/// coupe en deux, « 4 200 » puis « 000 GNF ». Un montant lu sur deux
/// lignes se lit mal, et se retient faux.
void main() {
  FinanceMetrics metric(double sales, double expenses) => FinanceMetrics(
    period: PeriodBounds(start: DateTime(2026, 8), end: DateTime(2026, 8, 31)),
    currency: 'GNF',
    expenses: expenses,
    sales: sales,
    collected: 0,
    margin: sales - expenses,
  );

  Future<void> pumpAt(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          insightsRepositoryProvider.overrideWithValue(
            FakeInsightsRepository(
              // Des montants guineens realistes : neuf chiffres.
              rows: <FinanceMetrics>[metric(428000000, 191500000)],
            ),
          ),
          financeRepositoryProvider.overrideWithValue(FakeFinanceRepository()),
          currentFarmIdProvider.overrideWith(StubCurrentFarm.new),
          userContextProvider.overrideWith(
            (ref) async => const UserContext(
              userId: 'u',
              isPlatformAdmin: false,
              organizationId: 'org',
              role: OrgRole.farmManager,
              status: MemberStatus.active,
              farmIds: <String>{'farm-1'},
            ),
          ),
        ],
        child: MaterialApp(
          locale: const Locale('fr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: WoussonTheme.light,
          home: const Scaffold(
            body: SingleChildScrollView(
              child: FinanceIndicators(farmId: 'farm-1'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('aucun montant ne passe à la ligne', (tester) async {
    await pumpAt(tester, const Size(360, 900));

    expect(tester.takeException(), isNull);

    // Les quatre cartes portent un montant. Aucun ne doit se replier.
    final montants = find.byWidgetPredicate(
      (w) => w is Text && (w.data ?? '').contains('GNF'),
    );
    expect(montants, findsWidgets);

    for (final element in montants.evaluate()) {
      final rendered = element.widget as Text;
      expect(
        rendered.maxLines,
        1,
        reason: '« ${rendered.data} » doit tenir sur une ligne',
      );
      expect(rendered.softWrap, isFalse);
    }
  });

  testWidgets('les quatre indicateurs sont la', (tester) async {
    await pumpAt(tester, const Size(360, 900));

    expect(find.text('Ventes'), findsOneWidget);
    // Charges et non Dépenses : Ventes - Charges = Marge (ADR-045).
    expect(find.text('Charges'), findsOneWidget);
    expect(find.text('Marge'), findsOneWidget);
    expect(find.text('Total des créances'), findsOneWidget);
  });
}

class StubCurrentFarm extends CurrentFarm {
  @override
  String? build() => 'farm-1';
}

class FakeInsightsRepository implements InsightsRepository {
  FakeInsightsRepository({required this.rows});

  final List<FinanceMetrics> rows;

  @override
  Future<List<FinanceMetrics>> finance(
    String farmId,
    PeriodWindow window,
  ) async => rows;

  /// Les quatre autres fonctions d'agregat ne sont pas appelees par cet
  /// ecran : les ecrire toutes ferait passer le decor avant le sujet.
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      Future<List<dynamic>>.value(const <dynamic>[]);
}

class FakeFinanceRepository implements FinanceRepository {
  @override
  Future<List<SaleBalance>> balances(
    String farmId, {
    bool onlyOutstanding = false,
  }) async => const <SaleBalance>[];

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      Future<dynamic>.value(const <dynamic>[]);
}
