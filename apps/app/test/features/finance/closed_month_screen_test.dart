import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/providers.dart';
import 'package:wousson/app/theme/wousson_theme.dart';
import 'package:wousson/core/identity/user_context.dart';
import 'package:wousson/core/permissions/roles.dart';
import 'package:wousson/features/finance/data/finance_repository.dart';
import 'package:wousson/features/finance/domain/finance.dart';
import 'package:wousson/features/finance/domain/period_closure.dart';
import 'package:wousson/features/finance/presentation/expenses_screen.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';

/// Ce qu'un mois clos change a l'ecran du gestionnaire (ADR-016).
///
/// LE VERROU EST SERVEUR, ET C'EST PRECISEMENT POURQUOI CET ECRAN COMPTE.
/// Le declencheur refusera de toute facon ; ce qui se joue ici est que le
/// gestionnaire ne perde pas une saisie a l'apprendre. Un mois clos doit
/// donc etre DIT, et le geste qui echouerait ne doit pas etre propose.
void main() {
  final juillet = DateTime(2026, 7, 12);
  final aout = DateTime(2026, 8, 4);

  Expense expenseOn(
    String id,
    DateTime day, {
    FinancialStatus status = FinancialStatus.confirmed,
  }) => Expense(
    id: id,
    organizationId: 'org',
    farmId: 'farm-1',
    category: ExpenseCategory.feed,
    amount: 750000,
    currency: 'GNF',
    incurredOn: day,
    operationId: 'op-$id',
    status: status,
  );

  Future<void> pump(
    WidgetTester tester, {
    required List<Expense> rows,
    ClosureCalendar calendar = ClosureCalendar.open,
  }) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          financeRepositoryProvider.overrideWithValue(
            FakeFinanceRepository(rows: rows, calendar: calendar),
          ),
          currentFarmIdProvider.overrideWith(StubCurrentFarm.new),
          userContextProvider.overrideWith(
            (ref) async => const UserContext(
              userId: 'u',
              isPlatformAdmin: false,
              organizationId: 'org',
              organizationName: 'Ferme test',
              // Le GESTIONNAIRE : c'est lui qui tient les ecritures, donc
              // lui qui doit voir le menu, ou son absence.
              role: OrgRole.farmOperator,
              duties: <MemberDuty>{
                MemberDuty.collection,
                MemberDuty.inventory,
                MemberDuty.sales,
                MemberDuty.expenses,
              },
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
          home: const ExpensesScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('un mois ouvert laisse corriger chaque ligne', (tester) async {
    await pump(
      tester,
      rows: <Expense>[expenseOn('juillet', juillet), expenseOn('aout', aout)],
    );

    expect(find.textContaining('est clôturé'), findsNothing);

    // Une depense CONFIRMEE porte le menu, et c'est ce que l'ADR-016
    // change : elle etait figee des sa confirmation.
    expect(find.byIcon(Icons.more_vert), findsNWidgets(2));
  });

  testWidgets('un mois clos dit qu’il l’est, et retire le geste', (
    tester,
  ) async {
    await pump(
      tester,
      rows: <Expense>[expenseOn('juillet', juillet), expenseOn('aout', aout)],
      calendar: ClosureCalendar.of(<PeriodClosure>[
        PeriodClosure(
          farmId: 'farm-1',
          month: DateTime(2026, 7),
          closedAt: DateTime(2026, 8, 3),
        ),
      ]),
    );

    // LA LIGNE DE JUILLET LE DIT. Sans elle, l'absence de menu passerait
    // pour une panne, et le gestionnaire reessaierait.
    expect(find.text('juillet 2026 est clôturé'), findsOneWidget);

    // Aout reste ouvert : la cloture ne ferme qu'un mois a la fois.
    expect(find.byIcon(Icons.more_vert), findsOneWidget);
  });

  testWidgets('une contre-passée ne se corrige pas, mois ouvert compris', (
    tester,
  ) async {
    await pump(
      tester,
      rows: <Expense>[expenseOn('r', aout, status: FinancialStatus.reversed)],
    );

    expect(find.textContaining('est clôturé'), findsNothing);
    expect(find.byIcon(Icons.more_vert), findsNothing);
  });
}

class StubCurrentFarm extends CurrentFarm {
  @override
  String? build() => 'farm-1';
}

/// Depot sans reseau : des depenses et un calendrier de cloture.
///
/// `noSuchMethod` couvre le reste du depot : cet ecran n'appelle que ces
/// deux lectures, et les ecrire toutes ferait passer le decor avant le
/// sujet du test.
class FakeFinanceRepository implements FinanceRepository {
  FakeFinanceRepository({required this.rows, required this.calendar});

  final List<Expense> rows;
  final ClosureCalendar calendar;

  @override
  Future<List<Expense>> expenses(
    String farmId, {
    int limit = 100,
    DateTime? month,
    DateTime? from,
    DateTime? to,
    ExpenseScope scope = ExpenseScope.all,
  }) async => rows.where(scope.admits).toList();

  @override
  Future<List<CurrencyTotal>> expenseTotals(
    String farmId, {
    required DateTime from,
    required DateTime to,
    ExpenseScope scope = ExpenseScope.all,
  }) async => const <CurrencyTotal>[];

  @override
  Future<ClosureCalendar> closures(String farmId) async => calendar;

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      Future<dynamic>.value(const <dynamic>[]);
}
