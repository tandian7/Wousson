import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/providers.dart';
import 'package:wousson/app/theme/wousson_theme.dart';
import 'package:wousson/core/identity/user_context.dart';
import 'package:wousson/core/permissions/roles.dart';
import 'package:wousson/features/finance/domain/period_closure.dart';
import 'package:wousson/features/finance/presentation/finance_providers.dart';
import 'package:wousson/features/livestock/data/livestock_repository.dart';
import 'package:wousson/features/livestock/domain/farm_population.dart';
import 'package:wousson/features/livestock/domain/livestock_category.dart';
import 'package:wousson/features/livestock/domain/livestock_event.dart';
import 'package:wousson/features/livestock/presentation/arrival_actions.dart';
import 'package:wousson/features/livestock/presentation/livestock_movement_sheet.dart';
import 'package:wousson/features/livestock/presentation/livestock_providers.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';

/// Un arrivage se modifie, s'annule ou s'efface (ADR-037).
void main() {
  LivestockEvent arrival(
    String id, {
    int quantity = 40,
    bool initial = false,
    DateTime? cancelledAt,
  }) => LivestockEvent(
    id: id,
    organizationId: 'org',
    farmId: 'farm-1',
    category: LivestockCategory.layer,
    type: LivestockEventType.arrival,
    quantity: quantity,
    occurredOn: DateTime(2026, 10, 13),
    operationId: 'op-$id',
    isInitial: initial,
    cancelledAt: cancelledAt,
  );

  Future<_RecordingRepository> pump(
    WidgetTester tester,
    List<LivestockEvent> events, {
    Set<MemberDuty> duties = const <MemberDuty>{MemberDuty.collection},
  }) async {
    final repository = _RecordingRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          livestockRepositoryProvider.overrideWithValue(repository),
          periodClosuresProvider.overrideWith(
            (ref, farmId) async => ClosureCalendar.open,
          ),
          farmPopulationProvider.overrideWith(
            (ref, farmId) async => FarmPopulation(
              farmId: farmId,
              layers: 500,
              hasLayerHistory: true,
            ),
          ),
          livestockEventsProvider.overrideWith((ref, farmId) async => events),
          userContextProvider.overrideWith(
            (ref) async => UserContext(
              userId: 'u',
              isPlatformAdmin: false,
              organizationId: 'org',
              organizationName: 'Ferme test',
              role: OrgRole.farmOperator,
              duties: duties,
              status: MemberStatus.active,
              farmIds: const <String>{'farm-1'},
            ),
          ),
        ],
        child: MaterialApp(
          locale: const Locale('fr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: WoussonTheme.light,
          home: const LivestockEventList(
            farmId: 'farm-1',
            types: <LivestockEventType>{LivestockEventType.arrival},
            emptyMessage: 'vide',
            actions: <LivestockEventType>[LivestockEventType.arrival],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return repository;
  }

  testWidgets('un arrivage propose Modifier, Annuler et Supprimer', (
    tester,
  ) async {
    await pump(tester, <LivestockEvent>[arrival('a')]);

    await tester.tap(find.byTooltip('Actions sur l’arrivage'));
    await tester.pumpAndSettle();

    expect(find.text('Modifier'), findsOneWidget);
    expect(find.text('Annuler'), findsOneWidget);
    expect(find.text('Supprimer'), findsOneWidget);
  });

  testWidgets('la mise en place se modifie seulement', (tester) async {
    await pump(tester, <LivestockEvent>[arrival('a', initial: true)]);

    await tester.tap(find.byTooltip('Actions sur l’arrivage'));
    await tester.pumpAndSettle();

    expect(find.text('Modifier'), findsOneWidget);
    expect(find.text('Annuler'), findsNothing);
    expect(find.text('Supprimer'), findsNothing);
  });

  testWidgets('un arrivage annulé est marqué, sans menu', (tester) async {
    await pump(tester, <LivestockEvent>[
      arrival('a', cancelledAt: DateTime(2026, 10, 14)),
    ]);

    expect(find.text('Annulé'), findsOneWidget);
    expect(find.byTooltip('Actions sur l’arrivage'), findsNothing);
  });

  testWidgets('sans le bloc Collecte, aucun menu', (tester) async {
    await pump(tester, <LivestockEvent>[
      arrival('a'),
    ], duties: const <MemberDuty>{});

    expect(find.byTooltip('Actions sur l’arrivage'), findsNothing);
  });

  testWidgets('annuler demande confirmation, puis appelle le serveur', (
    tester,
  ) async {
    final repository = await pump(tester, <LivestockEvent>[arrival('a')]);

    await tester.tap(find.byTooltip('Actions sur l’arrivage'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();

    expect(repository.cancelled, isEmpty);
    await tester.tap(find.text('Annuler l’arrivage'));
    await tester.pumpAndSettle();

    expect(repository.cancelled, <String>['a']);
    expect(
      find.text('Arrivage annulé : l’effectif est recalculé.'),
      findsOneWidget,
    );
  });

  testWidgets('modifier envoie le nouveau nombre', (tester) async {
    final repository = await pump(tester, <LivestockEvent>[
      arrival('a', quantity: 40),
    ]);

    await tester.tap(find.byTooltip('Actions sur l’arrivage'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Modifier'));
    await tester.pumpAndSettle();

    expect(find.byType(ArrivalEditSheet), findsOneWidget);
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();

    expect(repository.corrected, <String, int>{'a': 40});
    expect(find.byType(ArrivalEditSheet), findsNothing);
  });
}

class _RecordingRepository implements LivestockRepository {
  final List<String> cancelled = <String>[];
  final List<String> deleted = <String>[];
  final Map<String, int> corrected = <String, int>{};

  @override
  Future<void> cancelArrival(LivestockEvent event) async =>
      cancelled.add(event.id);

  @override
  Future<void> deleteArrival(LivestockEvent event) async =>
      deleted.add(event.id);

  @override
  Future<void> correctArrival({
    required LivestockEvent event,
    required int quantity,
    required DateTime occurredOn,
    DateTime? hatchDate,
    String? notes,
  }) async => corrected[event.id] = quantity;

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}
