import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/providers.dart';
import 'package:wousson/app/theme/wousson_theme.dart';
import 'package:wousson/core/identity/user_context.dart';
import 'package:wousson/core/permissions/roles.dart';
import 'package:wousson/features/finance/data/finance_repository.dart';
import 'package:wousson/features/finance/domain/finance.dart';
import 'package:wousson/features/finance/presentation/receivables_screen.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';

/// Les quatre faits d'une creance sont visibles, quelle que soit la
/// largeur.
///
/// CE TEST EXISTE PARCE QUE LE DEFAUT A ECHAPPE. Les colonnes alignees
/// avaient d'abord ete posees dans un defilement horizontal : sur un
/// telephone, « regle », « restant » et « duree » sortaient de l'ecran, et
/// rien n'indiquait qu'il fallait faire glisser. L'ecran affichait un nom
/// de client et rien d'autre, exactement ce qu'on ne vient pas y
/// chercher.
void main() {
  final balance = SaleBalance(
    saleId: 'sale-1',
    totalAmount: 900000,
    paidAmount: 350000,
    currency: 'GNF',
    occurredOn: DateTime.now().subtract(const Duration(days: 47)),
    customerName: 'Mariama Diallo',
  );

  Future<void> pumpAt(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          financeRepositoryProvider.overrideWithValue(
            FakeFinanceRepository(outstanding: <SaleBalance>[balance]),
          ),
          currentFarmIdProvider.overrideWith(StubCurrentFarm.new),
          userContextProvider.overrideWith(
            (ref) async => const UserContext(
              userId: 'u',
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
          home: const Scaffold(body: ReceivablesScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('sur téléphone, les quatre faits sont à l’écran', (tester) async {
    await pumpAt(tester, const Size(360, 800));

    expect(find.text('Mariama Diallo'), findsOneWidget);

    // Sur telephone, le libelle precede sa valeur sur la meme ligne. En
    // tableau, il passe en tete de colonne et prend la casse d'un
    // en-tete, d'ou deux graphies, verifiees separement.
    expect(find.text('Réglé'), findsOneWidget);
    expect(find.text('Restant'), findsOneWidget);
    expect(find.text('Durée'), findsOneWidget);

    // 900 000 - 350 000 : le reste du est calcule, jamais stocke.
    expect(find.text('350 000'), findsOneWidget);
    expect(find.text('550 000'), findsOneWidget);
    expect(find.text('47 jours'), findsOneWidget);

    expect(tester.takeException(), isNull);
  });

  testWidgets('sur grand écran, les colonnes sont alignées', (tester) async {
    await pumpAt(tester, const Size(900, 800));

    // Les libelles passent en tete de tableau, une seule fois.
    expect(find.text('Client'), findsOneWidget);
    expect(find.text('Réglé'), findsOneWidget);
    expect(find.text('Restant'), findsOneWidget);
    expect(find.text('Durée'), findsOneWidget);

    expect(find.text('Mariama Diallo'), findsOneWidget);
    expect(find.text('550 000'), findsOneWidget);

    expect(tester.takeException(), isNull);
  });
}

/// Ferme courante figee : l'ecran est garde par `CurrentFarmGuard`.
class StubCurrentFarm extends CurrentFarm {
  @override
  String? build() => 'farm-1';
}

/// Depot sans reseau, qui ne rend que des creances.
///
/// `noSuchMethod` couvre les huit autres methodes du depot : cet ecran n'en
/// appelle que deux, et les ecrire toutes ferait passer le decor avant le
/// sujet du test.
class FakeFinanceRepository implements FinanceRepository {
  FakeFinanceRepository({required this.outstanding});

  final List<SaleBalance> outstanding;

  @override
  Future<List<SaleBalance>> balances(
    String farmId, {
    bool onlyOutstanding = false,
  }) async => outstanding;

  @override
  Future<List<Sale>> sales(
    String farmId, {
    int limit = 100,
    DateTime? month,
    DateTime? from,
    DateTime? to,
  }) async => const <Sale>[];

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      Future<dynamic>.value(const <dynamic>[]);
}
