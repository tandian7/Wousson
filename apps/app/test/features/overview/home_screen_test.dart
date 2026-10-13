import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/providers.dart';
import 'package:wousson/app/theme/wousson_theme.dart';
import 'package:wousson/features/finance/presentation/finance_providers.dart';
import 'package:wousson/features/insights/data/insights_repository.dart';
import 'package:wousson/features/insights/domain/period.dart';
import 'package:wousson/features/insights/domain/period_metrics.dart';
import 'package:wousson/features/livestock/domain/farm_population.dart';
import 'package:wousson/features/livestock/domain/livestock_category.dart';
import 'package:wousson/features/livestock/presentation/livestock_providers.dart';
import 'package:wousson/features/notifications/domain/app_notification.dart';
import 'package:wousson/features/notifications/presentation/notifications_providers.dart';
import 'package:wousson/features/overview/application/home_activity.dart';
import 'package:wousson/features/overview/application/home_layout_provider.dart';
import 'package:wousson/features/overview/domain/home_layout.dart';
import 'package:wousson/features/overview/presentation/home_screen.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';
import 'package:wousson/shared/utils/french_number.dart';
import 'package:wousson/shared/widgets/wousson_card.dart';

/// L'accueil lit plusieurs sources (ADR-032). Celle qui echoue le dit sur
/// sa carte ; les autres restent lisibles, et aucune ne se replie sur zero.
void main() {
  Future<void> pumpHome(
    WidgetTester tester, {
    required InsightsRepository insights,
    Size size = const Size(390, 2600),
    HomeLayout layout = HomeLayout.standard,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          insightsRepositoryProvider.overrideWithValue(insights),
          currentFarmIdProvider.overrideWith(_StubCurrentFarm.new),
          workingCurrencyProvider.overrideWithValue('GNF'),
          farmPopulationProvider.overrideWith(
            (ref, farmId) async =>
                FarmPopulation(farmId: farmId, layers: 900, chicks: 120),
          ),
          receivablesProvider.overrideWith((ref, farmId) async => const []),
          homeActivityProvider.overrideWith(
            (ref, farmId) async => const <HomeActivity>[],
          ),
          notificationsProvider.overrideWith(
            (ref) async => const <AppNotification>[],
          ),
          homeLayoutProvider.overrideWith((ref) async => layout),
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
    await pumpHome(tester, insights: _Insights(productionFails: true));

    expect(tester.takeException(), isNull);
    // Les œufs, le taux de ponte et le graphique : trois cartes, trois aveux.
    expect(find.text('Lecture impossible'), findsNWidgets(3));
    expect(find.textContaining('0,0 %'), findsNothing);

    expect(find.text(formatInteger(1020)), findsWidgets);
    expect(find.text('900 pondeuses, 120 poussins'), findsOneWidget);
    expect(find.text('${formatInteger(2500000)} GNF'), findsWidgets);
  });

  testWidgets('une carte masquée disparaît, et l’ordre choisi se suit', (
    tester,
  ) async {
    await pumpHome(
      tester,
      insights: _Insights(),
      size: const Size(1400, 1600),
      layout: const HomeLayout(
        order: <HomeCard>[
          HomeCard.watch,
          HomeCard.eggs,
          HomeCard.laying,
          HomeCard.headcount,
          HomeCard.margin,
          HomeCard.production,
          HomeCard.finance,
          HomeCard.trayCost,
          HomeCard.activity,
        ],
        hidden: <HomeCard>{HomeCard.activity},
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('Dernières activités'), findsNothing);
    // « A surveiller » passe en tete, au-dessus des oeufs.
    expect(
      tester.getTopLeft(find.text('À surveiller')).dy,
      lessThan(tester.getTopLeft(find.text(formatInteger(1240))).dy),
    );
  });

  testWidgets('« Personnaliser » ouvre la liste des cartes', (tester) async {
    await pumpHome(tester, insights: _Insights(), size: const Size(1400, 1600));

    await tester.tap(find.text('Personnaliser'));
    await tester.pumpAndSettle();

    expect(find.text('Personnaliser l’accueil'), findsOneWidget);
    expect(
      find.byType(CheckboxListTile),
      findsNWidgets(HomeCard.values.length),
    );
  });

  testWidgets('rien à surveiller se dit en vert, sans inventer d’alerte', (
    tester,
  ) async {
    await pumpHome(tester, insights: _Insights());
    expect(find.text('Rien à signaler pour le moment.'), findsOneWidget);
  });

  testWidgets('les œufs se comparent à la veille', (tester) async {
    await pumpHome(tester, insights: _Insights());

    expect(find.text(formatInteger(1240)), findsOneWidget);
    // 1 240 contre 1 146 la veille, sur la carte seulement : le graphique
    // ne répète pas la variation.
    expect(find.textContaining('+8,2 %', findRichText: true), findsOneWidget);
    expect(find.textContaining('vs veille'), findsNothing);
  });

  testWidgets('l’effectif ne porte plus de variation, mais les morts du jour', (
    tester,
  ) async {
    await pumpHome(tester, insights: _Insights());

    final card = find
        .ancestor(of: find.text('Effectif'), matching: find.byType(WoussonCard))
        .first;
    expect(
      find.descendant(
        of: card,
        matching: find.textContaining('%', findRichText: true),
      ),
      findsNothing,
    );
    expect(
      find.descendant(of: card, matching: find.text('4 morts aujourd’hui')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: card, matching: find.text('3 pondeuses, 1 poussin')),
      findsOneWidget,
    );
    // La carte Élevage a disparu : ses chiffres sont déjà là-haut.
    expect(find.text('Élevage'), findsNothing);
  });

  testWidgets('un jour sans mort le dit, sans laisser la ligne vide', (
    tester,
  ) async {
    await pumpHome(tester, insights: _Insights(layerDeaths: 0, chickDeaths: 0));
    expect(find.text('Aucun mort aujourd’hui'), findsOneWidget);
  });

  testWidgets('un seul mort se dit au singulier', (tester) async {
    await pumpHome(tester, insights: _Insights(layerDeaths: 0, chickDeaths: 1));
    expect(find.text('1 mort aujourd’hui'), findsOneWidget);
    expect(find.text('1 poussin'), findsOneWidget);
  });

  testWidgets('le matin, le taux d’hier se compare à la semaine d’avant', (
    tester,
  ) async {
    await pumpHome(tester, insights: _Insights(morning: true));

    // 87 hier contre 80 sept jours plus tôt.
    expect(find.textContaining('+8,8 %'), findsOneWidget);
    expect(find.text(formatInteger(1240)), findsOneWidget);
  });

  testWidgets('une devise égarée ne remplace pas celle de l’organisation', (
    tester,
  ) async {
    await pumpHome(tester, insights: _Insights(strayEuro: true));

    expect(find.text('${formatInteger(2500000)} GNF'), findsWidgets);
    expect(find.textContaining('EUR'), findsNothing);
  });

  testWidgets('une marge négative se lit, en rouge, jamais ramenée à zéro', (
    tester,
  ) async {
    await pumpHome(tester, insights: _Insights(margin: -7310000));

    const red = Color(0xFFC8323A);
    final margin = find.text('${formatInteger(-7310000)} GNF');
    expect(margin, findsWidgets);
    for (final element in margin.evaluate()) {
      final text = element.widget as Text;
      if (text.style?.color == red) continue;
      // Ou écrit en blanc sur l'aplat rouge de la ligne d'argent.
      expect(text.style?.color, const Color(0xFFFFFFFF));
      final band = find.ancestor(
        of: find.byWidget(text),
        matching: find.byWidgetPredicate(
          (w) => w is Ink && (w.decoration as BoxDecoration?)?.color == red,
        ),
      );
      expect(band, findsOneWidget);
    }
  });

  for (final (label, margin, ink, background)
      in <(String, double, Color, Color)>[
        ('positive', 2500000, Color(0xFF117A4E), Color(0xFFE8F5EE)),
        ('négative', -7310000, Color(0xFFC8323A), Color(0xFFFCEBEC)),
        ('nulle', 0, Color(0xFF1F2937), Color(0xFFF4F7FB)),
      ]) {
    testWidgets('une marge $label prend la teinte de son signe', (
      tester,
    ) async {
      await pumpHome(tester, insights: _Insights(margin: margin));

      final amount = find.descendant(
        of: find
            .ancestor(of: find.text('MARGE'), matching: find.byType(InkWell))
            .first,
        matching: find.text('${formatInteger(margin)} GNF'),
      );
      expect(amount, findsOneWidget);
      expect(tester.widget<Text>(amount).style?.color, ink);
      final block = tester.widget<Ink>(
        find.ancestor(of: find.text('MARGE'), matching: find.byType(Ink)).first,
      );
      expect((block.decoration as BoxDecoration?)?.color, background);
    });
  }

  testWidgets('les quatre indicateurs ont strictement la même taille', (
    tester,
  ) async {
    await pumpHome(tester, insights: _Insights(), size: const Size(1440, 1200));

    final sizes = <Size>[
      for (final label in <String>[
        'Œufs du jour',
        'Taux de ponte, aujourd’hui',
        'Effectif',
        'Marge, aujourd’hui',
      ])
        tester.getSize(
          find
              .ancestor(
                of: find.text(label),
                matching: find.byType(WoussonCard),
              )
              .first,
        ),
    ];
    expect(sizes.toSet(), hasLength(1), reason: '$sizes');
  });

  testWidgets('le menu de période : toute la page suit', (tester) async {
    await pumpHome(tester, insights: _Insights(), size: const Size(1440, 1200));
    expect(find.text('Jour'), findsOneWidget);

    await tester.tap(find.text('Jour'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mois').last);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Œufs produits, ce mois-ci'), findsOneWidget);
    expect(find.text('Taux de ponte, ce mois-ci'), findsOneWidget);
    expect(find.text('Marge, ce mois-ci'), findsOneWidget);
    expect(find.text('Coût d’une alvéole, ce mois-ci'), findsOneWidget);
    expect(find.text('4 morts ce mois-ci'), findsOneWidget);
    expect(
      find.textContaining(
        'par rapport à la même période du mois dernier',
        findRichText: true,
      ),
      findsWidgets,
    );

    await tester.tap(find.text('Mois'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Année').last);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Marge, cette année'), findsOneWidget);
    expect(find.text('4 morts cette année'), findsOneWidget);
  });

  for (final size in const <Size>[
    Size(390, 2600),
    Size(900, 1800),
    Size(1440, 1200),
    Size(1920, 1200),
  ]) {
    testWidgets('rien ne déborde en ${size.width.toInt()} px', (tester) async {
      await pumpHome(tester, insights: _Insights(margin: -7310000), size: size);
      expect(tester.takeException(), isNull);
    });
  }
}

class _StubCurrentFarm extends CurrentFarm {
  @override
  String? build() => 'farm-1';
}

class _Insights implements InsightsRepository {
  _Insights({
    this.productionFails = false,
    this.margin = 2500000,
    this.morning = false,
    this.strayEuro = false,
    this.layerDeaths = 3,
    this.chickDeaths = 1,
  });

  final bool productionFails;
  final double margin;

  /// La collecte du jour n'est pas encore faite.
  final bool morning;

  /// Une depense en EUR saisie un jour par erreur : la ferme travaille en GNF.
  final bool strayEuro;

  final int layerDeaths;
  final int chickDeaths;

  @override
  Future<List<ProductionMetrics>> production(
    String farmId,
    PeriodWindow window,
  ) async {
    if (productionFails) throw Exception('réseau coupé');
    final days = <DateTime>[
      for (
        var day = window.from;
        !day.isAfter(window.to);
        day = PeriodGrain.day.shift(day, 1)
      )
        day,
    ];
    final last = morning ? days.length - 2 : days.length - 1;
    return <ProductionMetrics>[
      for (var i = 0; i < days.length; i++)
        ProductionMetrics(
          period: PeriodBounds(start: days[i], end: days[i]),
          totalEggs: i > last
              ? 0
              : i == last
              ? 1240
              : i == last - 1
              ? 1146
              : 1100,
          trays: 41,
          units: 10,
          broken: 0,
          dirty: 0,
          collectionDays: i > last ? 0 : 1,
          layingRatePercent: i > last
              ? null
              : i == last - 7
              ? 80
              : 87,
        ),
    ];
  }

  @override
  Future<List<FinanceMetrics>> finance(
    String farmId,
    PeriodWindow window,
  ) async => <FinanceMetrics>[
    if (strayEuro)
      FinanceMetrics(
        period: PeriodBounds(start: window.from, end: window.to),
        currency: 'EUR',
        expenses: 0,
        sales: 0,
        collected: 0,
        margin: 0,
      ),
    // La periode precedente a une autre marge : une variation nulle ne
    // doit pas se confondre avec un zero de lecture ratee.
    if (_isPrevious(window))
      FinanceMetrics(
        period: PeriodBounds(start: window.from, end: window.to),
        currency: 'GNF',
        expenses: 1500000,
        sales: 1500000 + margin - 500000,
        collected: 0,
        margin: margin - 500000,
      )
    else
      FinanceMetrics(
        period: PeriodBounds(
          start: PeriodGrain.month.startOf(window.to),
          end: window.to,
        ),
        currency: 'GNF',
        expenses: 1500000,
        sales: 1500000 + margin,
        collected: 0,
        margin: margin,
      ),
  ];

  static bool _isPrevious(PeriodWindow window) {
    final now = DateTime.now();
    return window.to.isBefore(DateTime(now.year, now.month, now.day));
  }

  @override
  Future<List<ProductionCostMetrics>> productionCost(
    String farmId,
    PeriodWindow window,
  ) async => const <ProductionCostMetrics>[];

  @override
  Future<List<LivestockMetrics>> livestock(
    String farmId,
    PeriodWindow window, {
    LivestockCategory? category,
  }) async => <LivestockMetrics>[
    LivestockMetrics(
      period: PeriodBounds(start: window.from, end: window.to),
      arrivals: 0,
      mortalities: switch (category) {
        LivestockCategory.layer => layerDeaths,
        LivestockCategory.chick => chickDeaths,
        null => layerDeaths + chickDeaths,
      },
      cullings: 0,
      transfersIn: 0,
      transfersOut: 0,
      closingCount: 1000,
    ),
  ];

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      Future<List<dynamic>>.value(const <dynamic>[]);
}
