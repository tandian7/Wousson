import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/providers.dart';
import 'package:wousson/app/theme/wousson_theme.dart';
import 'package:wousson/features/insights/data/insights_repository.dart';
import 'package:wousson/features/insights/domain/period.dart';
import 'package:wousson/features/insights/domain/period_metrics.dart';
import 'package:wousson/features/livestock/domain/farm_population.dart';
import 'package:wousson/features/livestock/presentation/livestock_providers.dart';
import 'package:wousson/features/notifications/domain/app_notification.dart';
import 'package:wousson/features/notifications/presentation/notifications_providers.dart';
import 'package:wousson/features/overview/presentation/home_screen.dart';
import 'package:wousson/features/production/presentation/collection_providers.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';

/// L'accueil lit plusieurs sources (ADR-032). Celle qui echoue le dit sur
/// sa carte ; les autres restent lisibles, et aucune ne se replie sur zero.
void main() {
  Future<void> pumpHome(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          insightsRepositoryProvider.overrideWithValue(
            _BrokenProductionRepository(),
          ),
          currentFarmIdProvider.overrideWith(_StubCurrentFarm.new),
          farmPopulationProvider.overrideWith(
            (ref, farmId) async =>
                FarmPopulation(farmId: farmId, layers: 900, chicks: 120),
          ),
          todayCollectionProvider.overrideWith((ref, farmId) async => null),
          notificationsProvider.overrideWith(
            (ref) async => const <AppNotification>[],
          ),
        ],
        child: MaterialApp(
          locale: const Locale('fr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: WoussonTheme.light,
          home: const Scaffold(body: HomeScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('une production illisible le dit, sans cacher le reste', (
    tester,
  ) async {
    await pumpHome(tester);

    expect(tester.takeException(), isNull);
    expect(find.text('Lecture impossible'), findsOneWidget);
    expect(find.textContaining('0,0 %'), findsNothing);

    expect(find.text('1 020'), findsOneWidget);
    expect(find.text('900 pondeuses, 120 poussins'), findsOneWidget);
    expect(find.text('2 500 000 GNF'), findsOneWidget);
  });

  testWidgets('une journée non saisie est annoncée, pas comptée à zéro', (
    tester,
  ) async {
    await pumpHome(tester);

    expect(find.text('Pas encore de collecte aujourd’hui'), findsOneWidget);
    expect(find.text('Rien à signaler pour le moment.'), findsOneWidget);
  });
}

class _StubCurrentFarm extends CurrentFarm {
  @override
  String? build() => 'farm-1';
}

class _BrokenProductionRepository implements InsightsRepository {
  @override
  Future<List<ProductionMetrics>> production(
    String farmId,
    PeriodWindow window,
  ) => Future<List<ProductionMetrics>>.error(Exception('réseau coupé'));

  @override
  Future<List<FinanceMetrics>> finance(
    String farmId,
    PeriodWindow window,
  ) async => <FinanceMetrics>[
    FinanceMetrics(
      period: PeriodBounds(start: window.from, end: window.to),
      currency: 'GNF',
      expenses: 1500000,
      sales: 4000000,
      collected: 4000000,
      margin: 2500000,
    ),
  ];

  @override
  Future<List<ProductionCostMetrics>> productionCost(
    String farmId,
    PeriodWindow window,
  ) async => const <ProductionCostMetrics>[];

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      Future<List<dynamic>>.value(const <dynamic>[]);
}
