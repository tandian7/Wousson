import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/providers.dart';
import 'package:wousson/core/permissions/access_control.dart';
import 'package:wousson/core/permissions/access_scope.dart';
import 'package:wousson/core/permissions/roles.dart';
import 'package:wousson/features/livestock/domain/farm_population.dart';
import 'package:wousson/features/livestock/presentation/livestock_providers.dart';
import 'package:wousson/features/onboarding/presentation/first_steps_card.dart';
import 'package:wousson/features/production/domain/egg_collection.dart';
import 'package:wousson/features/production/presentation/collection_providers.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';

/// Les premiers pas se lisent dans ce qui existe en base (ADR-023).
void main() {
  const farm = 'farm-1';

  final collection = EggCollection(
    id: 'c1',
    organizationId: 'org',
    farmId: farm,
    collectionDate: DateTime(2026, 9, 23),
    operationId: 'op-1',
    trays: 10,
  );

  Future<void> pump(
    WidgetTester tester, {
    required FarmPopulation population,
    required List<EggCollection> collections,
    OrgRole role = OrgRole.farmManager,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          farmPopulationProvider.overrideWith((ref, id) async => population),
          recentCollectionsProvider.overrideWith(
            (ref, id) async => collections,
          ),
          accessProvider.overrideWithValue(
            AccessControl(
              AccessScope(
                userId: 'u',
                organizationId: 'org',
                role: role,
                duties: MemberDuty.values.toSet(),
                status: MemberStatus.active,
                farmIds: const <String>{farm},
              ),
            ),
          ),
        ],
        child: MaterialApp(
          locale: const Locale('fr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: FirstStepsCard(farmId: farm, onRecordCollection: () {}),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('une ferme neuve voit ses deux premiers gestes', (tester) async {
    await pump(
      tester,
      population: const FarmPopulation(farmId: farm),
      collections: const <EggCollection>[],
    );
    expect(find.text('Premiers pas'), findsOneWidget);
    expect(find.text('Enregistrer votre cheptel de départ'), findsOneWidget);
    expect(find.text('Saisir votre première collecte'), findsOneWidget);
    expect(find.text('Inviter votre équipe'), findsOneWidget);
  });

  testWidgets('le cheptel posé, son étape est cochée', (tester) async {
    await pump(
      tester,
      population: const FarmPopulation(
        farmId: farm,
        layers: 500,
        hasLayerHistory: true,
      ),
      collections: const <EggCollection>[],
    );
    expect(find.text('Premiers pas'), findsOneWidget);
    expect(find.byIcon(Icons.check), findsOneWidget);
  });

  testWidgets('les deux faits, la carte disparaît', (tester) async {
    await pump(
      tester,
      population: const FarmPopulation(
        farmId: farm,
        layers: 500,
        hasLayerHistory: true,
      ),
      collections: <EggCollection>[collection],
    );
    expect(find.text('Premiers pas'), findsNothing);
  });

  testWidgets('un gestionnaire ne se voit pas proposer d’inviter', (
    tester,
  ) async {
    await pump(
      tester,
      population: const FarmPopulation(farmId: farm),
      collections: const <EggCollection>[],
      role: OrgRole.farmOperator,
    );
    expect(find.text('Inviter votre équipe'), findsNothing);
  });
}
