import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/providers.dart';
import 'package:wousson/app/theme/wousson_theme.dart';
import 'package:wousson/core/identity/user_context.dart';
import 'package:wousson/features/profile/data/profile_repository.dart';
import 'package:wousson/features/profile/presentation/settings/operations_panel.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';

/// Le responsable choisit la devise tant que rien n'est chiffré (ADR-033).
void main() {
  Future<_Settings> pumpPanel(
    WidgetTester tester, {
    required Future<bool> Function() locked,
  }) async {
    final settings = _Settings();
    tester.view.physicalSize = const Size(900, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          userContextProvider.overrideWith(
            (ref) async => const UserContext(
              userId: 'u-1',
              isPlatformAdmin: false,
              organizationId: 'org-1',
              organizationCurrency: 'GNF',
            ),
          ),
          operationalSettingsRepositoryProvider.overrideWithValue(settings),
          currencyLockedProvider.overrideWith((ref) => locked()),
        ],
        child: MaterialApp(
          locale: const Locale('fr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: WoussonTheme.light,
          home: const Scaffold(
            body: SingleChildScrollView(child: OperationsPanel()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return settings;
  }

  RadioListTile<String> tile(WidgetTester tester, String label) =>
      tester.widget<RadioListTile<String>>(
        find.widgetWithText(RadioListTile<String>, label),
      );

  testWidgets('sans montant, le responsable choisit le franc CFA', (
    tester,
  ) async {
    final settings = await pumpPanel(tester, locked: () async => false);

    expect(tile(tester, 'Franc guinéen (GNF)').enabled, isTrue);
    await tester.tap(find.text('Franc CFA d’Afrique de l’Ouest (XOF)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enregistrer les modifications'));
    await tester.pumpAndSettle();

    expect(settings.currencies, <String>['XOF']);
  });

  testWidgets('une devise inchangée ne part pas au serveur', (tester) async {
    final settings = await pumpPanel(tester, locked: () async => false);

    await tester.tap(find.text('Enregistrer les modifications'));
    await tester.pumpAndSettle();

    expect(settings.currencies, isEmpty);
  });

  testWidgets('une organisation chiffrée voit le choix éteint, et pourquoi', (
    tester,
  ) async {
    final settings = await pumpPanel(tester, locked: () async => true);

    for (final label in <String>[
      'Franc guinéen (GNF)',
      'Euro (EUR)',
      'Dollar américain (USD)',
    ]) {
      expect(tile(tester, label).enabled, isFalse, reason: label);
    }
    expect(
      find.text(
        'Des montants sont déjà enregistrés en GNF : la devise ne se change '
        'plus. Pour en changer, contactez le support.',
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('Euro (EUR)'));
    await tester.tap(find.text('Enregistrer les modifications'));
    await tester.pumpAndSettle();
    expect(settings.currencies, isEmpty);
  });

  testWidgets('un verrou illisible éteint le choix et le dit', (tester) async {
    await pumpPanel(tester, locked: () async => throw Exception('réseau'));

    expect(tile(tester, 'Euro (EUR)').enabled, isFalse);
    expect(
      find.textContaining('Impossible de vérifier si la devise'),
      findsOneWidget,
    );
  });
}

class _Settings implements OperationalSettingsRepository {
  final List<String> currencies = <String>[];

  @override
  Future<String> saveCurrency(String currency) async {
    currencies.add(currency);
    return currency;
  }

  @override
  Future<int> save({int? receivableDueDays}) async => receivableDueDays ?? 30;

  @override
  Future<bool> currencyLocked() async => false;
}
