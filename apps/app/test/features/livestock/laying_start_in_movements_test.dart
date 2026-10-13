import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/providers.dart';
import 'package:wousson/app/theme/wousson_theme.dart';
import 'package:wousson/core/identity/user_context.dart';
import 'package:wousson/core/permissions/roles.dart';
import 'package:wousson/features/livestock/domain/farm_population.dart';
import 'package:wousson/features/livestock/domain/livestock_event.dart';
import 'package:wousson/features/livestock/presentation/laying_start_sheet.dart';
import 'package:wousson/features/livestock/presentation/livestock_movement_sheet.dart';
import 'package:wousson/features/livestock/presentation/livestock_providers.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';

/// La mise en ponte vit dans Mouvements, a cote des transferts.
void main() {
  Future<void> pump(
    WidgetTester tester, {
    required int chicks,
    Set<MemberDuty> duties = const <MemberDuty>{MemberDuty.collection},
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          farmPopulationProvider.overrideWith(
            (ref, farmId) async => FarmPopulation(
              farmId: farmId,
              layers: 500,
              chicks: chicks,
              hasLayerHistory: true,
              hasChickHistory: chicks > 0,
            ),
          ),
          livestockEventsProvider.overrideWith(
            (ref, farmId) async => const <LivestockEvent>[],
          ),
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
            types: <LivestockEventType>{
              LivestockEventType.transferIn,
              LivestockEventType.transferOut,
              LivestockEventType.layingStartIn,
            },
            emptyMessage: 'vide',
            actions: <LivestockEventType>[
              LivestockEventType.transferOut,
              LivestockEventType.layingStartIn,
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('avec des poussins, Mouvements propose la mise en ponte', (
    tester,
  ) async {
    await pump(tester, chicks: 300);

    expect(find.text('Mettre en ponte'), findsOneWidget);
    await tester.tap(find.text('Mettre en ponte'));
    await tester.pumpAndSettle();
    expect(find.byType(LayingStartSheet), findsOneWidget);
  });

  testWidgets('sans poussin, le bouton n’apparaît pas', (tester) async {
    await pump(tester, chicks: 0);

    expect(find.text('Mettre en ponte'), findsNothing);
  });

  testWidgets('sans le bloc Collecte, le bouton n’apparaît pas', (
    tester,
  ) async {
    await pump(tester, chicks: 300, duties: const <MemberDuty>{});

    expect(find.text('Mettre en ponte'), findsNothing);
  });
}
