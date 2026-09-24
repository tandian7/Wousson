import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/providers.dart';
import 'package:wousson/app/theme/wousson_theme.dart';
import 'package:wousson/core/identity/user_context.dart';
import 'package:wousson/core/permissions/roles.dart';
import 'package:wousson/features/insights/data/insights_repository.dart';
import 'package:wousson/features/insights/domain/period.dart';
import 'package:wousson/features/insights/domain/period_metrics.dart';
import 'package:wousson/features/production/data/collections_repository.dart';
import 'package:wousson/features/production/data/production_live_feed.dart';
import 'package:wousson/features/production/domain/egg_collection.dart';
import 'package:wousson/features/production/presentation/production_screen.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';

/// Ponte relit Supabase a chaque ouverture (ADR-030).
///
/// LE CAS QUI COMPTE : le telephone A regarde Ponte, le telephone B efface
/// une collecte. L'effacement n'arrive pas par Realtime. A quitte l'ecran
/// et y revient : il doit voir l'etat reel, jamais l'ancien.
void main() {
  late SupabaseState server;
  late CountingFeed feed;

  Future<void> pumpApp(WidgetTester tester, ValueNotifier<bool> onPonte) async {
    tester.view.physicalSize = const Size(420, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          insightsRepositoryProvider.overrideWithValue(FakeInsights(server)),
          collectionsRepositoryProvider.overrideWithValue(
            FakeCollections(server),
          ),
          productionLiveFeedProvider.overrideWithValue(feed),
          currentFarmIdProvider.overrideWith(StubCurrentFarm.new),
          userContextProvider.overrideWith(
            (ref) async => const UserContext(
              userId: 'responsable',
              isPlatformAdmin: false,
              organizationId: 'org',
              organizationName: 'Ferme test',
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
          // La meme session d'application d'un bout a l'autre : seul
          // l'ecran change, comme un changement d'onglet.
          home: ValueListenableBuilder<bool>(
            valueListenable: onPonte,
            builder: (_, open, _) => open
                ? const ProductionScreen()
                : const Scaffold(body: Text('Ailleurs')),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  setUp(() {
    server = SupabaseState();
    feed = CountingFeed();
  });

  testWidgets('un effacement fait ailleurs apparaît au retour sur Ponte, '
      'sans l’ancien état', (tester) async {
    final onPonte = ValueNotifier<bool>(true);
    addTearDown(onPonte.dispose);

    // 1. A ouvre Ponte.
    await pumpApp(tester, onPonte);
    expect(find.text('777'), findsWidgets);
    final readsAtFirstOpen = server.metricReads;
    final todayAtFirstOpen = server.todayReads;
    expect(feed.opened, 1);

    // 2. B efface une collecte. Rien n'arrive par Realtime.
    server.eggs = 555;
    server.today = null;

    // 3. A quitte Ponte : le canal se ferme.
    onPonte.value = false;
    await tester.pumpAndSettle();
    expect(feed.closed, 1);

    // 4. A revient sur Ponte.
    onPonte.value = true;
    await tester.pump();

    // Premiere image : ni 777, ni aucun chiffre de la visite precedente.
    expect(find.text('777'), findsNothing);

    // 5. L'etat reel de Supabase.
    await tester.pumpAndSettle();
    expect(find.text('555'), findsWidgets);
    expect(find.text('777'), findsNothing);
    expect(server.metricReads, greaterThan(readsAtFirstOpen));
    expect(
      server.todayReads,
      greaterThan(todayAtFirstOpen),
      reason: 'la carte du jour est relue, elle aussi',
    );
    expect(feed.opened, 2, reason: 'un nouveau canal a chaque ouverture');
  });

  testWidgets('pendant que Ponte est ouvert, Realtime fait relire', (
    tester,
  ) async {
    final onPonte = ValueNotifier<bool>(true);
    addTearDown(onPonte.dispose);
    await pumpApp(tester, onPonte);
    feed.status!(true);

    server.eggs = 900;
    feed.change!();
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();

    expect(find.text('900'), findsWidgets);
  });
}

/// Ce que Supabase contient, vu par les deux telephones.
class SupabaseState {
  int eggs = 777;
  EggCollection? today;
  int metricReads = 0;
  int todayReads = 0;
}

class FakeInsights implements InsightsRepository {
  FakeInsights(this.server);

  final SupabaseState server;

  @override
  Future<List<ProductionMetrics>> production(
    String farmId,
    PeriodWindow window,
  ) async {
    server.metricReads++;
    return <ProductionMetrics>[
      ProductionMetrics(
        period: PeriodBounds(start: window.from, end: window.to),
        totalEggs: server.eggs,
        trays: server.eggs ~/ 30,
        units: server.eggs % 30,
        broken: 0,
        dirty: 0,
        collectionDays: 1,
        layingRatePercent: 80,
      ),
    ];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeCollections implements CollectionsRepository {
  FakeCollections(this.server);

  final SupabaseState server;

  @override
  Future<EggCollection?> collectionOn(String farmId, DateTime day) async {
    server.todayReads++;
    return server.today;
  }

  @override
  Future<List<EggCollection>> recent(String farmId, {int days = 7}) async =>
      const <EggCollection>[];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class CountingFeed implements ProductionLiveFeed {
  int opened = 0;
  int closed = 0;
  void Function()? change;
  void Function(bool)? status;

  @override
  void Function() listen(
    String farmId, {
    required void Function() onChange,
    required void Function(bool connected) onStatus,
  }) {
    opened++;
    change = onChange;
    status = onStatus;
    return () => closed++;
  }
}

class StubCurrentFarm extends CurrentFarm {
  @override
  String? build() => 'farm-1';
}
