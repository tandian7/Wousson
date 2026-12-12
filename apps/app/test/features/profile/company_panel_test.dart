import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/theme/wousson_theme.dart';
import 'package:wousson/features/documents/data/documents_repository.dart';
import 'package:wousson/features/documents/domain/legal_identity.dart';
import 'package:wousson/features/documents/presentation/document_providers.dart';
import 'package:wousson/features/profile/presentation/settings/company_panel.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';

/// La fiche entreprise garde ce qui vient d'être enregistré (ADR-043).
void main() {
  testWidgets('après le premier enregistrement, la fiche reste remplie', (
    tester,
  ) async {
    final docs = _Docs();
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          documentsRepositoryProvider.overrideWithValue(docs),
          legalIdentityProvider.overrideWith((ref) async {
            // La relecture prend du temps : le provider sert l'ancienne
            // fiche pendant ce délai.
            await Future<void>.delayed(const Duration(milliseconds: 50));
            return docs.stored;
          }),
        ],
        child: MaterialApp(
          locale: const Locale('fr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: WoussonTheme.light,
          home: const Scaffold(
            body: SingleChildScrollView(child: CompanyPanel()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'Ferme Kaba SARL');
    await tester.tap(find.text('Enregistrer les modifications'));
    await tester.pumpAndSettle();

    expect(docs.savedNames, <String>['Ferme Kaba SARL']);
    expect(find.text('Ferme Kaba SARL'), findsOneWidget);
  });
}

class _Docs implements DocumentsRepository {
  LegalIdentity stored = const LegalIdentity(
    organizationId: 'org-1',
    displayName: 'Ferme Kaba',
  );
  final List<String> savedNames = <String>[];

  @override
  Future<LegalIdentity> legalIdentity(String organizationId) async => stored;

  @override
  Future<void> updateLegalIdentity({
    required String legalName,
    required String legalForm,
    required String taxId,
    required String tradeRegister,
    required String taxRegime,
    required String address,
    required String phone,
    required String contactEmail,
  }) async {
    savedNames.add(legalName);
    stored = LegalIdentity(
      organizationId: 'org-1',
      displayName: 'Ferme Kaba',
      legalName: legalName,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
